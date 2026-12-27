#!/usr/bin/env python3
"""把浅底深图案的 UI 资源转成深色主题适配版。

处理规则：
  - 近白像素 -> 完全透明（去掉白底）
  - 深色图案 -> 保留色相、提亮到高亮色
这样 logo 与图标在深色底上仍然清晰，且不留白方块。

用法: python tools/darken_ui_assets.py
"""
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# (相对路径, 提亮目标色 RGB)  —— None 表示保留原色相只提亮
TARGETS = [
    ("assets/ui/icons/gear.png", (0.259, 0.839, 0.918)),
    ("assets/ui/icons/exit.png", (0.925, 0.949, 0.980)),
    ("assets/ui/icons/lock.png", (0.549, 0.596, 0.678)),
]

WHITE_CUT = 0.86     # 亮度高于此值 -> 透明
INK_FLOOR = 0.55     # 亮度低于此值 -> 完全不透明


def process(path: str, tint) -> str:
    src = os.path.join(ROOT, path)
    if not os.path.exists(src):
        return f"[skip] 不存在 {path}"

    im = Image.open(src).convert("RGBA")
    w, h = im.size
    px = im.load()
    out = Image.new("RGBA", (w, h))
    op = out.load()

    for y in range(h):
        for x in range(w):
            r, g, b, a0 = px[x, y]
            lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
            # 白底 -> 透明，深墨 -> 实心，中间做过渡，保留描边细腻感
            if lum >= WHITE_CUT:
                aa = 0.0
            elif lum <= INK_FLOOR:
                aa = 1.0
            else:
                aa = (WHITE_CUT - lum) / (WHITE_CUT - INK_FLOOR)
            aa = aa * (a0 / 255.0)

            if tint is not None:
                nr, ng, nb = [int(c * 255) for c in tint]
            else:
                # 保留原色相，把亮度拉伸到 0.80..1.0，避免深色图案在深底上看不见
                scale = 1.0
                if lum > 0.01:
                    scale = min(1.35, 0.82 / max(lum, 0.35))
                nr = min(255, int(r * scale))
                ng = min(255, int(g * scale))
                nb = min(255, int(b * scale))
            op[x, y] = (nr, ng, nb, int(aa * 255))

    # 覆盖原文件：Godot 会重新导入
    out.save(src, "PNG")
    # 同时清掉 .import，强制重新导入（体积/内容都变了）
    imp = src + ".import"
    if os.path.exists(imp):
        os.remove(imp)
    return f"[ok] {path}  {w}x{h}"


def main() -> int:
    if not os.path.isdir(os.path.join(ROOT, "assets")):
        print("[!] 不在项目根目录运行", file=sys.stderr)
        return 2
    for path, tint in TARGETS:
        print(process(path, tint))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
