#!/usr/bin/env python3
"""高精度 BPM 检测（多窗对比 + 抛物线插值 + 谐波校验）。

低帧率自相关的 BPM 分辨率很差（fps=43 时 lag16 的误差可达 ±10 BPM）。
这里改用：
  1. 更小 hop（256 → fps 86）提升分辨率；
  2. 抛物线插值把自相关峰定位到亚帧精度；
  3. 对候选值做谐波一致性校验（f, 2f, f/2 的相关和最大者为真值）。

用法: python tools/fit_tempo.py <音频路径>
"""
import sys

import numpy as np
import soundfile as sf

SR_TARGET = 22050
HOP = 256
WIN = 2048


def load_mono(path):
    data, sr = sf.read(path, dtype="float32", always_2d=True)
    mono = data.mean(axis=1)
    if sr != SR_TARGET:
        n = int(len(mono) * SR_TARGET / sr)
        mono = np.interp(np.linspace(0, len(mono) - 1, n),
                         np.arange(len(mono)), mono).astype(np.float32)
        sr = SR_TARGET
    return mono, sr


def flux(mono):
    nf = 1 + (len(mono) - WIN) // HOP
    fr = np.lib.stride_tricks.as_strided(
        mono, shape=(nf, WIN), strides=(HOP * mono.strides[0], mono.strides[0]))
    mag = np.log1p(np.abs(np.fft.rfft(fr * np.hanning(WIN).astype(np.float32), axis=1)) * 10.0)
    d = np.maximum(np.diff(mag, axis=0), 0).sum(axis=1)
    return np.concatenate([[0.0], d]).astype(np.float32)


def acf(x):
    x = x - x.mean()
    ac = np.correlate(x, x, "full")[len(x) - 1:]
    return ac / (ac[0] + 1e-9)


def parab(ac, i):
    """抛物线插值求亚帧峰值偏移。"""
    if i <= 0 or i >= len(ac) - 1:
        return float(i)
    a, b, c = ac[i - 1], ac[i], ac[i + 1]
    denom = (a - 2 * b + c)
    if abs(denom) < 1e-12:
        return float(i)
    return i + 0.5 * (a - c) / denom


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    path = sys.argv[1]
    mono, sr = load_mono(path)
    fps = sr / HOP
    f = flux(mono)
    ac = acf(f)
    print(f"[i] {path}\n    fps={fps:.2f}  frames={len(f)}  dur={len(mono)/sr:.1f}s")

    # 候选：lag 范围内局部极大
    lo, hi = int(fps * 60 / 220), int(fps * 60 / 55)
    cands = []
    for i in range(max(1, lo), min(hi, len(ac) - 1)):
        if ac[i] > ac[i - 1] and ac[i] >= ac[i + 1] and ac[i] > 0.2:
            cands.append((i, ac[i]))
    cands.sort(key=lambda p: -p[1])

    print("[i] 候选自相关峰:")
    for i, v in cands[:10]:
        lag = parab(ac, i)
        bpm = 60.0 * fps / lag
        print(f"    BPM {bpm:7.2f}  r={v:.3f}  lag {lag:.2f}")

    def harm_score(bpm):
        """f / 2f / f/2 的相关之和 —— 真节奏的谐波应同时较强。"""
        s = 0.0
        for mult in (0.5, 1.0, 2.0):
            lag = fps * 60.0 / (bpm * mult)
            if 1 < lag < len(ac) - 1:
                i = int(round(lag))
                s += float(ac[i]) * (1.0 if mult == 1.0 else 0.5)
        return s

    best = None
    for i, v in cands[:6]:
        lag = parab(ac, i)
        bpm = 60.0 * fps / lag
        # 折叠到 60~200 区间
        while bpm < 60:
            bpm *= 2
        while bpm > 200:
            bpm /= 2
        sc = harm_score(bpm)
        if best is None or sc > best[1]:
            best = (bpm, sc)
        print(f"    → 折叠 BPM {bpm:7.2f}  谐波得分 {sc:.3f}")

    if not best:
        print("[!] 未找到可靠节奏")
        return 1
    bpm = best[0]
    beat = 60.0 / bpm
    print(f"\n[i] 判定 BPM = {bpm:.2f}   单拍 {beat:.4f}s   小节(4拍) {beat * 4:.3f}s")

    # 相位：对节拍网格扫描
    period = fps * beat
    bp, bs = 0.0, -1.0
    for p in np.linspace(0, period, 400, endpoint=False):
        idx = np.arange(p, len(f), period)
        idx = idx[idx < len(f)].astype(int)
        s = float(f[idx].mean())
        if s > bs:
            bs, bp = s, p
    print(f"[i] 首拍相位 {bp:.2f} 帧 = {bp * HOP / sr * 1000:.0f}ms")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
