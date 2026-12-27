#!/bin/bash
# 比对本项目源码与 GitHub 远端内容是否一致（按 sha）
cd "C:/Users/Lenovo/WorkBuddy/2026-12-24-21-31-11"
TOK=$(tr -d '\r\n' < "C:/Users/Lenovo/WorkBuddy/2026-12-21-21-11-28/GrooveLoom/token.txt")

python3 - "$TOK" <<'PY'
import base64, hashlib, json, os, sys, urllib.request

tok = sys.argv[1]
API = "https://api.github.com"


def get(url):
    r = urllib.request.Request(url, method="GET")
    r.add_header("Authorization", "token " + tok)
    r.add_header("Accept", "application/vnd.github+json")
    r.add_header("User-Agent", "mzhzyx")
    with urllib.request.urlopen(r, timeout=60) as resp:
        return json.loads(resp.read().decode())


def file_sha(path):
    """Git blob sha = sha1 of content (git hash-object style)"""
    with open(path, "rb") as f:
        data = f.read()
    h = hashlib.sha1()
    h.update(b"blob " + str(len(data)).encode() + b"\0")
    h.update(data)
    return h.hexdigest()


def compare(repo, local_dir, files):
    print("=== %s ===" % repo)
    for rel in files:
        lp = os.path.join(local_dir, rel)
        if not os.path.exists(lp):
            print("  ? %s 本地不存在" % rel)
            continue
        try:
            remote = get("%s/repos/%s/contents/%s" % (API, repo, rel))
            rsha = remote.get("sha", "")
        except Exception as e:
            rsha = "ERR:%s" % e
        lsha = file_sha(lp)
        mark = "一致" if lsha == rsha else "不一致"
        print("  %s %s (本地 %s / 远端 %s)" % (mark, rel, lsha[:8], str(rsha)[:8]))


compare("mzhzyx/PulseParadox", "PulseParadox", [
    "src/game/GameScene.gd", "src/game/JudgeLineVisual.gd", "src/game/NoteVisual.gd",
    "src/core/StageDirector.gd", "src/core/Chart.gd", "src/core/AudioClock.gd",
    "src/core/ChartLibrary.gd", "tools/ShotScene.gd", "tools/E2EChartTest.gd",
    "tools/E2EChartTest.tscn", "export_presets.cfg", "README.md",
])

compare("mzhzyx/PulseParadoxChartEditor", "ChartEditor", [
    "src/EditorCore.gd", "src/EditorUI.gd", "src/EditorView.gd",
    "src/ChartBuilder.gd", "src/PPZ.gd", "src/ZipUtil.gd",
    "README.md", "export_presets.cfg",
])
PY
