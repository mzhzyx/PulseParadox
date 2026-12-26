#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""创建/更新 GitHub Release 并上传附件（绕过 git 代理问题）

用法：
    python tools/gh_release.py list
    python tools/gh_release.py upload <tag> <apk路径> <release名> <说明文件>
"""
import json
import os
import sys
import time
import urllib.error
import urllib.request

TOKEN_FILE = r"C:\Users\Lenovo\WorkBuddy\2026-12-21-21-11-28\GrooveLoom\token.txt"
API = "https://api.github.com"
REPO = "mzhzyx/PulseParadox"


def token() -> str:
    with open(TOKEN_FILE, "rb") as f:
        return f.read().decode("utf-8", "replace").strip()


def req(method, url, body=None, raw=None, ctype="application/json", tries=8):
    tok = token()
    data = raw if raw is not None else (json.dumps(body).encode("utf-8") if body is not None else None)
    for _ in range(tries):
        r = urllib.request.Request(url, data=data, method=method)
        r.add_header("Authorization", "token " + tok)
        r.add_header("Accept", "application/vnd.github+json")
        r.add_header("Content-Type", ctype)
        r.add_header("User-Agent", "mzhzyx-release")
        try:
            with urllib.request.urlopen(r, timeout=120) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            payload = e.read().decode("utf-8", "replace")
            if e.code == 404 and method == "GET":
                return {"__missing__": True}
            if e.code == 401:
                raise SystemExit("认证失败（401）\n" + payload)
            # 422/409 通常是已存在，直接返回让调用方判断
            if e.code in (409, 422):
                return {"__conflict__": True, "code": e.code, "detail": payload[:400]}
            print("  HTTP %d: %s" % (e.code, payload[:200]), file=sys.stderr)
            time.sleep(3)
        except Exception as ex:
            print("  重试：%s" % ex, file=sys.stderr)
            time.sleep(4)
    return {"__fail__": True}


def cmd_list():
    rels = req("GET", API + "/repos/%s/releases" % REPO)
    if not isinstance(rels, list):
        print(rels)
        return 1
    for r in rels:
        assets = req("GET", API + "/repos/%s/releases/%d/assets" % (REPO, r["id"]))
        names = [a["name"] for a in assets] if isinstance(assets, list) else []
        print("tag=%s id=%d draft=%s name=%s assets=%s"
              % (r.get("tag_name"), r["id"], r.get("draft"), r.get("name"), names))
    return 0


def cmd_upload(tag: str, apk: str, rel_name: str, notes_path: str):
    if not os.path.exists(apk):
        raise SystemExit("APK 不存在：%s" % apk)
    notes = ""
    if notes_path and os.path.exists(notes_path):
        with open(notes_path, "r", encoding="utf-8") as f:
            notes = f.read()

    # 1) 找已有 release（同 tag）
    rel = req("GET", API + "/repos/%s/releases/tags/%s" % (REPO, tag))
    if rel.get("__missing__"):
        rel = req("POST", API + "/repos/%s/releases" % REPO, {
            "tag_name": tag, "name": rel_name, "body": notes, "draft": False,
        })
        if "id" not in rel:
            raise SystemExit("创建 Release 失败：%s" % str(rel)[:400])
        print("已创建 Release %s (id=%d)" % (tag, rel["id"]))
    else:
        rel = req("PATCH", API + "/repos/%s/releases/%d" % (REPO, rel["id"]), {
            "name": rel_name, "body": notes, "draft": False,
        })
        print("已更新 Release %s (id=%d)" % (tag, rel["id"]))

    rid = rel["id"]

    # 2) 删除同名旧附件（避免重名上传 422）
    assets = req("GET", API + "/repos/%s/releases/%d/assets" % (REPO, rid))
    base = os.path.basename(apk)
    if isinstance(assets, list):
        for a in assets:
            if a["name"] == base:
                req("DELETE", API + "/repos/%s/releases/assets/%d" % (REPO, a["id"]))
                print("  已删除旧附件 %s" % base)

    # 3) 上传新附件（免责声明：GitHub 的 uploads host 需要单独拼）
    up = "https://uploads.github.com/repos/%s/releases/%d/assets?name=%s" % (REPO, rid, base)
    with open(apk, "rb") as f:
        blob = f.read()
    res = req("POST", up, raw=blob, ctype="application/vnd.android.package-archive")
    if "id" in res:
        print("  ✓ 已上传 %s (%d 字节, %s)" % (base, res.get("size", len(blob)), res.get("state")))
    else:
        print("  ✗ 上传失败：%s" % str(res)[:300])
        return 1

    # 4) 确保 tag 正确
    t = req("GET", API + "/repos/%s/git/ref/tags/%s" % (REPO, tag))
    print("tag 状态：%s" % ("已存在" if not t.get("__missing__") else "缺失"))
    print("Release 页面：https://github.com/%s/releases/tag/%s" % (REPO, tag))
    return 0


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    if sys.argv[1] == "list":
        return cmd_list()
    if sys.argv[1] == "upload":
        return cmd_upload(sys.argv[2], sys.argv[3],
                          sys.argv[4] if len(sys.argv) > 4 else sys.argv[2],
                          sys.argv[5] if len(sys.argv) > 5 else "")
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
