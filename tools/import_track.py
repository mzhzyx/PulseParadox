#!/usr/bin/env python3
"""把授权曲目 FLAC 转成 Godot 可直接导入的 OGG Vorbis。

用法:
    python tools/import_track.py <flac路径> <输出名>

示例:
    python tools/import_track.py "D:/mymusic/songsdownload/VipSongsDownload/XH - Unrestrained Truth.flac" ch0_unrestrained_truth

实现说明：
  libsndfile 的 Vorbis 编码器在一次性写入超大 Float32 缓冲时会栈溢出
  （实测 299s/44.1kHz 立体声直接 sf.write 触发 stack overflow）。
  因此改为**分块读写 + blocks 编码**，每次只喂一小段给编码器。
"""
import os
import sys
import time

import numpy as np
import soundfile as sf

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "music")
BLOCK = 44100 * 10          # 每块 10 秒


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    src = sys.argv[1]
    name = sys.argv[2]
    if not os.path.exists(src):
        print(f"[!] 找不到源文件: {src}", file=sys.stderr)
        return 2
    os.makedirs(OUT_DIR, exist_ok=True)
    dst = os.path.join(OUT_DIR, f"{name}.ogg")
    tmp_wav = os.path.join(OUT_DIR, f".{name}.tmp.wav")

    t = time.time()
    info = sf.info(src)
    print(f"[i] 源: {info.channels}ch {info.samplerate}Hz {info.frames}帧 {info.duration:.1f}s {info.format}/{info.subtype}")

    # 第一段：分块读 FLAC -> 写 PCM16 WAV（WAV 写入不涉及 Vorbis 递归）
    with sf.SoundFile(src, "r") as fi, sf.SoundFile(
            tmp_wav, "w", samplerate=fi.samplerate, channels=fi.channels,
            format="WAV", subtype="PCM_16") as fo:
        n = 0
        while True:
            block = fi.read(BLOCK, dtype="float32", always_2d=True)
            if block.shape[0] == 0:
                break
            fo.write(block)
            n += block.shape[0]
            print(f"\r   转码中 {n}/{fi.frames}  {100.0 * n / fi.frames:5.1f}%", end="")
    print(f"\n[i] 中间 WAV 完成 {time.time() - t:.1f}s")

    # 第二段：从 WAV 分块编码为 OGG（同样分块喂编码器，规避栈溢出）
    t2 = time.time()
    with sf.SoundFile(tmp_wav, "r") as fi, sf.SoundFile(
            dst, "w", samplerate=fi.samplerate, channels=fi.channels,
            format="OGG", subtype="VORBIS") as fo:
        n = 0
        while True:
            block = fi.read(BLOCK, dtype="float32", always_2d=True)
            if block.shape[0] == 0:
                break
            fo.write(block)
            n += block.shape[0]
            print(f"\r   编码中 {n}/{fi.frames}  {100.0 * n / fi.frames:5.1f}%", end="")
    print()

    try:
        os.remove(tmp_wav)
    except OSError:
        pass
    print(f"[ok] 写出 {os.path.relpath(dst, ROOT)}  {os.path.getsize(dst) / 1048576:.2f}MB  "
          f"总用时 {time.time() - t:.1f}s")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
