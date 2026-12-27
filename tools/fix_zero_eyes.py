#!/usr/bin/env python3
"""修复 zero 立绘的空白眼睛。

原图（`portrait_bak_v2/zero_blank_eyes.png`）缺陷：双眼只有眼白，
没有虹膜与瞳孔，人物显得空洞难看。用户要求"如果搭配上没说话时的
亮度调低的话眼神就不要画空" —— 即眼睛必须有真实的虹膜/瞳孔/睫毛，
才能在压暗后依然有神。

做法：**外科式合成**，不是整张重画。

AI 重绘图（`GEN`）与原图几何几乎完全一致（亮度相关度 0.976），
因此只从重绘图里取"眼睛区域"，按软掩码混进原图；
其余部分（头发、脸、耳朵、领口、服装、背景色）全部保持原图。

这样做的原因：
  * 重绘图右下角带「AI生成」水印 —— 整张采用会把水印带进游戏资源，
    只取眼部区域则完全不碰水印。
  * 重绘图背景是纯白，原图是透明底 —— 整张替换会破坏抠图。

流程位置：
    portrait_bak_v2/zero_blank_eyes.png   （原始空眼，永远不动）
        │  ← 本脚本：合成眼部
        ▼
    portrait_src_bak/zero.png             （修好眼睛的源图）
        │  ← soften_portraits.py：羽化 + 下半身渐隐
        ▼
    zero.png                              （游戏实际加载）

幂等：每次都从 `portrait_bak_v2/zero_blank_eyes.png` 读原始空眼图。

用法: python tools/fix_zero_eyes.py
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PORTRAIT = os.path.join(ROOT, "assets", "art", "portrait")
PRISTINE = os.path.join(PORTRAIT, "portrait_bak_v2", "zero_blank_eyes.png")
DST_SRC = os.path.join(PORTRAIT, "portrait_src_bak", "zero.png")
GEN = r"C:\Users\Lenovo\Pictures\FoxToken\91bc33af-73ad-4cb1-a79e-a5f0b5a71844.jpg"

## 眼部 ROI（归一化，相对原图宽高）—— 由重绘图与原图的差分自动定位后手工收紧
##   y 0.19~0.39 覆盖眉毛/眼线/睫毛/眼睑阴影
LEFT_ROI = (0.28, 0.50, 0.19, 0.39)    # x0, x1, y0, y1
RIGHT_ROI = (0.53, 0.82, 0.19, 0.39)
## 差异阈值（|RGB| 曼哈顿距离）
DIFF_THRESH = 80
## 掩码膨胀半径（把睫毛、眼线、眼影一并并入）
DILATE = ImageFilter.MaxFilter(9)
## 掩码羽化半径：让合成边界溶进皮肤
FEATHER = 7.0
## 最大合成权重：留一点原图底子，避免"贴图感"
MAX_W = 0.94


def build_mask(orig_rgb: np.ndarray, gen_rgb: np.ndarray, w: int, h: int) -> np.ndarray:
    """按差分 + ROI 生成软掩码（float 0..1）。"""
    diff = np.abs(gen_rgb.astype(np.int16) - orig_rgb.astype(np.int16)).sum(axis=2)
    base = np.zeros((h, w), np.uint8)
    for (x0, x1, y0, y1) in (LEFT_ROI, RIGHT_ROI):
        sub = (diff[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)] > DIFF_THRESH)
        # 膨胀：并入睫毛/眼线/眼影等未被差分单独标记的邻近结构
        grown = np.array(Image.fromarray((sub * 255).astype(np.uint8)).filter(DILATE)) > 60
        base[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)] |= (grown * 255).astype(np.uint8)

    # 羽化 + ROI 软边界（避免硬切）
    soft = np.array(Image.fromarray(base).filter(ImageFilter.GaussianBlur(FEATHER)).filter(
        ImageFilter.GaussianBlur(FEATHER))) / 255.0
    roi = Image.new("L", (w, h), 0)
    px = roi.load()
    margin = 0.012
    for (x0, x1, y0, y1) in (LEFT_ROI, RIGHT_ROI):
        for y in range(int((y0 - margin) * h), int((y1 + margin) * h)):
            for x in range(int((x0 - margin) * w), int((x1 + margin) * w)):
                if 0 <= x < w and 0 <= y < h:
                    px[x, y] = 255
    roi_s = np.array(roi.filter(ImageFilter.GaussianBlur(FEATHER * 2.2))) / 255.0
    return np.clip(soft * roi_s, 0.0, 1.0) * MAX_W


def main() -> int:
    if not os.path.exists(PRISTINE):
        print(f"[!] 缺少原始空眼图: {PRISTINE}", file=sys.stderr)
        print("    请先备份一次原始立绘（见 portrait_bak_v2/）", file=sys.stderr)
        return 2
    if not os.path.exists(GEN):
        print(f"[!] 找不到 AI 重绘图: {GEN}", file=sys.stderr)
        return 2

    orig = Image.open(PRISTINE).convert("RGBA")
    w, h = orig.size
    gen = Image.open(GEN).convert("RGB").resize((w, h), Image.LANCZOS)

    o = np.array(orig).astype(np.float32)
    g = np.array(gen).astype(np.float32)
    mask = build_mask(o[:, :, :3], g, w, h)[:, :, None]

    # 合成：只改 RGB，alpha 完全沿用原图（保持原有抠图）
    blended = o[:, :, :3] * (1.0 - mask) + g * mask
    out = orig.copy()
    out.paste(Image.fromarray(blended.astype(np.uint8)), (0, 0))
    out.save(DST_SRC, "PNG")

    print(f"[ok] {os.path.basename(DST_SRC)}  {w}x{h}  合成像素 {int((mask > 0.05).sum())}")
    print(f"[i] 原始空眼图保留在 {os.path.relpath(PRISTINE, ROOT)}")
    print("[i] 下一步: python tools/soften_portraits.py")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
