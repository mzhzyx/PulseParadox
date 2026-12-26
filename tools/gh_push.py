#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""GitHub Contents API 批量推送（绕过 git 代理 502 问题）

用法：
    python tools/gh_push.py <repo> <branch> <commit_msg> <file1> <file2> ...
所有文件路径相对于当前工作目录。
"""
import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request

TOKEN_FILE = r"C:\Users\Lenovo\WorkBuddy\2026-12-21-21-11-28\GrooveLoom\token.txt"
API = "https://api.github.com"


def token() -> str:
    with open(TOKEN_FILE, "rb") as f:
        return f.read().decode("utf-8", "replace").strip()


def req(method: str, url: str, body=None, tok: str = "", tries: int = 8):
    data = json.dumps(body).encode("utf-8") if body is not None else None
    for attempt in range(tries):
        r = urllib.request.Request(url, data=data, method=method)
        r.add_header("Authorization", "token " + tok)
        r.add_header("Accept", "application/vnd.github+json")
        r.add_header("Content-Type", "application/json")
        r.add_header("User-Agent", "mzhzyx-push")
        try:
            with urllib.request.urlopen(r, timeout=60) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            payload = e.read().decode("utf-8", "replace")
            # 404 = 文件在远端还不存在，是首次上传的正常情况
            if e.code == 404 and method == "GET":
                return {"__missing__": True}
            if e.code in (409, 422):
                return {"__conflict__": True, "detail": payload}
            if e.code == 401:
                raise SystemExit("认证失败（401）：token 无效或权限不足\n" + payload)
            time.sleep(3)
        except Exception:
            time.sleep(4)
    return {"__fail__": True}


def main() -> int:
    repo, branch, msg = sys.argv[1], sys.argv[2], sys.argv[3]
    files = sys.argv[4:]
    tok = token()
    ok, fail = 0, []
    for path in files:
        if not os.path.exists(path):
            fail.append((path, "本地文件不存在"))
            continue
        url = "%s/repos/%s/contents/%s" % (API, repo, path.replace("\\", "/"))
        head = req("GET", url + "?ref=" + branch, tok=tok)
        sha = None if head.get("__missing__") else head.get("sha")
        with open(path, "rb") as f:
            content = base64.b64encode(f.read()).decode("ascii")
        body = {"message": msg, "content": content, "branch": branch}
        if sha:
            body["sha"] = sha
        res = req("PUT", url, body, tok=tok)
        if res.get("__conflict__") or res.get("__fail__") or "content" not in res:
            fail.append((path, str(res)[:160]))
        else:
            ok += 1
            print("  ✓ %s" % path)
    print("\n成功 %d / %d" % (ok, len(files)))
    for p, why in fail:
        print("  ✗ %s : %s" % (p, why))
    return 0 if not fail else 1


if __name__ == "__main__":
    sys.exit(main())
