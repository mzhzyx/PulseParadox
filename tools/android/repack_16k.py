#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""重打包 APK，修复 Android 15/16（16KB page size）启动闪退。

问题根因：
  原生库 lib/*.so 在 APK 里是 deflate 压缩（method=8）且未按 16KB 对齐。
  Android 16 起系统页大小变成 16KB，加载器要求这些 .so 必须
  「未压缩存储 + 16KB 对齐（zipalign -P 16）」，否则 dlopen 失败 → 进程秒退。

修复流程（Android 官方 zipalign 文档的顺序）：
  1) 解包原 APK
  2) 重打包：lib/**/*.so 一律 ZIP_STORED（不压缩）
  3) zipalign -P 16 -f 4  （16KB 页对齐；-f 允许覆盖已存在对齐）
  4) apksigner 重新签名（zipalign 必须在签名前做，签名会破坏对齐）

用法：
  python tools/android/repack_16k.py <in.apk> <out.apk> [--ks debug.keystore]

Copyright © 2026 mzhzyx · github.com/mzhzyx · QQ 2807043960 · zyx7263@qq.com
"""

import os
import shutil
import subprocess
import sys
import tempfile
import zipfile

SDK = os.environ.get("ANDROID_SDK_ROOT") or r"E:\AndroidSDK"
BT = os.path.join(SDK, "build-tools", "35.0.0")
ZIPALIGN = os.path.join(BT, "zipalign.exe")
APKSIGNER = os.path.join(BT, "apksigner.bat")
JAVA = os.environ.get("JAVA_HOME", r"E:\AndroidSDK\jdk")


def log(msg: str) -> None:
    print(f"[repack] {msg}", flush=True)


def is_native_lib(name: str) -> bool:
    """需要 16KB 对齐的原生库：lib/<abi>/*.so"""
    return name.startswith("lib/") and name.endswith(".so")


def repack(in_apk: str, out_apk: str) -> None:
    tmp = tempfile.mkdtemp(prefix="pp_repack_")
    raw_zip = os.path.join(tmp, "raw.apk")

    # ---- 1) 重打包：.so 走 ZIP_STORED，其余保持压缩 ----
    src = zipfile.ZipFile(in_apk, "r")
    dst = zipfile.ZipFile(raw_zip, "w", zipfile.ZIP_DEFLATED)
    stored = 0
    for info in src.infolist():
        data = src.read(info.filename)
        if is_native_lib(info.filename):
            # 用 ZIP_STORED 写入，并保留原外部属性（权限位）
            zi = zipfile.ZipInfo(info.filename, date_time=info.date_time)
            zi.compress_type = zipfile.ZIP_STORED
            zi.external_attr = info.external_attr
            zi.internal_attr = info.internal_attr
            zi.create_system = info.create_system
            dst.writestr(zi, data)
            stored += 1
        else:
            zi = zipfile.ZipInfo(info.filename, date_time=info.date_time)
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.external_attr = info.external_attr
            zi.internal_attr = info.internal_attr
            zi.create_system = info.create_system
            dst.writestr(zi, data)
    dst.close()
    src.close()
    log(f"重打包完成：{stored} 个 .so 改为 STORED（未压缩）")

    # ---- 2) zipalign -P 16（16KB 页对齐） ----
    aligned = os.path.join(tmp, "aligned.apk")
    subprocess.run(
        [ZIPALIGN, "-P", "16", "-f", "-v", "4", raw_zip, aligned],
        check=True,
    )
    log("zipalign -P 16 完成（16KB 页对齐 + 4 字节对齐）")

    # ---- 3) 重新签名 ----
    # 用 Godot 的 debug keystore；没有的话退回原 APK 的签名做法
    ks = os.environ.get("PP_KEYSTORE", r"C:\Users\Lenovo\AppData\Roaming\Godot\keystores\debug.keystore")
    if not os.path.exists(ks):
        fallback = r"C:\Users\Lenovo\WorkBuddy\2026-12-24-21-31-11\PulseParadox\build\debug.keystore"
        if os.path.exists(fallback):
            ks = fallback
    if not os.path.exists(ks):
        shutil.copy(aligned, out_apk)
        log(f"未找到 keystore，已输出未签名 APK：{out_apk}")
        shutil.rmtree(tmp, ignore_errors=True)
        return

    env = dict(os.environ)
    env["JAVA_HOME"] = JAVA
    env["PATH"] = os.path.join(JAVA, "bin") + os.pathsep + env.get("PATH", "")
    subprocess.run(
        [APKSIGNER, "sign",
         "--ks", ks,
         "--ks-pass", "pass:android",
         "--ks-key-alias", "androiddebugkey",
         "--key-pass", "pass:android",
         "--out", out_apk,
         aligned],
        check=True, env=env,
    )
    log(f"签名完成 → {out_apk}")
    shutil.rmtree(tmp, ignore_errors=True)


def data_offset(apk: str, info: zipfile.ZipInfo) -> int:
    """ZIP 本地头里，条目『真实数据』的起始偏移。

    关键：16KB 对齐校验的是数据偏移，**不是**本地头偏移。
      数据偏移 = 本地头偏移 + 30（固定本地头长度）
                 + 文件名长度 + extra 字段长度
    只算 header_offset % 16384 会误判（zipalign 也按数据偏移判定）。
    """
    with open(apk, "rb") as f:
        f.seek(info.header_offset)
        raw = f.read(30)
    if len(raw) < 30:
        return -1
    # 本地文件头前 30 字节：sig(4) ver(2) flag(2) method(2) time(2) date(2)
    #                      crc(4) csize(4) usize(4) nlen(2) elen(2)
    nlen = int.from_bytes(raw[26:28], "little")
    elen = int.from_bytes(raw[28:30], "little")
    return info.header_offset + 30 + nlen + elen


def verify(apk: str) -> None:
    """校验：.so 是否 STORED，且数据起始是否 16KB 对齐"""
    z = zipfile.ZipFile(apk)
    ok = True
    for i in z.infolist():
        if is_native_lib(i.filename):
            stored = i.compress_type == zipfile.ZIP_STORED
            off = data_offset(apk, i)
            aligned = off >= 0 and (off % 16384) == 0
            flag = "OK " if (stored and aligned) else "BAD"
            if not (stored and aligned):
                ok = False
            log(f"  {flag} {i.filename:44s} stored={stored} "
                f"data_off={off} off%16384={off % 16384}")
    if ok:
        log("校验通过：全部原生库未压缩且数据起始 16KB 对齐")
    else:
        log("校验失败：仍有 .so 未满足 16KB 要求")
        sys.exit(1)


if __name__ == "__main__":
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(2)
    repack(sys.argv[1], sys.argv[2])
    verify(sys.argv[2])
