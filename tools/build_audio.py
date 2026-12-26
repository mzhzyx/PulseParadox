#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""音频构建脚本（构建期工具）

把下载的 CC0 / 授权音乐转成 OGG Vorbis，并按游戏需要重命名；
把 Kenney 等 CC0 音效包整理成 SfxPlayer.BANK_PATHS 期望的文件名。

授权：
  - 音乐：Tricks & Traps《Free Rhythm Game Music Pack 1》CC0 1.0
  - 音效：Kenney《UI SFX set》CC0 1.0
  - ch0 的 Unrestrained Truth 由 XH (SG) 授权，需用户自行放入音频文件
"""

import os
import sys

import numpy as np
import soundfile as sf

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MUSIC_OUT = os.path.join(ROOT, "assets", "music")
SFX_OUT = os.path.join(ROOT, "assets", "sfx")
SRC_MUSIC = r"C:\tools\music_dl"
SRC_SFX = r"C:\tools\sfx_dl"

# 游戏内使用的曲目 -> 源文件
MUSIC_MAP = {
    "ch1_ascend":            ("1_ascend.wav",            "Ascend",            "Tricks & Traps", 130),
    "ch2_the_lab":           ("4_the_lab.wav",           "The Lab",           "Tricks & Traps", 144),
    "ch3_psychic":           ("10_psychic.wav",          "Psychic",           "Tricks & Traps", 190),
    "ch4_lost_utopia":       ("7_lost_utopia.wav",       "Lost Utopia",       "Tricks & Traps", 127),
    "ch0_flying_temple":     ("5_flying_temple.wav",     "Flying Temple",     "Tricks & Traps", 128),
    "menu_bgm":              ("3_bow_for_me.wav",        "Bow For Me",        "Tricks & Traps", 157),
    "story_bgm":             ("9_vessel_of_eternity.wav", "Vessel of Eternity", "Tricks & Traps", 150),
    # 附录 / 备用曲目
    "extra_starting_over":   ("2_starting_over.wav",     "Starting Over",     "Tricks & Traps", 122),
    "extra_glory_days":      ("6_glory_days.wav",        "Glory Days",        "Tricks & Traps", 184),
    "extra_passing_timeline": ("8_passing_timeline.wav", "Passing Timeline",  "Tricks & Traps", 176),
}

# SfxPlayer.BANK_PATHS 对应的实际来源
SFX_MAP = {
    "tap":           os.path.join(SRC_SFX, "ex_ui", "click1.wav"),
    "tap_great":     os.path.join(SRC_SFX, "ex_ui", "click2.wav"),
    "tap_good":      os.path.join(SRC_SFX, "ex_ui", "click3.wav"),
    "tap_perfect":   os.path.join(SRC_SFX, "ex_ogg", "ui_ogg", "ding_deep.ogg"),
    "miss":          os.path.join(SRC_SFX, "ex_ogg", "ui_ogg", "negative_sound.ogg"),
    "combo_up":      os.path.join(SRC_SFX, "bing1.wav"),
    "ui_move":       os.path.join(SRC_SFX, "ex_ui", "rollover1.wav"),
    "ui_confirm":    os.path.join(SRC_SFX, "ex_ui", "switch2.wav"),
    "ui_back":       os.path.join(SRC_SFX, "ex_ui", "switch1.wav"),
    "paradox":       os.path.join(SRC_SFX, "ex_ogg", "ui_ogg", "alarm.ogg"),
    "chapter_clear": os.path.join(SRC_SFX, "ex_ogg", "ui_ogg", "chimes.ogg"),
    "page":          os.path.join(SRC_SFX, "ex_ui", "click5.wav"),
}


def to_ogg(src, dst, sr_target=44100):
    """WAV/OGG -> OGG Vorbis

    注意：libsndfile 的 Ogg Vorbis 编码器在一次性写入大块数据时会崩溃，
    因此这里改为按块流式写入。
    """
    data, sr = sf.read(src, always_2d=True)
    if sr != sr_target:
        # 线性重采样（仅素材采样率异常时才会走到）
        idx = np.linspace(0, data.shape[0] - 1, int(data.shape[0] * sr_target / sr))
        data = data[idx]
        sr = sr_target
    channels = data.shape[1]
    chunk = sr_target  # 1 秒一块
    with sf.SoundFile(dst, "w", samplerate=sr, channels=channels,
                       format="OGG", subtype="VORBIS") as f:
        for i in range(0, data.shape[0], chunk):
            f.write(data[i:i + chunk])
    return os.path.getsize(src), os.path.getsize(dst)


def main():
    os.makedirs(MUSIC_OUT, exist_ok=True)
    os.makedirs(SFX_OUT, exist_ok=True)

    print("=== 音乐 ===")
    manifest = []
    for name, (src_name, title, author, bpm) in MUSIC_MAP.items():
        src = os.path.join(SRC_MUSIC, src_name)
        dst = os.path.join(MUSIC_OUT, name + ".ogg")
        if not os.path.exists(src):
            print("  跳过（缺源文件）：%s" % src_name)
            continue
        if os.path.exists(dst):
            print("  已存在，跳过：%s.ogg" % name)
            manifest.append((name, title, author, bpm, dst))
            continue
        try:
            a, b = to_ogg(src, dst)
            print("  %-26s %6.1f MB -> %5.2f MB  (%s / %s / %d BPM)"
                  % (name, a / 1048576.0, b / 1048576.0, title, author, bpm))
        except Exception as exc:
            print("  失败 %s: %s" % (name, exc))
            continue
        manifest.append((name, title, author, bpm, dst))

    print("=== 音效 ===")
    for name, src in SFX_MAP.items():
        dst = os.path.join(SFX_OUT, name + ".ogg")
        if not os.path.exists(src):
            print("  跳过（缺源文件）：%s" % src)
            continue
        if src.endswith(".ogg"):
            with open(src, "rb") as f:
                data = f.read()
            with open(dst, "wb") as f:
                f.write(data)
            print("  %-16s 直接复制 ogg" % name)
            continue
        try:
            a, b = to_ogg(src, dst)
            print("  %-16s %6.1f KB -> %5.1f KB" % (name, a / 1024.0, b / 1024.0))
        except Exception as exc:
            print("  失败 %s: %s" % (name, exc))

    # 版权说明
    with open(os.path.join(SFX_OUT, "CREDITS.md"), "w", encoding="utf-8") as f:
        f.write("# 音效来源与授权\n\n")
        f.write("| 文件 | 原始素材 | 作者 / 授权 |\n|---|---|---|\n")
        for name, src in SFX_MAP.items():
            rel = os.path.relpath(src, SRC_SFX).replace("\\", "/")
            if "ex_ui" in rel:
                author = "Kenney《UI SFX set》CC0 1.0"
            elif "ex_ogg" in rel:
                author = "UI SFX 音效包 CC0 1.0"
            else:
                author = "Kenney 音效包 CC0 1.0"
            f.write("| %s.ogg | %s | %s |\n" % (name, rel, author))
        f.write("\n全部音效可在商业项目中自由使用，署名非强制但此处保留出处。\n")

    with open(os.path.join(MUSIC_OUT, "CREDITS.md"), "w", encoding="utf-8") as f:
        f.write("# 音乐来源与授权\n\n")
        f.write("| 文件 | 曲名 | 原作者 | 授权 |\n|---|---|---|---|\n")
        for name, title, author, bpm, _p in manifest:
            f.write("| %s.ogg | %s | %s | CC0 1.0 Universal (Public Domain) |\n"
                    % (name, title, author))
        f.write("\n")
        f.write("另：`ch0_unrestrained_truth.ogg` 预定为 **Unrestrained Truth — XH (SG)**，\n")
        f.write("由作者授权使用，需自行放入音频文件后即可生效。\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
