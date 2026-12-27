#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""整树推送：用 Git Data API 一次提交把本地工作树同步到远端分支。

为什么不用 git push：
  本机到 github.com:443 的直连与代理都不可用（代理返回 502），
  但 api.github.com 可通，所以改走 REST API 的 Git Data 接口
  （blob → tree → commit → ref），一次性重建整棵树。

用法：
    python tools/gh_tree_push.py <repo> <branch> <commit_msg>

行为：
  - 以远端分支当前 HEAD 为父提交（若无则建首提交）
  - 依据本地 git 索引（git ls-files）逐个上传 blob
  - 建树后用 force 更新分支引用（--force 语义，天然覆盖）
"""
import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request

TOKEN_FILE = r"C:\Users\Lenovo\WorkBuddy\2026-12-21-21-11-28\GrooveLoom\token.txt"
API = "https://api.github.com"


def token() -> str:
    with open(TOKEN_FILE, "rb") as f:
        return f.read().decode("utf-8", "replace").strip()


def req(method, url, body=None, raw=None, ctype="application/json", tries=6):
    tok = token()
    data = raw if raw is not None else (json.dumps(body).encode("utf-8") if body is not None else None)
    last = None
    for _ in range(tries):
        r = urllib.request.Request(url, data=data, method=method)
        r.add_header("Authorization", "token " + tok)
        r.add_header("Accept", "application/vnd.github+json")
        r.add_header("Content-Type", ctype)
        r.add_header("User-Agent", "mzhzyx-tree-push")
        try:
            with urllib.request.urlopen(r, timeout=180) as resp:
                txt = resp.read().decode("utf-8")
                return json.loads(txt) if txt.strip() else {}
        except urllib.error.HTTPError as e:
            payload = e.read().decode("utf-8", "replace")
            last = "HTTP %d: %s" % (e.code, payload[:300])
            if e.code == 404 and method == "GET":
                return {"__missing__": True}
            if e.code == 401:
                raise SystemExit("认证失败（401）：token 无效或权限不足\n" + payload)
            time.sleep(2)
        except Exception as ex:
            last = str(ex)
            time.sleep(3)
    return {"__fail__": True, "why": last}


def git(*args: str) -> str:
    out = subprocess.run(["git"] + list(args), capture_output=True, text=True,
                         cwd=os.getcwd(), encoding="utf-8", errors="replace")
    if out.returncode != 0:
        raise SystemExit("git %s 失败：%s" % (" ".join(args), out.stderr[:400]))
    return out.stdout


def main() -> int:
    if len(sys.argv) < 4:
        print(__doc__)
        return 2
    repo, branch, msg = sys.argv[1], sys.argv[2], sys.argv[3]

    files = [p for p in git("ls-files").splitlines() if p.strip()]
    if not files:
        raise SystemExit("git ls-files 为空，没有可推送的文件")
    print("文件数：%d" % len(files))

    # 1) 远端当前分支 HEAD（作为父提交）
    ref = req("GET", "%s/repos/%s/git/ref/heads/%s" % (API, repo, branch))
    parent_sha = None
    if not ref.get("__missing__") and isinstance(ref, dict) and ref.get("object"):
        parent_sha = ref["object"]["sha"]
    print("父提交：%s" % (parent_sha or "(首提交)"))

    # 2) 逐个上传 blob
    blobs = {}
    for i, path in enumerate(files, 1):
        with open(path, "rb") as f:
            raw_bytes = f.read()
        # 文本文件走 utf-8 内容，二进制走 base64
        try:
            raw_bytes.decode("utf-8")
            body = {"content": raw_bytes.decode("utf-8"), "encoding": "utf-8"}
        except UnicodeDecodeError:
            body = {"content": base64.b64encode(raw_bytes).decode("ascii"),
                    "encoding": "base64"}
        res = req("POST", "%s/repos/%s/git/blobs" % (API, repo), body)
        if "sha" not in res:
            raise SystemExit("blob 上传失败 %s：%s" % (path, str(res)[:300]))
        blobs[path] = res["sha"]
        if i % 40 == 0 or i == len(files):
            print("  已上传 %d/%d" % (i, len(files)))

    # 3) 构造嵌套 tree（Git 的树 API 需要逐层目录）
    tree_cache = {}

    def subtree(items, prefix):
        """items: [(相对路径, sha)]，返回该层 tree 的 sha"""
        key = prefix
        if key in tree_cache:
            return tree_cache[key]
        entries, dirs = [], {}
        for p, sha in items:
            rel = p[len(prefix):] if prefix else p
            if "/" in rel:
                head, tail = rel.split("/", 1)
                dirs.setdefault(head, []).append((prefix + head + "/" + tail, sha))
            else:
                entries.append({"path": rel, "mode": "100644", "type": "blob", "sha": sha})
        for name, sub in dirs.items():
            entries.append({"path": name, "mode": "040000", "type": "tree",
                            "sha": subtree(sub, prefix + name + "/")})
        res = req("POST", "%s/repos/%s/git/trees" % (API, repo), {"tree": entries})
        if "sha" not in res:
            raise SystemExit("tree 构建失败（%s）：%s" % (prefix or "/", str(res)[:300]))
        tree_cache[key] = res["sha"]
        return res["sha"]

    root_tree = subtree([(p, s) for p, s in blobs.items()], "")
    print("根树：%s" % root_tree)

    # 4) 建提交
    commit_body = {"message": msg, "tree": root_tree}
    if parent_sha:
        commit_body["parents"] = [parent_sha]
    commit = req("POST", "%s/repos/%s/git/commits" % (API, repo), commit_body)
    if "sha" not in commit:
        raise SystemExit("创建提交失败：%s" % str(commit)[:400])
    print("提交：%s" % commit["sha"])

    # 5) 更新分支引用（force）
    upd = req("PATCH", "%s/repos/%s/git/refs/heads/%s" % (API, repo, branch),
              {"sha": commit["sha"], "force": True})
    if not upd.get("object"):
        raise SystemExit("更新分支失败：%s" % str(upd)[:400])
    print("✓ 分支 %s 已指向 %s" % (branch, upd["object"]["sha"]))
    print("  https://github.com/%s/tree/%s" % (repo, branch))
    return 0


if __name__ == "__main__":
    sys.exit(main())
