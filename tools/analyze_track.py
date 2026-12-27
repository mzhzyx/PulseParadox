#!/usr/bin/env python3
"""分析音频：时长 / 采样率 / 节奏（BPM）/ 能量结构 / 建议预览点。

用法:
    python tools/analyze_track.py <音频路径>

输出用于谱面生成：BPM、每小节时长、能量分段（供编排与预览点选择）。
不依赖 librosa —— 用 numpy 自实现起搏检测：
  1. 频谱通量（spectral flux）→ 起搏包络 onset envelope
  2. 对包络做自相关 → 主干起搏周期 → BPM
  3. 用 BPM 网格对齐能量峰值 → 得到节拍相位
"""
import sys

import numpy as np
import soundfile as sf

SR_TARGET = 22050
HOP = 512
WIN = 2048


def load_mono(path: str):
    data, sr = sf.read(path, dtype="float32", always_2d=True)
    mono = data.mean(axis=1)
    if sr != SR_TARGET:
        # 简单线性重采样（够用于节奏分析）
        n = int(len(mono) * SR_TARGET / sr)
        idx = np.linspace(0, len(mono) - 1, n)
        mono = np.interp(idx, np.arange(len(mono)), mono).astype(np.float32)
        sr = SR_TARGET
    return mono, sr


def flux_envelope(mono: np.ndarray):
    n_frames = 1 + (len(mono) - WIN) // HOP
    frames = np.lib.stride_tricks.as_strided(
        mono, shape=(n_frames, WIN), strides=(HOP * mono.strides[0], mono.strides[0]))
    window = np.hanning(WIN).astype(np.float32)
    mag = np.abs(np.fft.rfft(frames * window, axis=1))
    # 对数压缩，抑制弱帧
    mag = np.log1p(mag * 10.0)
    # 频谱通量：只累加正向差分
    diff = np.diff(mag, axis=0)
    flux = np.maximum(diff, 0).sum(axis=1)
    flux = np.concatenate([[0.0], flux])
    return flux.astype(np.float32)


def estimate_bpm(flux: np.ndarray, sr: int) -> float:
    fps = sr / HOP
    # 去均值、归一化
    x = flux - flux.mean()
    ac = np.correlate(x, x, mode="full")[len(x) - 1:]
    ac = ac / (ac[0] + 1e-9)
    # 搜索 60~200 BPM
    lo = int(fps * 60 / 200)
    hi = min(int(fps * 60 / 60), len(ac) - 1)
    seg = ac[lo:hi]
    if len(seg) == 0:
        return 0.0
    lag = lo + int(np.argmax(seg))
    bpm = 60.0 * fps / lag
    # 折叠到 70~180 常用区间
    while bpm < 70:
        bpm *= 2
    while bpm > 180:
        bpm /= 2
    return bpm


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    path = sys.argv[1]
    info = sf.info(path)
    mono, sr = load_mono(path)
    dur = info.duration
    print(f"[i] {path}")
    print(f"    时长 {dur:.1f}s ({dur // 60:.0f}m{int(dur % 60):02d}s)  "
          f"{info.channels}ch {info.samplerate}Hz  {info.format}/{info.subtype}")

    flux = flux_envelope(mono)
    bpm = estimate_bpm(flux, sr)
    print(f"[i] 估计 BPM ≈ {bpm:.2f}  (小节 {4 * 60.0 / bpm:.2f}s)")

    # 能量分段：按 10s 窗求 RMS，标注强弱
    hop10 = int(10 * sr)
    nseg = int(len(mono) // hop10)
    segs = []
    for i in range(nseg):
        blk = mono[i * hop10:(i + 1) * hop10]
        rms = float(np.sqrt((blk ** 2).mean()))
        segs.append((i * 10, rms))
    rms_arr = np.array([s[1] for s in segs])
    med = float(np.median(rms_arr))
    print("[i] 能量分段(每10s, *相对中位):")
    line = ""
    for t, r in segs:
        rel = r / (med + 1e-9)
        bar = "#" * int(min(20, rel * 10))
        line += f"    {t:5d}s {rel:5.2f} {bar}\n"
    print(line, end="")

    # 建议预览点：能量最高的 30s 窗起点
    best_t, best_e = 0, -1
    for i in range(0, max(1, nseg - 3)):
        e = float(rms_arr[i:i + 3].sum())
        if e > best_e:
            best_e, best_t = e, segs[i][0]
    print(f"[i] 建议 preview_start ≈ {best_t}s（能量最集中窗口）")
    print(f"[i] 建议谱面终点 ≈ {min(dur, best_t + 120):.1f}s（前 2 分钟够用，避免冗长）")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
