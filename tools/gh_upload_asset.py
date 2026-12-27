#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""上传 Release 附件（大文件专用：curl 长超时 + 限速兜底 + 失败重试）。

背景（踩过的坑，别再重复）：
  1) 本机到 uploads.github.com 的上行很慢（约 0.7 MB/s），126 MB 的 APK
     用 urllib 单次 POST 会在默认超时内写不完 → 必须给足超时。
  2) **Release 附件不支持分块上传**。试过 `POST ?name=X` 拿 Location
     再 `PATCH Content-Range` 的增量协议，GitHub 返回 422：
     `ReleaseAsset size must be greater than or equal to 1`
     （分块上传（upload_url）只对 Actions 的 artifact / 部分接口有效，
     对 release assets 无效）。所以这里回到单次流式 POST。
  3) git push 到 github.com:443 在本机不可用（直连超时、代理 502），
     代码同步请走 tools/gh_tree_push.py（Git Data API）。

用法：
    python tools/gh_upload_asset.py <repo> <release_id> <file> [重试次数]

例：
    python tools/gh_upload_asset.py mzhzyx/PulseParadox 499028012 \
        build/PulseParadox-v0.1.3.apk
"""
import json
import os
import shutil
import subprocess
import sys
import urllib.request

TOKEN_FILE = r"C:\Users\Lenovo\WorkBuddy\2026-12-21-21-11-28\GrooveLoom\token.txt"
API = "https://api.github.com"
UP = "https://uploads.github.com"


def token() -> str:
    with open(TOKEN_FILE, "rb") as f:
        return f.read().decode("utf-8", "replace").strip()


def api_get(url: str):
    tok = token()
    r = urllib.request.Request(url, method="GET")
    r.add_header("Authorization", "token " + tok)
    r.add_header("Accept", "application/vnd.github+json")
    r.add_header("User-Agent", "mzhzyx-upload")
    try:
        with urllib.request.urlopen(r, timeout=60) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except Exception as ex:
        print("  查询失败：%s" % ex)
        return None


def find_asset(repo: str, rid: str, name: str):
    assets = api_get("%s/repos/%s/releases/%s/assets" % (API, repo, rid))
    if not isinstance(assets, list):
        return None
    for a in assets:
        if a["name"] == name:
            return a
    return None


def delete_asset(repo: str, aid: int) -> bool:
    tok = token()
    r = urllib.request.Request("%s/repos/%s/releases/assets/%d" % (API, repo, aid),
                               method="DELETE")
    r.add_header("Authorization", "token " + tok)
    r.add_header("User-Agent", "mzhzyx-upload")
    try:
        with urllib.request.urlopen(r, timeout=60) as resp:
            return resp.status in (204, 200)
    except Exception:
        return False


def main() -> int:
    if len(sys.argv) < 4:
        print(__doc__)
        return 2
    repo, rid, path = sys.argv[1], sys.argv[2], sys.argv[3]
    retries = int(sys.argv[4]) if len(sys.argv) > 4 else 3

    if not os.path.exists(path):
        raise SystemExit("文件不存在：%s" % path)
    if shutil.which("curl") is None:
        raise SystemExit("找不到 curl，无法上传")
    tok = token()
    name = os.path.basename(path)
    size = os.path.getsize(path)
    print("文件：%s  %.1f MB" % (name, size / 1048576.0))

    for attempt in range(1, retries + 1):
        # 清掉同名残留（避免重名 422）
        old = find_asset(repo, rid, name)
        if old:
            print("  清理旧附件 %s (id=%d)" % (name, old["id"]))
            delete_asset(repo, old["id"])

        print("  第 %d/%d 次上传..." % (attempt, retries))
        out_json = "build/.upload_%s.json" % name
        cmd = [
            "curl", "--noproxy", "*", "-sS", "-X", "POST",
            "-H", "Authorization: token " + tok,
            "-H", "Content-Type: application/vnd.android.package-archive",
            "-H", "User-Agent: mzhzyx-release",
            "--data-binary", "@" + path,
            "--max-time", "3600",
            "--connect-timeout", "60",
            # 连续 120 秒低于 1 KB/s 才判定为卡死断开，避免慢速误杀
            "--speed-limit", "1024",
            "--speed-time", "120",
            "-w", "\nhttp=%{http_code} up=%{size_upload} time=%{time_total}s\n",
            "%s/repos/%s/releases/%s/assets?name=%s" % (UP, repo, rid, name),
            "-o", out_json,
        ]
        res = subprocess.run(cmd, capture_output=True, text=True,
                             encoding="utf-8", errors="replace")
        tail = (res.stderr or "").strip().splitlines()
        print("  " + (" | ".join(tail[-2:]) if tail else "(无 curl 输出)"))

        a = find_asset(repo, rid, name)
        if a and a["size"] == size and a["state"] == "uploaded":
            print("✓ 上传完成：%s  %d 字节  状态=%s" % (a["name"], a["size"], a["state"]))
            print("  下载地址：%s" % a["browser_download_url"])
            return 0
        if a:
            print("  已出现但大小不符（%s/%s），重试" % (a["size"], size))
        else:
            print("  未出现在附件列表，重试")

    print("✗ 重试 %d 次仍未成功" % retries)
    return 1


if __name__ == "__main__":
    sys.exit(main())
