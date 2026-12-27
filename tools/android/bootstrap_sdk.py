#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""一键引导 Android SDK（免安装、CLI 驱动、装到 E: 盘）

用途：在 Windows 上用命令行装出「platform-tools + emulator + 系统镜像」，
供 CI/脚本直接 adb install 我们的 APK 做真机级验证。

为什么要装到 E:：C 盘只剩 15 GB，而镜像解包后要 4~6 GB。

用法：
    python tools/android/bootstrap_sdk.py               # 全流程
    python tools/android/bootstrap_sdk.py --only tools  # 只装命令行工具

装完后的关键产物：
    <SDK>/platform-tools/adb.exe
    <SDK>/emulator/emulator.exe
    <SDK>/system-images/android-34/google_apis/x86_64/
"""

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
import urllib.request
import zipfile

# 默认装到 E:（C 盘空间不足）
SDK = os.environ.get("PP_ANDROID_SDK") or r"E:\AndroidSDK"

CMDLINE_URL = (
    "https://dl.google.com/android/repository/commandlinetools-win-13114758_latest.zip"
)

# sdkmanager / avdmanager 都需要 JDK。本机没有 Java，因此一并装一个便携 JDK 到 E:。
# 用 Microsoft Build of OpenJDK 17（LTS，sdkmanager 官方要求 ≥17）。
JDK_URL = "https://aka.ms/download-jdk/microsoft-jdk-17.0.13-windows-x64.zip"
JDK_DIR = os.environ.get("PP_JDK_DIR") or r"E:\AndroidSDK\jdk"

# 镜像选择说明：
#   google_apis（非 playstore）→ 允许 adb root，且自带 libndk_translation（ARM 翻译）
#   我们最终会把 APK 也导出 x86_64，所以翻译层只是兜底。
#   android-34 = Android 14，与 Godot 4.8 的默认 targetSdk 对齐。
PACKAGES = [
    "platform-tools",
    "emulator",
    "system-images;android-34;google_apis;x86_64",
    "platforms;android-34",
]


def log(msg: str) -> None:
    print(msg, flush=True)


def download(url: str, dst: str) -> None:
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    log("  下载 %s" % url)
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    tmp = dst + ".part"
    got = 0
    with urllib.request.urlopen(req, timeout=60) as r, open(tmp, "wb") as f:
        total = int(r.headers.get("Content-Length") or 0)
        while True:
            chunk = r.read(1024 * 256)
            if not chunk:
                break
            f.write(chunk)
            got += len(chunk)
            if total:
                pct = got * 100.0 / total
                print("\r  %.1f%%  (%.1f / %.1f MB)" % (pct, got / 1e6, total / 1e6),
                      end="", flush=True)
    print()
    os.replace(tmp, dst)
    log("  完成：%s（%.1f MB）" % (dst, os.path.getsize(dst) / 1e6))


SDKMANAGER_JAR_REL = os.path.join("cmdline-tools", "latest", "bin", "sdkmanager.bat")


def sdkmanager_path() -> str:
    return os.path.join(SDK, SDKMANAGER_JAR_REL)


def install_jdk() -> None:
    """装便携 JDK（sdkmanager 依赖 java）。已存在则跳过。"""
    exe = os.path.join(JDK_DIR, "bin", "java.exe")
    if os.path.exists(exe):
        log("[0/4] JDK 已就绪：%s" % exe)
        return
    log("[0/4] 安装便携 JDK → %s" % JDK_DIR)
    tmp_zip = os.path.join(tempfile.gettempdir(), "msjdk17.zip")
    if not os.path.exists(tmp_zip) or os.path.getsize(tmp_zip) < 100_000_000:
        download(JDK_URL, tmp_zip)
    else:
        log("  复用已下载的 %s" % tmp_zip)
    raw = JDK_DIR + "_raw"
    shutil.rmtree(raw, ignore_errors=True)
    os.makedirs(raw, exist_ok=True)
    log("  解包…")
    with zipfile.ZipFile(tmp_zip) as z:
        z.extractall(raw)
    # 包内顶层目录名形如 jdk-17.0.13+11，搬成固定路径
    entries = [d for d in os.listdir(raw) if os.path.isdir(os.path.join(raw, d))]
    if not entries:
        raise RuntimeError("JDK 解包失败：%s" % raw)
    shutil.rmtree(JDK_DIR, ignore_errors=True)
    shutil.move(os.path.join(raw, entries[0]), JDK_DIR)
    shutil.rmtree(raw, ignore_errors=True)
    if not os.path.exists(exe):
        raise RuntimeError("JDK 安装后找不到 java：%s" % exe)
    log("  JDK 就绪：%s" % exe)


def run_sdkmanager(args: list, auto_yes: bool = False) -> int:
    sm = sdkmanager_path()
    if not os.path.exists(sm):
        raise FileNotFoundError("找不到 sdkmanager：%s" % sm)
    env = dict(os.environ)
    env["ANDROID_HOME"] = SDK
    env["ANDROID_SDK_ROOT"] = SDK
    env["JAVA_HOME"] = JDK_DIR
    env["PATH"] = os.path.join(JDK_DIR, "bin") + os.pathsep + env.get("PATH", "")
    env["JAVA_TOOL_OPTIONS"] = "-Dfile.encoding=UTF-8"
    cmd = [sm] + args
    log("  > %s" % " ".join(cmd))
    if auto_yes:
        # sdkmanager --licenses 与安装确认都需要输入 y
        p = subprocess.Popen(cmd, stdin=subprocess.PIPE, env=env,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                             text=True, encoding="utf-8", errors="replace")
        try:
            p.stdin.write("y\n" * 400)
            p.stdin.flush()
        except Exception:
            pass
        for line in p.stdout:
            line = line.rstrip()
            if line:
                log("    " + line)
        p.wait()
        return p.returncode
    return subprocess.call(cmd, env=env)


def install_cmdline_tools() -> None:
    target_dir = os.path.join(SDK, "cmdline-tools", "latest")
    if os.path.exists(os.path.join(target_dir, "bin", "sdkmanager.bat")):
        log("[1/4] 命令行工具已就绪，跳过")
        return
    log("[1/4] 安装 Android 命令行工具 → %s" % SDK)
    tmp_zip = os.path.join(tempfile.gettempdir(), "cmdline-tools.zip")
    if not os.path.exists(tmp_zip) or os.path.getsize(tmp_zip) < 1_000_000:
        download(CMDLINE_URL, tmp_zip)
    else:
        log("  复用已下载的 %s" % tmp_zip)

    raw = os.path.join(SDK, "cmdline-tools", "_raw")
    if os.path.exists(raw):
        shutil.rmtree(raw, ignore_errors=True)
    os.makedirs(raw, exist_ok=True)
    log("  解包…")
    with zipfile.ZipFile(tmp_zip) as z:
        z.extractall(raw)
    # 官方包的目录名是 cmdline-tools，需要搬到 latest/
    src = os.path.join(raw, "cmdline-tools")
    if not os.path.isdir(src):
        raise RuntimeError("解包后找不到 cmdline-tools 目录：%s" % raw)
    if os.path.exists(target_dir):
        shutil.rmtree(target_dir, ignore_errors=True)
    shutil.move(src, target_dir)
    shutil.rmtree(raw, ignore_errors=True)
    log("  命令行工具就绪：%s" % sdkmanager_path())


def accept_licenses() -> None:
    log("[2/4] 接受 SDK 许可协议")
    rc = run_sdkmanager(["--licenses"], auto_yes=True)
    if rc != 0:
        log("  （许可命令返回 %d，继续尝试安装）" % rc)


def install_packages() -> None:
    log("[3/4] 安装 platform-tools / emulator / 系统镜像（这一步最久，约几 GB）")
    argv = ["--install"] + PACKAGES
    rc = run_sdkmanager(argv, auto_yes=True)
    if rc != 0:
        log("  sdkmanager 返回 %d，逐个重试缺失项…" % rc)
        for p in PACKAGES:
            log("  → 单独安装 %s" % p)
            run_sdkmanager(["--install", p], auto_yes=True)


def verify() -> None:
    log("[4/4] 校验产物")
    need = [
        os.path.join(SDK, "platform-tools", "adb.exe"),
        os.path.join(SDK, "emulator", "emulator.exe"),
    ]
    ok = True
    for p in need:
        e = os.path.exists(p)
        log("  %s %s" % ("✓" if e else "✗", p))
        ok = ok and e
    # 系统镜像目录（名称可能带变体后缀）
    img_root = os.path.join(SDK, "system-images", "android-34")
    found = []
    if os.path.isdir(img_root):
        for base, _dirs, files in os.walk(img_root):
            if "system.img" in files or "system.img.qcow2" in files:
                found.append(os.path.relpath(base, SDK))
    for f in found:
        log("  ✓ 系统镜像 %s" % f)
    if not found:
        log("  ✗ 未找到 android-34 系统镜像")
        ok = False
    log("  SDK 路径：%s" % SDK)
    log("  磁盘剩余：" + _free_space(SDK))
    log("==== %s ====" % ("全部就绪" if ok else "有缺失，见上方 ✗"))
    return ok


def _free_space(path: str) -> str:
    try:
        u = shutil.disk_usage(os.path.dirname(path) or path)
        return "%.1f GB / %.1f GB" % (u.free / 1e9, u.total / 1e9)
    except Exception:
        return "n/a"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", choices=["jdk", "tools", "packages", "verify"], default=None)
    a = ap.parse_args()
    log("Android SDK 引导：目标 %s" % SDK)

    if a.only == "jdk":
        install_jdk()
        return 0
    if a.only == "tools":
        install_cmdline_tools()
        return 0
    if a.only == "packages":
        install_jdk()
        accept_licenses()
        install_packages()
        return 0
    if a.only == "verify":
        return 0 if verify() else 1

    install_jdk()
    install_cmdline_tools()
    accept_licenses()
    install_packages()
    return 0 if verify() else 1


if __name__ == "__main__":
    sys.exit(main())
