#!/usr/bin/env bash
# 一键重建全部矢量美术资源（横屏深色版）
#
# 顺序很重要：
#   1. GenHandDrawn.gd  用 Godot 程序化绘制生成场景背景 / 立绘 / 图标（浅色纸面风）
#   2. darken_ui_assets.py  把图标从浅底深图案转成深色主题适配版
#   3. soften_portraits.py  立绘柔边 + 下半身渐隐（浅色保留，边缘变淡）
#
# 用法: bash tools/build_art.sh
set -euo pipefail

cd "$(dirname "$0")/.."
GODOT="${GODOT:-/c/tools/godot/Godot_v4.8-stable_win64_console.exe}"

echo "==> [1/3] 生成基础矢量资源"
"$GODOT" --path . --headless --script res://tools/GenHandDrawn.gd 2>&1 \
	| grep -E "✓|完成|ERROR" | tail -40

echo "==> [2/3] 图标深色适配"
python tools/darken_ui_assets.py

echo "==> [3/3] 立绘柔边与渐隐"
python tools/soften_portraits.py

echo "==> 重新导入资源"
"$GODOT" --path . --headless --import 2>&1 | grep -iE "ERROR|Parse" || true
echo "完成。"
