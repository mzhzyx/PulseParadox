#!/bin/bash
cd "C:/Users/Lenovo/WorkBuddy/2026-12-24-21-31-11/PulseParadox"
TOK=$(tr -d '\r\n' < "C:/Users/Lenovo/WorkBuddy/2026-12-21-21-11-28/GrooveLoom/token.txt")

echo "=== PulseParadoxChartEditor Release ==="
curl --noproxy '*' -sS --max-time 60 \
  -H "Authorization: token $TOK" -H "Accept: application/vnd.github+json" \
  -H "User-Agent: mzhzyx" \
  "https://api.github.com/repos/mzhzyx/PulseParadoxChartEditor/releases" | python3 -c "
import sys,json
rels=json.load(sys.stdin)
if not rels: print('无 Release')
for r in rels:
    print('tag=%s draft=%s'%(r['tag_name'],r['draft']))
    for a in r.get('assets',[]):
        print('  附件:',a['name'],'%.1f MB'%(a['size']/1048576),a['state'])
"

echo "=== PulseParadoxChartEditor 仓库文件 ==="
curl --noproxy '*' -sS --max-time 60 \
  -H "Authorization: token $TOK" -H "User-Agent: mzhzyx" \
  "https://api.github.com/repos/mzhzyx/PulseParadoxChartEditor/contents/" | python3 -c "
import sys,json
d=json.load(sys.stdin)
for x in d: print(' ',x['name'],x['type'])
"

echo "=== PulseParadox 仓库文件（顶层） ==="
curl --noproxy '*' -sS --max-time 60 \
  -H "Authorization: token $TOK" -H "User-Agent: mzhzyx" \
  "https://api.github.com/repos/mzhzyx/PulseParadox/contents/" | python3 -c "
import sys,json
d=json.load(sys.stdin)
for x in d: print(' ',x['name'],x['type'])
"
