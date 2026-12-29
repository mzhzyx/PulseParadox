"""创建并启动 Android x86_64 模拟器（无窗口 headless，用于脚本化 APK 验证）

依赖：E:\\AndroidSDK 已由 bootstrap_sdk.py 装好
      （emulator + system-images;android-34;google_apis;x86_64）

★ 本机资源约束（8 逻辑核 / 7.7GB RAM，C 盘仅 ~16GB 空闲）★
  曾用默认 pixel_2（4 核 / 2GB RAM / 1080x1920@420dpi 软渲染）直接把机器压死重启。
  因此本脚本刻意降配：
    · AVD 数据全部落在 E 盘（ANDROID_AVD_HOME），不碰 C 盘
    · RAM 1024MB、2 核（够跑 1280x720 的 2D 音游）
    · 分辨率直接对齐游戏的 1280x720（省下 1080p→720p 缩放开销）
    · dataPartition 2GB（默认 6.4GB 会往磁盘写巨量镜像）
  启动前请关掉微信 / QQ / 网易云等占内存的程序。

用法：
    python tools/android/run_avd.py --recreate        # 删旧的重建（推荐先跑）
    python tools/android/run_avd.py --create
    python tools/android/run_avd.py --start           # headless：仅后台跑，无窗口
    python tools/android/run_avd.py --start --window  # 带窗口：屏幕上能看到模拟器
    python tools/android/run_avd.py --stop
    python tools/android/run_avd.py --status
    python tools/android/run_avd.py --shot out.png    # 截取模拟器当前画面

★ headless vs 窗口 ★
  默认 `-no-window`（进程名会变成 qemu-system-x86_64-headless），
  屏幕上**看不到模拟器**，只适合脚本化截图验证。
  要在桌面上操作模拟器，必须加 `--window`。
"""
from __future__ import annotations

import argparse
import os
import re
import subprocess
import time

SDK = os.environ.get("PP_ANDROID_SDK") or r"E:\AndroidSDK"
AVD_NAME = os.environ.get("PP_AVD") or "pp_test"
# ★ AVD 数据目录放 E 盘，否则 6.4GB 的 userdata 会啃掉本就紧张的 C 盘
AVD_HOME = os.path.join(SDK, "avd")
# 系统镜像 API 级别：默认 34；验证 Android 15/16 的 16KB 页兼容时用 36。
API = os.environ.get("PP_API") or "34"
# 镜像 tag：默认 google_apis；16KB 页环境用 google_apis_ps16k
TAG = os.environ.get("PP_TAG") or "google_apis"
PKG = f"system-images;android-{API};{TAG};x86_64"

# 降配参数
RAM_MB = 1024
CORES = 2
LCD_W, LCD_H, LCD_DPI = 1280, 720, 240
DATA_PART_MB = 2048

ADB = os.path.join(SDK, "platform-tools", "adb.exe")
EMU = os.path.join(SDK, "emulator", "emulator.exe")
AVDMAN = os.path.join(SDK, "cmdline-tools", "latest", "bin", "avdmanager.bat")
JDK = os.path.join(SDK, "jdk")


def env() -> dict:
    e = dict(os.environ)
    e["JAVA_HOME"] = JDK
    e["PATH"] = JDK + os.pathsep + e.get("PATH", "")
    e["ANDROID_HOME"] = SDK
    e["ANDROID_SDK_ROOT"] = SDK
    e["ANDROID_AVD_HOME"] = AVD_HOME
    return e


def run(cmd, **kw):
    print("  $ " + " ".join(str(c) for c in cmd))
    return subprocess.run([str(c) for c in cmd], env=env(), **kw)


def avd_exists() -> bool:
    p = run([EMU, "-list-avds"], capture_output=True, text=True)
    return AVD_NAME in (p.stdout or "").split()


def delete_avd() -> None:
    if not avd_exists():
        print(f"  AVD {AVD_NAME} 不存在，无需删除")
        return
    print(f" 删除旧 AVD {AVD_NAME}")
    run([AVDMAN, "delete", "avd", "-n", AVD_NAME], input="\n",
        capture_output=True, text=True)
    # avdmanager 有时留残壳，手动清干净
    import shutil
    for p in (os.path.join(AVD_HOME, AVD_NAME + ".avd"),
              os.path.join(AVD_HOME, AVD_NAME + ".ini")):
        if os.path.isdir(p):
            shutil.rmtree(p, ignore_errors=True)
        elif os.path.isfile(p):
            try:
                os.remove(p)
            except OSError:
                pass


def _patch_config_ini() -> None:
    """avdmanager 生成的 config.ini 用 pixel_2 默认值（4 核 / 2GB / 1080p），
    这里按本机条件改写。"""
    cfg = os.path.join(AVD_HOME, AVD_NAME + ".avd", "config.ini")
    if not os.path.exists(cfg):
        raise SystemExit(f"!! 找不到 {cfg}")
    patched = {
        "hw.ramSize": str(RAM_MB),
        "hw.cpu.ncore": str(CORES),
        "hw.lcd.width": str(LCD_W),
        "hw.lcd.height": str(LCD_H),
        "hw.lcd.density": str(LCD_DPI),
        "hw.gpu.enabled": "yes",
        "hw.gpu.mode": "swiftshader_indirect",
        "disk.dataPartition.size": str(DATA_PART_MB) + "M",
        "hw.keyboard": "yes",
        # 关掉用不上的传感器/摄像头/音频，减少 CPU 与内存开销
        "hw.camera.back": "none",
        "hw.camera.front": "none",
        "hw.sensors.orientation": "no",
        "hw.sensors.proximity": "no",
        "hw.audioInput": "no",
        "hw.audioOutput": "no",
    }
    with open(cfg, "r", encoding="utf-8") as f:
        lines = f.read().splitlines()
    out, seen = [], set()
    for ln in lines:
        m = re.match(r"([^=]+)=.*", ln)
        if m and m.group(1).strip() in patched:
            k = m.group(1).strip()
            out.append(f"{k} = {patched[k]}")
            seen.add(k)
        else:
            out.append(ln)
    for k, v in patched.items():
        if k not in seen:
            out.append(f"{k} = {v}")
    with open(cfg, "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")
    print(f" ✓ 已降配 {cfg}")
    for k in ("hw.ramSize", "hw.cpu.ncore", "hw.lcd.width", "hw.lcd.height",
              "disk.dataPartition.size", "hw.gpu.mode"):
        print(f"     {k} = {patched[k]}")


def create_avd(recreate: bool = False) -> None:
    os.makedirs(AVD_HOME, exist_ok=True)
    if recreate:
        delete_avd()
    if avd_exists():
        print(f"  AVD {AVD_NAME} 已存在，跳过创建")
        _patch_config_ini()
        return
    print(f" 创建 AVD {AVD_NAME}（{PKG}）")
    # 需要接受 "Do you wish to create a custom hardware profile? [no]"
    p = subprocess.run(
        [AVDMAN, "create", "avd", "-n", AVD_NAME, "-k", PKG, "-d", "pixel_2"],
        env=env(), input="no\n", capture_output=True, text=True,
    )
    if p.returncode != 0:
        print(p.stdout[-2000:] if p.stdout else "")
        print(p.stderr[-2000:] if p.stderr else "")
        raise SystemExit("avdmanager 创建失败")
    _patch_config_ini()


def adb(*args, **kw):
    return subprocess.run([ADB, *args], env=env(), capture_output=True,
                          text=True, **kw)


def devices() -> list:
    p = adb("devices")
    out = []
    for line in (p.stdout or "").splitlines()[1:]:
        if "\t" in line:
            name, state = line.split("\t", 1)
            if state.strip():
                out.append(name.strip())
    return out


def wait_boot(timeout: float = 900.0) -> bool:
    print(" 等待设备上线……")
    t0 = time.time()
    while time.time() - t0 < timeout:
        if devices():
            break
        time.sleep(5)
    else:
        print(" !! 超时：无设备。看 tools/android/emulator_log.txt")
        return False
    print(f" 设备上线：{devices()}")
    print(" 等待 boot 完成（sys.boot_completed）……")
    while time.time() - t0 < timeout:
        p = adb("shell", "getprop", "sys.boot_completed")
        if "1" in (p.stdout or ""):
            p2 = adb("shell", "pm", "path", "android")
            if "package:" in (p2.stdout or ""):
                print(f" boot 完成（用时 {time.time() - t0:.0f}s）")
                return True
        time.sleep(6)
    print(" !! 超时：boot 未完成")
    return False


def start(window: bool = False) -> None:
    create_avd()
    if devices():
        print(" 已有设备在线，跳过启动")
    else:
        mode = "窗口" if window else "headless"
        print(f" 启动模拟器（{mode} / RAM {RAM_MB}MB / {CORES} 核 / {LCD_W}x{LCD_H}）")
        log = os.path.join(os.path.dirname(os.path.abspath(__file__)), "emulator_log.txt")
        args = [EMU]
        if not window:
            # ★ 必须放在 -avd 之前：emulator 会把 -avd 紧邻的 token 当作 AVD 名，
            #   插在中间会让它以为 AVD 叫 "-no-window"（曾导致启动失败）。
            args.append("-no-window")
        args += ["-avd", AVD_NAME,
                 "-no-audio", "-no-boot-anim",
                 "-gpu", "swiftshader_indirect",
                 "-no-snapshot",
                 "-memory", str(RAM_MB),
                 "-cores", str(CORES),
                 "-netdelay", "none", "-netspeed", "full",
                 "-accel", "auto"]
        subprocess.Popen(args, env=env(),
                         stdout=open(log, "w", encoding="utf-8"),
                         stderr=subprocess.STDOUT, cwd=SDK)
        print(f" 日志 → {log}")
    if not wait_boot():
        raise SystemExit(2)
    print(" ✓ 模拟器就绪")


def stop() -> None:
    adb("emu", "kill")
    print(" 已发送 kill")


def shot(out: str) -> None:
    p2 = subprocess.run([ADB, "exec-out", "screencap", "-p"], env=env(),
                        capture_output=True)
    with open(out, "wb") as f:
        f.write(p2.stdout)
    print(f" ✓ 截图 {out}（{len(p2.stdout)} bytes）")


def status() -> None:
    print(f"SDK      : {SDK}")
    print(f"AVD_HOME : {AVD_HOME}")
    print(f"ADB      : {'存在' if os.path.exists(ADB) else '缺失'}")
    print(f"EMU      : {'存在' if os.path.exists(EMU) else '缺失'}")
    print(f"JDK      : {'存在' if os.path.exists(JDK) else '缺失'}")
    print(f"AVD      : {'已建' if avd_exists() else '未建'}")
    print(f"设备     : {devices() or '无'}")
    cfg = os.path.join(AVD_HOME, AVD_NAME + ".avd", "config.ini")
    if os.path.exists(cfg):
        with open(cfg, encoding="utf-8") as f:
            txt = f.read()
        for k in ("hw.ramSize", "hw.cpu.ncore", "hw.lcd.width", "hw.lcd.height",
                  "disk.dataPartition.size", "hw.gpu.mode"):
            m = re.search(rf"{re.escape(k)}\s*=\s*(.*)", txt)
            if m:
                print(f"  {k} = {m.group(1).strip()}")


def main() -> None:
    global AVD_NAME, PKG, API, TAG
    ap = argparse.ArgumentParser()
    ap.add_argument("--create", action="store_true")
    ap.add_argument("--recreate", action="store_true")
    ap.add_argument("--start", action="store_true")
    ap.add_argument("--window", action="store_true",
                    help="带窗口启动（默认 headless，屏幕上看不到）")
    ap.add_argument("--stop", action="store_true")
    ap.add_argument("--status", action="store_true")
    ap.add_argument("--shot", metavar="OUT")
    ap.add_argument("--api", metavar="N",
                    help="系统镜像 API 级别（默认 34；用 36 验证 Android 16）")
    ap.add_argument("--tag", metavar="TAG",
                    help="镜像 tag（默认 google_apis；16KB 页用 google_apis_ps16k）")
    ap.add_argument("--name", metavar="AVD",
                    help="AVD 名称（默认 pp_test，--api 36 时建议 pp_test36）")
    a = ap.parse_args()
    if a.api:
        API = a.api
    if a.tag:
        TAG = a.tag
    PKG = f"system-images;android-{API};{TAG};x86_64"
    if a.name:
        AVD_NAME = a.name
    os.makedirs(os.path.dirname(os.path.abspath(__file__)), exist_ok=True)
    if a.recreate:
        create_avd(recreate=True)
    elif a.create:
        create_avd()
    elif a.start:
        start(window=a.window)
    elif a.stop:
        stop()
    elif a.shot:
        shot(a.shot)
    else:
        status()


if __name__ == "__main__":
    main()
