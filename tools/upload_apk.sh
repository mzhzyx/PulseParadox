#!/bin/bash
# 上传 APK 到 GitHub Release（curl 直连 uploads.github.com）
set -e
cd "C:/Users/Lenovo/WorkBuddy/2026-12-24-21-31-11/PulseParadox"
TOK=$(tr -d '\r\n' < "C:/Users/Lenovo/WorkBuddy/2026-12-21-21-11-28/GrooveLoom/token.txt")
APK=build/PulseParadox-v0.1.2.apk
RID=498483032
echo "APK 大小: $(stat -c%s "$APK") 字节"
curl --noproxy '*' -sS -X POST \
  -H "Authorization: token $TOK" \
  -H "Content-Type: application/vnd.android.package-archive" \
  -H "User-Agent: mzhzyx-release" \
  --data-binary @"$APK" \
  --max-time 1800 --connect-timeout 60 \
  -w "\nhttp=%{http_code} up=%{size_upload} time=%{time_total}s\n" \
  "https://uploads.github.com/repos/mzhzyx/PulseParadox/releases/$RID/assets?name=PulseParadox-v0.1.2.apk" \
  > build/upload_result.json 2>build/upload_err.txt
echo "--- 结果头部 ---"
head -c 600 build/upload_result.json
echo ""
echo "--- 错误 ---"
head -5 build/upload_err.txt
