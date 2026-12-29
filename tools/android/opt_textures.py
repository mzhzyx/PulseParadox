#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把运行时真正加载的纹理切到 VRAM 压缩（ETC2/ASTC），降低 Android 内存占用。

背景：
  PortalParadox 所有纹理此前是 compress/mode=0（Lossless，RGBA8 全量存内存）。
  13 张活图 = 35 MB 纹理内存；Android 低 RAM 设备上叠加音频/引擎后易被系统杀进程
  （用户表现 = 启动闪退）。

做法：
  把「被 src/ 真正引用」的图改成 compress/mode=2（VRAM Compressed）
  + vram_texture=true，并删除旧 .ctex 强制重导。

★ 为什么 high_quality=false（走 ETC2 而非 ASTC）：
  实测（2026-12-29，Godot 4.8，同一张 1280×720 图）：
      high_quality=true  → 只生成 .astc / .bptc 变体
      high_quality=false → 生成 .etc2 / .s3tc 变体
  本项目 renderer=gl_compatibility（GLES3）。GLES 下 ETC2 是 ES 3.0 强制支持格式，
  ASTC 只是可选扩展 —— 若设备不支持 ASTC 且包内没有 ETC2 变体，Godot 会回退到
  **未压缩 RGBA8**，纹理内存直接 ×8，优化彻底失效（在低 RAM 设备上等于没做）。
  体积实测：不透明 1280×720 图 ETC2=0.44 MB vs ASTC=0.88 MB（ETC2 省一半）；
  带 alpha 图两者同为 0.93 MB。因此 ETC2 在兼容性与体积上双重占优，固定采用。
  （.import 的 metadata 仍写作 imported_formats=["s3tc_bptc","etc2_astc"]，这是
   项目级 import_etc2_astc 开关的结果，实际落盘格式以上面的 .ctex 后缀为准。）

用法：
  python tools/android/opt_textures.py            # 应用
  python tools/android/opt_textures.py --dry-run  # 只看不改

Copyright © 2026 mzhzyx · github.com/mzhzyx · QQ 2807043960 · zyx7263@qq.com
"""
import argparse
import os
import re
import sys

# 运行时真正加载的纹理（依据 src/ 引用扫描结果，见 2026-12-29 排查）
LIVE = [
    "assets/art/portrait/linche.png",
    "assets/art/portrait/zero.png",
    "assets/art/portrait/suwei.png",
    "assets/art/portrait/verity.png",
    "assets/art/portrait/echo.png",
    "assets/art/hd/city.png",
    "assets/art/hd/rift.png",
    "assets/art/hd/lab.png",
    "assets/art/hd/sanctum.png",
    "assets/ui/icon.png",
    "assets/ui/icons/exit.png",
    "assets/ui/icons/gear.png",
    "assets/ui/icons/lock.png",
]


def log(m: str) -> None:
    print(f"[texopt] {m}", flush=True)


def patch_import(imp: str, dry: bool) -> bool:
    t = open(imp, encoding="utf-8").read()
    before = t

    # 1) 压缩模式 → VRAM Compressed（ETC2，GLES3 强制格式）
    t = re.sub(r"compress/mode=(\d+)", "compress/mode=2", t)
    # 2) vram_texture 元数据 → true
    t = re.sub(r'"vram_texture": (true|false)', '"vram_texture": true', t)
    # 3) ★ high_quality=false：强制走 ETC2 而非仅 ASTC（见文件头说明）
    t = re.sub(r"compress/high_quality=(true|false)", "compress/high_quality=false", t)
    # 4) 关闭 3D 自动降级，避免误触发
    t = re.sub(r"detect_3d/compress_to=(\d+)", "detect_3d/compress_to=0", t)

    if t == before:
        return False
    if dry:
        return True          # ★ dry-run：只报告不落盘
    open(imp, "w", encoding="utf-8", newline="\n").write(t)
    return True


def verify() -> int:
    """硬校验：确认每张活图都存在 .etc2.ctex；只出现 .astc 即视为失败。
    这是防「ASTC-only → GLES 回退未压缩」的唯一关口。"""
    d = ".godot/imported"
    bad, ok = [], []
    for src in LIVE:
        base = os.path.basename(src)
        found_etc2 = found_astc = False
        for f in os.listdir(d) if os.path.isdir(d) else []:
            if f.startswith(base + "-") and f.endswith(".etc2.ctex"):
                found_etc2 = True
            if f.startswith(base + "-") and f.endswith(".astc.ctex"):
                found_astc = True
        if found_etc2:
            ok.append(base)
        else:
            bad.append(f"{base}（{'仅 ASTC' if found_astc else '无 VRAM 变体'}）")
    log(f"校验：ETC2 就绪 {len(ok)}/{len(LIVE)}")
    for b in bad:
        log(f"  ✗ {b}")
    return 0 if not bad else 1


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--verify", action="store_true",
                    help="只校验已导入的 .ctex 变体是否含 ETC2")
    a = ap.parse_args()

    if a.verify:
        return verify()

    n = 0
    for src in LIVE:
        imp = src + ".import"
        if not os.path.exists(src):
            log(f"  !! 源图缺失 {src}")
            continue
        if not os.path.exists(imp):
            log(f"  !! .import 缺失 {imp}")
            continue
        if patch_import(imp, a.dry_run):
            n += 1
            log(f"  ✓ mode=2 + vram=true + high_quality=false（ETC2）  {src}")

    # 删除旧 .ctex，强制重新导入
    if not a.dry_run:
        d = ".godot/imported"
        removed = 0
        if os.path.isdir(d):
            for f in os.listdir(d):
                if f.endswith(".ctex"):
                    os.remove(os.path.join(d, f))
                    removed += 1
        log(f"  已删除 {removed} 个旧 .ctex（触发重导）")

    log(f"完成：{n} 个文件{'（dry-run）' if a.dry_run else '已修改'}")
    log("下一步：godot --headless --import  然后  python opt_textures.py --verify")
    return 0


if __name__ == "__main__":
    sys.exit(main())
