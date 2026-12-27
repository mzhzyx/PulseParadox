#!/bin/bash
# 上传 APK 到 GitHub Release（先删同名旧附件再传）
set -e
cd "C:/Users/Lenovo/WorkBuddy/2026-12-24-21-31-11/PulseParadox"
TOK=$(tr -d '\r\n' < "C:/Users/Lenovo/WorkBuddy/2026-12-21-21-11-28/GrooveLoom/token.txt")
APK=build/PulseParadox-v0.1.2.apk
NAME=PulseParadox-v0.1.2.apk
RID=498483032

echo "APK 大小: $(stat -c%s "$APK") 字节"

# 1) 查现有附件，删除同名
echo "--- 现有附件 ---"
curl --noproxy '*' -sS --max-time 60 \
  -H "Authorization: token $TOK" -H "Accept: application/vnd.github+json" \
  -H "User-Agent: mzhzyx-release" \
  "https://api.github.com/repos/mzhzyx/PulseParadox/releases/$RID/assets" \
  > build/assets_before.json

python3 - "$TOK" "$RID" <<'PY'
import json, sys, urllib.request, urllib.error
tok, rid = sys.argv[1], sys.argv[2]
API = "https://api.github.com"
with open("build/assets_before.json") as f:
    assets = json.load(f)
for a in assets:
    print("  -", a["name"], a["size"], a["state"])
    if a["name"] == "PulseParadox-v0.1.2.apk":
        r = urllib.request.Request(
            "%s/repos/mzhzyx/PulseParadox/releases/assets/%d" % (API, a["id"]),
            method="DELETE")
        r.add_header("Authorization", "token " + tok)
        r.add_header("User-Agent", "mzhzyx-release")
        try:
            with urllib.request.urlopen(r, timeout=60) as resp:
                print("    -> 已删除旧附件 (HTTP %d)" % resp.status)
        except urllib.error.HTTPError as e:
            print("    -> 删除失败 HTTP %d: %s" % (e.code, e.read().decode()[:160]))
PY

# 2) 上传新附件
echo "--- 开始上传 ---"
curl --noproxy '*' -sS -X POST \
  -H "Authorization: token $TOK" \
  -H "Content-Type: application/vnd.android.package-archive" \
  -H "User-Agent: mzhzyx-release" \
  --data-binary @"$APK" \
  --max-time 1800 --connect-timeout 60 \
  -w "\nhttp=%{http_code} up=%{size_upload} time=%{time_total}s\n" \
  "https://uploads.github.com/repos/mzhzyx/PulseParadox/releases/$RID/assets?name=$NAME" \
  > build/upload_result.json 2>build/upload_err.txt
echo "--- 结果 ---"
head -c 400 build/upload_result.json
echo ""
head -3 build/upload_err.txt
