#!/usr/bin/env python3
"""立绘处理：去白边（白描边污染）→ 淡边 → 下半身渐隐 → 保持浅色。

针对需求「手绘角色的边可以淡一点，甚至没必要画完整的图」。

== 为什么不能只做 alpha 模糊 ==

原图是「贴纸式」抠图：剪影外沿带一圈 1~3px 的近白半透明像素
（AI 出图/抠图工具留下的白描边），实测采样：

    y=300  x=218 A= 10 RGB=(252,253,248)   ← 白描边（在外）
           x=219 A= 61 RGB=(237,236,232)   ← 白描边
           x=220 A=112 RGB=( 45, 46, 40)   ← 真正的抗锯齿边（暗色头发）
           x=221 A=163 RGB=( 36, 36, 34)

只做高斯模糊的话，这些白像素会被抹开、和暗背景叠加成一层牛奶光晕，
越柔化越明显 —— 这正是此前「边不淡、整体发白」的根因。

== 处理顺序 ==

  1. 白边压除（white-rim crush）
     以「最小通道值」判定白度；只压 **部分透明**（A<248）的白像素，
     不透明像素（如浅色卫衣本体，A=255）完全不动。
     → 白圈直接归零，剪影收到真实轮廓上，细碎发丝自然变细/消失。
  2. 淡边（two-scale feather）
     细半径 1.0px 抗锯齿 + 宽半径 3.5px 外晕，宽度比旧版 7px 收敛很多，
     因为白圈已被去掉，再宽就只剩"糊"。
  3. 下半身渐隐（fade from bottom）
     自人物高度 FADE_START 起 ease-in 衰减到 0，下半身"没画完"。
  4. 浅色保持
     只动 alpha，不改 RGB —— 立绘仍是浅色线稿感。

幂等：始终从 portrait_src_bak/ 读原图（存在时），重复运行不叠加。

用法: python tools/soften_portraits.py
"""
import os
import shutil
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIR = os.path.join(ROOT, "assets", "art", "portrait")
BAK_DIR = os.path.join(SRC_DIR, "portrait_src_bak")

## —— 白边压除 ——
## 最小通道 >= 该值即视为"白"（用于区分白描边与暗色抗锯齿边）
WHITE_MIN = 185.0
## 白度权重：0=不压，1=把白圈彻底压掉
CRUSH = 0.97
## 只有该 alpha 以下的像素才参与压除；不透明本体保护
PARTIAL_A = 248.0

## —— 淡边 ——
## 细半径：抗锯齿、缩小时不崩
FEATHER_FINE = 0.9
## 宽半径：外圈半透明晕（收敛到 2.6，避免糊成牛奶幽灵）
FEATHER_WIDE = 2.6
## 宽晕权重（别太高，否则浅色角色会被冲淡）
WIDE_MIX = 0.35

## —— 下半身渐隐 ——
FADE_START = 0.52
FADE_END = 1.0
FADE_POW = 1.6

## 整体 alpha 上限：略透气，别死板
ALPHA_CEIL = 0.96
## 腐蚀骨架保留的不透明阈值
SOLID_THRESH = 128

NAMES = ["linche", "zero", "suwei", "verity", "echo"]


def crush_white_rim(rgba: np.ndarray) -> np.ndarray:
    """把剪影外沿那圈近白的半透明像素压掉。

    只作用于 A < PARTIAL_A 的像素；全不透明的浅色区域（衣服本体）
    不做任何改动，保证立绘整体仍是浅色。
    """
    rgb = rgba[:, :, :3].astype(np.float32)
    alpha = rgba[:, :, 3].astype(np.float32)

    # 白度：取最小通道最能反映"发白"（纯白三通道齐高，彩色白偏色则被拉低）
    lum = rgb.min(axis=2)
    soft = np.clip((lum - WHITE_MIN) / (255.0 - WHITE_MIN), 0.0, 1.0)
    partial = (alpha < PARTIAL_A).astype(np.float32)

    alpha = alpha * (1.0 - CRUSH * soft * partial)
    rgba[:, :, 3] = np.clip(alpha, 0, 255).astype(np.uint8)
    return rgba


def soften(src_path: str, dst_path: str) -> str:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    arr = crush_white_rim(np.array(im))

    # 关键：先做「腐蚀→羽化」，而不是直接模糊原 alpha。
    #
    # 原 alpha 有 1~3px 的半透明白圈，直接模糊会把这层不透明
    # 重新"摊"到轮廓外面（负 alpha 幽灵），同时把不透明区的
    # 边糊掉、把浅色角色（如白发 zero）冲淡成幽灵。
    #
    # 做法：二值 mask（A>128）→ 腐蚀 1px（把白圈整圈去掉，
    # 顺带断掉零散发丝）→ 只保留与「已腐蚀 mask」与原 alpha
    # 的交集，再把半透明前沿按羽化半径渐进重建。
    binary = (arr[:, :, 3] > SOLID_THRESH).astype(np.uint8) * 255
    er = np.array(Image.fromarray(binary).filter(ImageFilter.MinFilter(3))) > 127
    # 腐蚀掉的部分归零 → 轮廓向内收 1px，白圈消失
    alpha_solid = np.where(er, arr[:, :, 3], 0).astype(np.uint8)

    alpha = Image.fromarray(alpha_solid)
    fine = alpha.filter(ImageFilter.GaussianBlur(FEATHER_FINE))
    wide = alpha.filter(ImageFilter.GaussianBlur(FEATHER_WIDE))
    alpha = Image.blend(fine, wide, WIDE_MIX)

    # 底部渐隐掩码（ease-in：越往下衰减越快，底部干净收掉）
    mask = Image.new("L", (w, h), 255)
    mp = mask.load()
    y0 = int(h * FADE_START)
    span = max(1, int(h * FADE_END) - y0)
    for y in range(y0, h):
        t = min(1.0, float(y - y0) / span)
        v = int(255 * (1.0 - t) ** FADE_POW)
        for x in range(w):
            mp[x, y] = v

    alpha = Image.composite(alpha, Image.new("L", (w, h), 0), mask)
    alpha = alpha.point(lambda a: int(a * ALPHA_CEIL))

    out = Image.new("RGBA", (w, h))
    out.paste(Image.fromarray(arr[:, :, :3]), (0, 0))
    out.putalpha(alpha)
    out.save(dst_path, "PNG")
    return (f"[ok] {os.path.basename(dst_path)}  {w}x{h}"
            f"  fade@{FADE_START:.2f}  crush {CRUSH:.2f}  edge {FEATHER_FINE:.1f}+{FEATHER_WIDE:.1f}")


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
