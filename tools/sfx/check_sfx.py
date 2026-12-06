#!/usr/bin/env python3
"""Проверка звуков: пик, длина, DC, шов петли, громкость, различимость вариаций.

    python3 tools/sfx/check_sfx.py [--csv out.csv]
Код выхода 1, если что-то нарушено.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import wave

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from sfxgen import ROOT, SR, loudness  # noqa: E402

SFX = os.path.join(ROOT, "assets", "sfx")


def read(path):
    with wave.open(path) as w:
        assert w.getframerate() == SR and w.getnchannels() == 1 and w.getsampwidth() == 2, path
        return np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float64) / 32768


def centroid(x):
    s = np.abs(np.fft.rfft(x * np.hanning(len(x))))
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return float((s * f).sum() / (s.sum() + 1e-12))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--csv")
    a = ap.parse_args()
    man = json.load(open(os.path.join(SFX, "sfx.json"), encoding="utf-8"))["sounds"]
    rows, bad = [], []
    for name, e in sorted(man.items()):
        for fn in e["files"]:
            x = read(os.path.join(SFX, fn))
            dur = len(x) / SR
            peak = 20 * np.log10(np.max(np.abs(x)) + 1e-12)
            dc = float(np.mean(x))
            seam = abs(x[0] - x[-1])
            lufs = loudness(x)
            cen = centroid(x)
            rows.append((fn, dur, peak, dc, seam, lufs, cen, e["loop"], e["bus"], e["volume_db"]))
            if peak > -1.0:
                bad.append(f"{fn}: пик {peak:.2f} dBFS > -1")
            if not e["loop"] and dur >= 3.0:
                bad.append(f"{fn}: длина {dur:.2f} с")
            if abs(dc) > 0.005:
                bad.append(f"{fn}: DC {dc:.4f}")
            if e["loop"] and seam > 0.1:
                bad.append(f"{fn}: шов петли {seam:.3f}")
            if not e["loop"] and (abs(x[0]) > 0.02 or abs(x[-1]) > 0.02):
                bad.append(f"{fn}: щелчок на краю {x[0]:.3f}/{x[-1]:.3f}")
        # вариации не совпадают
        xs = [read(os.path.join(SFX, f)) for f in e["files"]]
        for i in range(1, len(xs)):
            m = min(len(xs[0]), len(xs[i]))
            if np.allclose(xs[0][:m], xs[i][:m], atol=1e-3):
                bad.append(f"{name}: вариации {1} и {i + 1} одинаковы")
    print(f"{'файл':28} {'длина':>6} {'пик':>6} {'DC':>8} {'шов':>6} {'LUFS':>6} {'центр,Гц':>8}")
    for r in rows:
        print(f"{r[0]:28} {r[1]:6.3f} {r[2]:6.2f} {r[3]:8.5f} {r[4]:6.3f} {r[5]:6.1f} {r[6]:8.0f}")
    if a.csv:
        with open(a.csv, "w", encoding="utf-8") as fh:
            fh.write("file,dur_s,peak_dbfs,dc,seam,lufs_approx,centroid_hz,loop,bus,volume_db\n")
            for r in rows:
                fh.write(",".join(str(round(v, 5)) if isinstance(v, float) else str(v) for v in r) + "\n")
    print(f"\n{len(rows)} файлов, нарушений: {len(bad)}")
    for b in bad:
        print("  !", b)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
