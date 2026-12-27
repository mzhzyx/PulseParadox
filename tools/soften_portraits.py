#!/usr/bin/env python3
"""立绘轻量化处理：淡边 + 下半身渐隐 + 保持浅色。

针对需求「手绘角色的边可以淡一点，甚至没必要画完整的图」：

  1. 淡边（two-scale feather）
     细半径高斯模糊（1.2px）保证缩小时不锯齿；
     宽半径高斯模糊（7px）让剪影外圈成一层半透明晕，
     两者取平均 → 轮廓像铅笔收笔一样"化"进深色背景，不再有生硬白边。
  2. 下半身渐隐（fade from bottom）
     从人物高度 FADE_START 处向下按 ease-in 衰减到 0，
     下半身（衣摆、腿）自然"没画完"，留白给台词与场景。
  3. 浅色保持
     只动 alpha，不改 RGB —— 立绘仍是浅色线稿感，与深色 UI 形成对照。

幂等：始终从 portrait_src_bak/ 读取原图（存在时），重复运行不会叠加柔化。

用法: python tools/soften_portraits.py
"""
import os
import shutil
import sys

from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIR = os.path.join(ROOT, "assets", "art", "portrait")
BAK_DIR = os.path.join(SRC_DIR, "portrait_src_bak")

## 从人物高度的这个比例开始向下渐隐（0.52 = 保留上半身 52%）
FADE_START = 0.52
## 渐隐结束位置（相对高度），到此处完全透明
FADE_END = 1.0
## 细半径模糊：抗锯齿、缩小不崩
FEATHER_FINE = 1.2
## 宽半径模糊：外圈半透明晕，让边"淡"下去
FEATHER_WIDE = 7.0
## 宽晕在最终 alpha 中的权重（0=只用细边，1=极软）
WIDE_MIX = 0.5
## 整体 alpha 上限：略微透气，避免死黑描边
ALPHA_CEIL = 0.94

NAMES = ["linche", "zero", "suwei", "verity", "echo"]


def soften(src_path: str, dst_path: str) -> str:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size

    alpha = im.getchannel("A")
    fine = alpha.filter(ImageFilter.GaussianBlur(FEATHER_FINE))
    wide = alpha.filter(ImageFilter.GaussianBlur(FEATHER_WIDE))
    alpha = Image.blend(fine, wide, WIDE_MIX)

    # 底部渐隐掩码（ease-in：越往下衰减越快，底部干净收掉）
    mask = Image.new("L", (w, h), 255)
    mp = mask.load()
    y0 = int(h * FADE_START)
    y1 = int(h * FADE_END)
    span = max(1, y1 - y0)
    for y in range(y0, h):
        t = min(1.0, float(y - y0) / span)
        v = int(255 * (1.0 - t) ** 1.6)
        for x in range(w):
            mp[x, y] = v

    alpha = Image.composite(alpha, Image.new("L", (w, h), 0), mask)
    alpha = alpha.point(lambda a: int(a * ALPHA_CEIL))

    out = Image.new("RGBA", (w, h))
    out.paste(im.convert("RGB"), (0, 0))
    out.putalpha(alpha)
    out.save(dst_path, "PNG")
    return (f"[ok] {os.path.basename(dst_path)}  {w}x{h}"
            f"  fade@{FADE_START:.2f}  edge {FEATHER_FINE:.1f}+{FEATHER_WIDE:.1f}")


def main() -> int:
    if not os.path.isdir(SRC_DIR):
        print("[!] 找不到立绘目录", file=sys.stderr)
        return 2
    os.makedirs(BAK_DIR, exist_ok=True)
    for n in NAMES:
        live = os.path.join(SRC_DIR, f"{n}.png")
        bak = os.path.join(BAK_DIR, f"{n}.png")
        if not os.path.exists(live) and not os.path.exists(bak):
            print(f"[skip] {n}.png 不存在")
            continue
        # 幂等：原图进备份，处理永远基于备份
        if not os.path.exists(bak):
            shutil.copy2(live, bak)
        print(soften(bak, live))
    print(f"[i] 原图备份在 {os.path.relpath(BAK_DIR, ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
