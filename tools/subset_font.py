#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""字体子集化工具（构建期脚本，不是资产生成）

把思源黑体 CN 裁剪成只包含本项目实际用到的字形，
大幅减小 Android 安装包体积。

用法：
    python tools/subset_font.py <源字体> <输出路径>

会扫描 src/ 下所有 .gd 与 assets/charts/*.json 中出现的字符，
再叠加 ASCII、常用中文标点与 UI 符号。
"""

import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# 无论如何都要保留的基础字符
BASE_CHARS = (
    "".join(chr(c) for c in range(0x20, 0x7F))          # ASCII 可打印
    + "　、。，．；：！？…—～·「」『』《》〈〉（）【】〔〕“”‘’"
    + "０１２３４５６７８９％＋－×÷＝"
    + "／＼｜＠＃＄￥"
    # UI 符号
    + "▶◀▲▼◈◆◇■□○●★☆♪♫→←↑↓✓✕※¶§"
    # 圆圈数字 / 常用箭头符号
    + "①②③④⑤⑥⑦⑧⑨⑩"
    # 界面固定文案（PRISM 改版新增的标签与提示，确保不缺字）
    + "章节剧情收藏设置开始游戏共振值排名分数最佳通过未见进度"
    + "本局数据已解锁未解锁简单普通困难返回重玩结算准确率最大连击"
    + "评级音量判定偏移音符速度导入谱面恢复默认角色曲目原曲作者授权"
    + "时长就绪失败全连完美提示点击滑动长按拖动选择确认取消"
    + "第一章第二章第三章第四章第五章序章终章档案记录共鸣"
    + "已通关锁定成绩排行故事模式曲包下载"
)

SCAN_DIRS = ["src"]
SCAN_EXT = (".gd", ".json", ".tscn", ".tres")


def collect_chars():
    chars = set(BASE_CHARS)
    total = 0
    for d in SCAN_DIRS:
        base = os.path.join(ROOT, d)
        for dirpath, _dirnames, filenames in os.walk(base):
            for fn in filenames:
                if not fn.endswith(SCAN_EXT):
                    continue
                path = os.path.join(dirpath, fn)
                with open(path, "r", encoding="utf-8") as f:
                    text = f.read()
                chars.update(text)
                total += 1
    # 剧情数据目录单独扫
    for extra in ("assets/charts", "docs"):
        base = os.path.join(ROOT, extra)
        if not os.path.isdir(base):
            continue
        for dirpath, _dirnames, filenames in os.walk(base):
            for fn in filenames:
                path = os.path.join(dirpath, fn)
                if not fn.endswith(SCAN_EXT):
                    continue
                with open(path, "r", encoding="utf-8") as f:
                    chars.update(f.read())
                total += 1
    # 去掉控制字符
    chars = {c for c in chars if ord(c) >= 0x20 and ord(c) != 0x7F}
    return chars, total


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    src = sys.argv[1]
    dst = sys.argv[2]

    chars, files = collect_chars()
    text = "".join(sorted(chars))
    print("扫描文件 %d 个，收集字符 %d 个" % (files, len(chars)))

    os.makedirs(os.path.dirname(dst), exist_ok=True)
    from fontTools import subset

    options = subset.Options()
    options.desubroutinize = True
    options.drop_tables += ["DSIG"]
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    options.recalc_bounds = True
    options.recalc_timestamp = False

    font = subset.load_font(src, options)
    subsetter = subset.Subsetter(options=options)
    subsetter.populate(text=text)
    subsetter.subset(font)
    subset.save_font(font, dst, options)
    print("已生成：%s (%.2f MB)" % (dst, os.path.getsize(dst) / 1024.0 / 1024.0))
    return 0


if __name__ == "__main__":
    sys.exit(main())
