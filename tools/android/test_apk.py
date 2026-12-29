#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""在已启动的模拟器上安装 APK，冷启动并抓取崩溃日志。

用法：
  python tools/android/test_apk.py build/xxx.apk [--wait 15] [--shot out.png]

判定：
  · 启动后进程仍存活  → OK
  · 进程消失 / crash buffer 有 SIGSEGV/UnsatisfiedLinkError → 打印关键日志

Copyright © 2026 mzhzyx · github.com/mzhzyx · QQ 2807043960 · zyx7263@qq.com
"""
import argparse
import os
import subprocess
import sys
import time

SDK = os.environ.get("PP_ANDROID_SDK") or r"E:\AndroidSDK"
ADB = os.path.join(SDK, "platform-tools", "adb.exe")
PKG = "com.mzhzyx.pulseparadox"


def adb(*args, **kw):
    return subprocess.run([ADB, *args], capture_output=True, text=True, **kw)


def sh(cmd: str) -> str:
    return (adb("shell", cmd).stdout or "")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("apk")
    ap.add_argument("--wait", type=float, default=18.0)
    ap.add_argument("--shot", metavar="PNG")
    a = ap.parse_args()

    if not os.path.exists(a.apk):
        print(f"!! 找不到 {a.apk}")
        return 2

    dev = adb("devices").stdout or ""
    if "device" not in dev.split("\n")[-2] if len(dev.split("\n")) > 1 else True:
        if "device" not in dev:
            print("!! 无在线设备")
            return 2

    print(f"[test] 页大小 = {sh('getconf PAGE_SIZE').strip()}")
    print(f"[test] 安装 {a.apk} ...")
    adb("logcat", "-c")
    p = adb("install", "-r", a.apk)
    print("        " + (p.stdout or "").strip().replace("\n", " | "))
    if "Success" not in (p.stdout or ""):
        print("        " + (p.stderr or "").strip()[:400])
        return 3

    adb("shell", "am", "force-stop", PKG)
    print("[test] 冷启动 ...")
    adb("shell", "monkey", "-p", PKG, "-c", "android.intent.category.LAUNCHER", "1")
    time.sleep(a.wait)

    pid = sh(f"pidof {PKG}").strip()
    print(f"[test] 启动 {a.wait:.0f}s 后 pid = {pid or '(空)'}")

    if a.shot:
        p2 = subprocess.run([ADB, "exec-out", "screencap", "-p"],
                            capture_output=True)
        with open(a.shot, "wb") as f:
            f.write(p2.stdout)
        print(f"[test] 截图 → {a.shot}")

    # 抓关键日志
    log = adb("logcat", "-d", "-v", "brief").stdout or ""
    keys = ("Godot", "UnsatisfiedLinkError", "dlopen", "SIGSEGV", "FATAL",
            "AndroidRuntime", "tombstone", "PAGE(16384)", "linker",
            "libgodot_android")
    print("\n[test] === 关键日志 ===")
    n = 0
    for line in log.splitlines():
        if any(k in line for k in keys) and "Permission Denial" not in line:
            print("   " + line[:150])
            n += 1
            if n > 45:
                print("   ...")
                break
    crash = adb("logcat", "-d", "-b", "crash", "-v", "brief").stdout or ""
    if crash.strip():
        print("\n[test] === crash buffer ===")
        for line in crash.splitlines()[:40]:
            print("   " + line[:150])

    if pid:
        print("\n[test] 结果：OK —— 进程存活，未闪退")
        return 0
    print("\n[test] 结果：FAIL —— 进程已消失（闪退）")
    return 1


if __name__ == "__main__":
    sys.exit(main())
