#!/usr/bin/env python3
"""子集化手写体：只保留剧情文本 + UI 常用字符，压到最小体积。

输入: /tmp/msz.ttf  (Ma Shan Zheng Regular, OFL 1.1)
输出: assets/fonts/MaShanZheng-Subset.ttf

用法: python tools/make_handwriting_font.py
"""
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_default_src = os.path.join(tempfile.gettempdir(), "msz.ttf")
SRC = os.environ.get("HANDFONT_SRC") or _default_src
OUT = os.path.join(ROOT, "assets", "fonts", "MaShanZheng-Subset.ttf")

# UI/游戏内固定文案（这些字必须进子集，否则界面会缺字）
EXTRA = (
    "脉搏悖论共鸣层音游继续开始返回退出设置暂停恢复重试结算"
    "评分等级分数连击最大完美优秀良好失误准确率"
    "曲目章节选择下载制谱器编辑器关于开源许可"
    "简单普通困难极难自定义速度偏移判定音量音乐音效"
    "第一章第二章第三章第四章第五章序章终章"
    "下上一首曲作者时长难度说明提示点击滑动长按拖动"
    "新纪录最佳历史数据共鸣值悖论模式启动中加载中"
    "无有是否确定取消保存应用重置默认语言中文英文"
    "成就任务档案收藏品记录读取写入错误成功失败"
    "屏幕方向横屏竖屏全屏窗口亮度对比度"
    "开发者鸣谢特别感谢参与制作测试反馈版本更新"
    "版权版权所有保留所有权利版权所有者为"
    "请按任意键继续按空格键跳过剧情"
    "0123456789"
    "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
    "!?.,:;'\"()[]{}<>/\\|+-=*&^%$#@~`_ "
    "，。、；：？！“”‘’（）【】《》〈〉—…·～￥"
    "←→↑↓■□●○◆◇★☆▲▼"
)


def collect_chars() -> set:
    chars = set(EXTRA)
    # 剧情数据
    sd = os.path.join(ROOT, "src", "story", "StoryData.gd")
    if os.path.exists(sd):
        with open(sd, encoding="utf-8") as f:
            chars.update(f.read())
    # 所有 .gd 里的字符串字面量（保险起见，UI 文案全覆盖）
    for base, _dirs, files in os.walk(os.path.join(ROOT, "src")):
        for fn in files:
            if not fn.endswith(".gd"):
                continue
            with open(os.path.join(base, fn), encoding="utf-8") as f:
                chars.update(f.read())
    # 只保留可打印字符，去控制符
    return {c for c in chars if c.isprintable() and c != "\u3000" and ord(c) >= 32}


def main() -> int:
    if not os.path.exists(SRC):
        print(f"[!] 找不到源字体 {SRC}", file=sys.stderr)
        return 2
    chars = collect_chars()
    text = "".join(sorted(chars))
    print(f"[*] 收集到 {len(chars)} 个字符")

    tmp = os.path.join(tempfile.gettempdir(), "handfont_chars.txt")
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(text)

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    cmd = [
        sys.executable, "-m", "fontTools.subset", SRC,
        f"--text-file={tmp}",
        f"--output-file={OUT}",
        "--layout-features=*",
        "--no-hinting",
        "--desubroutinize",
        "--name-IDs=*",
        "--drop-tables+=DSIG",
        "--recalc-bounds",
    ]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        print(r.stdout, r.stderr, file=sys.stderr)
        return r.returncode

    src_mb = os.path.getsize(SRC) / 1048576
    out_kb = os.path.getsize(OUT) / 1024
    print(f"[+] {src_mb:.2f} MB -> {out_kb:.1f} KB  ({OUT})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
