#!/usr/bin/env python3
"""Генератор звуковых эффектов Worldbound (в духе sfxr/Bfxr, без чужих сэмплов).

Одна команда пересобирает всё:
    python3 tools/sfx/sfxgen.py            -> assets/sfx/*.wav + assets/sfx/sfx.json
    python3 tools/sfx/sfxgen.py --out DIR  -> в другую папку

Формат: WAV 22 050 Гц, 16 бит, моно. Каждый звук — пресет с фиксированным seed,
у каждого 2–4 вариации (свой seed и небольшой сдвиг высоты).
Громкость: приведение к ~-16 LUFS (упрощённо: RMS с K-подобным фильтром),
пик не выше -1 dBFS. Тихие звуки (шаги) получают меньшую громкость в sfx.json.
"""
from __future__ import annotations

import argparse
import json
import os
import wave

import numpy as np

SR = 22050
PEAK_DB = -1.0
TARGET_LUFS = -16.0
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


# ---------------------------------------------------------------- основа
def t_axis(dur: float) -> np.ndarray:
    return np.arange(int(dur * SR)) / SR


def osc(wave_kind: str, freq, dur: float, rng: np.random.Generator, duty: float = 0.5) -> np.ndarray:
    """Осциллятор. freq — число или массив (мгновенная частота)."""
    n = int(dur * SR)
    f = np.broadcast_to(np.asarray(freq, dtype=np.float64), (n,))
    phase = np.cumsum(f) / SR
    ph = phase % 1.0
    if wave_kind == "sine":
        return np.sin(2 * np.pi * phase)
    if wave_kind == "square":
        return np.where(ph < duty, 1.0, -1.0)
    if wave_kind == "saw":
        return 2.0 * ph - 1.0
    if wave_kind == "tri":
        return 4.0 * np.abs(ph - 0.5) - 1.0
    if wave_kind == "noise":
        # шум sfxr: новое случайное значение каждые полпериода частоты
        idx = np.floor(phase * 2).astype(np.int64)
        vals = rng.uniform(-1, 1, idx[-1] + 2 if n else 1)
        return vals[idx]
    raise ValueError(wave_kind)


def white(dur: float, rng) -> np.ndarray:
    return rng.uniform(-1, 1, int(dur * SR))


def adsr(n: int, a: float, d: float, s_level: float, r: float, punch: float = 0.0) -> np.ndarray:
    """Огибающая: атака a, спад d до s_level, удержание, затухание r (секунды)."""
    env = np.full(n, s_level, dtype=np.float64)
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    na = min(na, n)
    if na:
        env[:na] = np.linspace(0, 1, na, endpoint=False)
    nd = min(nd, n - na)
    if nd:
        env[na:na + nd] = np.linspace(1 + punch, s_level, nd)
    nr = min(nr, n)
    if nr:
        env[n - nr:] *= np.linspace(1, 0, nr) ** 1.5
    return env


def exp_env(n: int, tau: float, attack: float = 0.002) -> np.ndarray:
    t = np.arange(n) / SR
    env = np.exp(-t / tau)
    na = max(1, int(attack * SR))
    env[:na] *= np.linspace(0, 1, na)
    # хвост в ноль, чтобы не было щелчка
    nf = min(n, int(0.01 * SR))
    env[n - nf:] *= np.linspace(1, 0, nf)
    return env


def lowpass(x: np.ndarray, cutoff) -> np.ndarray:
    """Однополюсный ФНЧ, cutoff — число или массив Гц."""
    c = np.broadcast_to(np.asarray(cutoff, dtype=np.float64), x.shape)
    a = 1.0 - np.exp(-2 * np.pi * np.clip(c, 10, SR / 2.2) / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def lowpass2(x, cutoff):
    return lowpass(lowpass(x, cutoff), cutoff)


def highpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    return x - lowpass(x, cutoff)


def bandpass(x, lo, hi):
    return highpass(lowpass2(x, hi), lo)


def slide(f0: float, f1: float, n: int, curve: float = 1.0) -> np.ndarray:
    k = np.linspace(0, 1, n) ** curve
    return f0 * (f1 / f0) ** k


def vibrato(n: int, depth: float, rate: float) -> np.ndarray:
    return 1.0 + depth * np.sin(2 * np.pi * rate * np.arange(n) / SR)


def silence(dur):
    return np.zeros(int(dur * SR))


def place(base: np.ndarray, x: np.ndarray, at: float, gain: float = 1.0) -> np.ndarray:
    i = int(at * SR)
    end = i + len(x)
    if end > len(base):
        base = np.concatenate([base, np.zeros(end - len(base))])
    base[i:end] += gain * x
    return base


def fade_edges(x: np.ndarray, fin: float = 0.002, fout: float = 0.01) -> np.ndarray:
    x = x.copy()
    a, b = int(fin * SR), int(fout * SR)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def make_loop(x: np.ndarray, xfade: float) -> np.ndarray:
    """Бесшовная петля: хвост перекрёстно вмешивается в начало."""
    f = int(xfade * SR)
    body, tail = x[:-f].copy(), x[-f:]
    w = np.linspace(0, 1, f)
    body[:f] = body[:f] * np.sqrt(w) + tail * np.sqrt(1 - w)
    return body


def bell(freq: float, dur: float, tau: float, partials=((1, 1), (2.0, .5), (2.76, .35), (5.4, .2), (8.9, .08))):
    n = int(dur * SR)
    out = np.zeros(n)
    for ratio, amp in partials:
        out += amp * np.sin(2 * np.pi * freq * ratio * np.arange(n) / SR) * exp_env(n, tau / (0.6 + ratio * 0.4))
    return out


# --------------------------------------------------------------- громкость
def k_weight(x: np.ndarray) -> np.ndarray:
    # упрощённый K-фильтр: убрать низ (<100 Гц), чуть поднять верх
    hp = highpass(x, 100.0)
    return hp + 0.4 * highpass(hp, 1500.0)


def loudness(x: np.ndarray) -> float:
    """Упрощённая громкость (LUFS-подобная): RMS K-взвешенного сигнала по громким 400-мс окнам."""
    y = k_weight(x)
    win = int(0.4 * SR)
    if len(y) <= win:
        ms = np.mean(y ** 2)
    else:
        hop = win // 4
        blocks = [np.mean(y[i:i + win] ** 2) for i in range(0, len(y) - win + 1, hop)]
        blocks = np.array(blocks)
        gate = blocks > blocks.max() * 0.1  # относительный порог как в BS.1770
        ms = blocks[gate].mean()
    return -0.691 + 10 * np.log10(ms + 1e-12)


def normalize(x: np.ndarray, target: float = TARGET_LUFS, loop: bool = False) -> np.ndarray:
    x = x - np.mean(x)  # без DC
    if not loop:
        x = fade_edges(x, 0.002, 0.008)  # после снятия DC края снова в ноль
    g = 10 ** ((target - loudness(x)) / 20)
    x = x * g
    limit = 10 ** (PEAK_DB / 20) * 0.97
    peak = np.max(np.abs(x)) + 1e-12
    if peak > limit:
        # мягкий лимитер: до 6 дБ сжатия пиков через tanh, остальное — простым уменьшением
        d = min(peak / limit, 2.0)
        x = x * (limit * d / peak)
        x = limit * np.tanh(x / limit)
        x = x * (limit / (np.max(np.abs(x)) + 1e-12))
    return x


def write_wav(path: str, x: np.ndarray) -> None:
    data = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


# ---------------------------------------------------------------- пресеты
# Каждая функция: (rng, p) -> сигнал. p — множитель высоты вариации (≈1 ± 0.05).

def thud(rng, f0, f1, dur, noise_lp, noise_amt, tau):
    n = int(dur * SR)
    body = osc("sine", slide(f0, f1, n, 0.6), dur, rng) * exp_env(n, tau)
    nz = lowpass2(white(dur, rng), noise_lp) * exp_env(n, tau * 0.6) * noise_amt
    return body + nz


def dig_dirt(rng, p):
    x = thud(rng, 140 * p, 70 * p, 0.16, 1400 * p, 2.2, 0.045)
    return fade_edges(x)


def dig_stone(rng, p):
    dur = 0.18
    n = int(dur * SR)
    click = highpass(white(dur, rng), 2500) * exp_env(n, 0.012)
    ring = sum(a * np.sin(2 * np.pi * f * p * np.arange(n) / SR) for f, a in ((1650, .5), (2390, .35), (3720, .2))) * exp_env(n, 0.035)
    body = thud(rng, 220 * p, 120 * p, dur, 900, 0.8, 0.03)
    return fade_edges(click * 0.9 + ring * 0.6 + body * 0.6)


def dig_wood(rng, p):
    dur = 0.17
    n = int(dur * SR)
    knock = sum(a * np.sin(2 * np.pi * f * p * np.arange(n) / SR) for f, a in ((380, 1), (760, .4), (1150, .25))) * exp_env(n, 0.03)
    nz = bandpass(white(dur, rng), 600, 3000) * exp_env(n, 0.015)
    return fade_edges(knock + nz * 0.8)


def dig_leaves(rng, p):
    dur = 0.22
    n = int(dur * SR)
    env = adsr(n, 0.02, 0.05, 0.5, 0.12)
    rustle = bandpass(white(dur, rng), 1800 * p, 7000) * env
    # шорох из мелких всплесков
    grains = (rng.random(n) < 0.004).astype(float)
    grains = lowpass(grains, 3000) * 6
    return fade_edges(rustle + grains * env)


def block_break(material):
    def f(rng, p):
        dur = 0.38
        x = silence(dur)
        base = {"dirt": dig_dirt, "stone": dig_stone, "wood": dig_wood}[material]
        x = place(x, base(rng, p * 0.85), 0.0, 1.0)
        # осыпание кусочков
        for i in range(6):
            at = 0.04 + i * 0.045 + rng.uniform(0, 0.02)
            piece = base(rng, p * rng.uniform(1.05, 1.4))[: int(0.07 * SR)]
            x = place(x, fade_edges(piece), at, 0.45 * (1 - i / 7))
        return fade_edges(x[: int(dur * SR)])
    return f


def place_block(rng, p):
    x = thud(rng, 180 * p, 95 * p, 0.12, 2200, 0.9, 0.03)
    tick = highpass(white(0.12, rng), 3000) * exp_env(int(0.12 * SR), 0.006)
    return fade_edges(x + tick * 0.5)


def step(kind):
    def f(rng, p):
        if kind == "grass":
            dur = 0.09
            n = int(dur * SR)
            return fade_edges(bandpass(white(dur, rng), 900 * p, 5000) * adsr(n, 0.006, 0.02, 0.4, 0.05) + thud(rng, 110 * p, 70, dur, 600, 0.3, 0.02) * 0.5)
        if kind == "stone":
            dur = 0.08
            n = int(dur * SR)
            return fade_edges(highpass(white(dur, rng), 1800 * p) * exp_env(n, 0.01) + thud(rng, 160 * p, 110, dur, 700, 0.2, 0.015) * 0.6)
        dur = 0.1
        n = int(dur * SR)
        return fade_edges(sum(a * np.sin(2 * np.pi * fr * p * np.arange(n) / SR) for fr, a in ((240, 1), (520, .35))) * exp_env(n, 0.022) + bandpass(white(dur, rng), 500, 2500) * exp_env(n, 0.008) * 0.6)
    return f


def jump(rng, p):
    dur = 0.2
    n = int(dur * SR)
    x = osc("square", slide(260 * p, 620 * p, n, 0.7), dur, rng, duty=0.3) * adsr(n, 0.004, 0.05, 0.5, 0.1)
    return fade_edges(lowpass(x, 3500))


def land(rng, p):
    return fade_edges(thud(rng, 120 * p, 55 * p, 0.14, 900 * p, 1.6, 0.035))


def whoosh(rng, p, dur, f0, f1, q=0.5):
    n = int(dur * SR)
    cut = slide(f0 * p, f1 * p, n, 1.0)
    nz = white(dur, rng)
    x = lowpass2(nz, cut) - lowpass2(nz, cut * q)
    env = np.sin(np.pi * np.linspace(0, 1, n)) ** 1.5
    return fade_edges(x * env)


def swing(rng, p):
    return whoosh(rng, p, 0.18, 700, 3200, 0.45)


def dodge_whoosh(rng, p):
    return whoosh(rng, p, 0.3, 2400, 500, 0.4)


def hit_enemy(rng, p):
    dur = 0.16
    n = int(dur * SR)
    body = thud(rng, 200 * p, 80 * p, dur, 2500, 1.2, 0.03)
    crunch = osc("noise", 3000 * p, dur, rng) * exp_env(n, 0.02)
    return fade_edges(body + crunch * 0.5)


def hit_player(rng, p):
    dur = 0.24
    n = int(dur * SR)
    tone = osc("square", slide(520 * p, 180 * p, n, 0.5), dur, rng, 0.5) * exp_env(n, 0.06)
    body = thud(rng, 150 * p, 70, dur, 1200, 0.8, 0.04)
    return fade_edges(lowpass(tone, 2400) * 0.7 + body)


def sword_clang(rng, p):
    dur = 0.5
    n = int(dur * SR)
    t = np.arange(n) / SR
    ring = sum(a * np.sin(2 * np.pi * f * p * t) * exp_env(n, tau) for f, a, tau in ((1180, 1, .16), (1873, .7, .11), (2770, .5, .08), (4230, .3, .05)))
    hit = highpass(white(dur, rng), 2000) * exp_env(n, 0.008)
    return fade_edges(ring * 0.6 + hit * 0.8)


def bow_shoot(rng, p):
    dur = 0.22
    n = int(dur * SR)
    twang = osc("tri", slide(330 * p, 300 * p, n) * vibrato(n, 0.02, 30), dur, rng) * exp_env(n, 0.05)
    return fade_edges(twang + whoosh(rng, p, dur, 2000, 900, 0.5) * 0.6)


def arrow_hit(rng, p):
    dur = 0.15
    n = int(dur * SR)
    thunk = thud(rng, 260 * p, 150 * p, dur, 1800, 0.8, 0.025)
    quiver = np.sin(2 * np.pi * 95 * p * np.arange(n) / SR) * np.sin(2 * np.pi * 420 * p * np.arange(n) / SR) * exp_env(n, 0.05)
    return fade_edges(thunk + quiver * 0.4)


def arp(rng, p, notes, step_s, wave_kind="square", tau=0.08, duty=0.25, tail=0.15, lp=4000):
    dur = step_s * len(notes) + tail
    x = silence(dur)
    for i, f in enumerate(notes):
        nd = step_s + tail
        n = int(nd * SR)
        tone = osc(wave_kind, f * p, nd, rng, duty) * exp_env(n, tau)
        x = place(x, tone, i * step_s)
    return fade_edges(lowpass(x[: int(dur * SR)], lp))


def note(name: str) -> float:
    names = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
    base = names[name[0]]
    rest = name[1:]
    if rest.startswith("#"):
        base += 1
        rest = rest[1:]
    elif rest.startswith("b"):
        base -= 1
        rest = rest[1:]
    octave = int(rest)
    return 440.0 * 2 ** ((base + (octave - 4) * 12) / 12)


def pickup(rng, p):
    return arp(rng, p, [note("E6"), note("B6")], 0.05, "square", 0.05, 0.5, 0.08)


def craft_done(rng, p):
    x = arp(rng, p, [note("C5"), note("E5"), note("G5")], 0.07, "tri", 0.12, 0.5, 0.25, 6000)
    return x + place(silence(len(x) / SR), sword_clang(rng, p * 1.4)[: int(0.15 * SR)], 0.0, 0.25)[: len(x)]


def station_upgrade(rng, p):
    return arp(rng, p, [note(n) for n in ("C4", "G4", "C5", "E5", "G5")], 0.08, "square", 0.12, 0.4, 0.35, 3500)


def repair(rng, p):
    x = silence(0.55)
    for i in range(3):
        x = place(x, dig_stone(rng, p * (1 + 0.06 * i)), i * 0.14, 0.8)
    x = place(x, arp(rng, p, [note("G5")], 0.05, "tri", 0.1, 0.5, 0.12), 0.42, 0.6)
    return fade_edges(x[: int(0.7 * SR)])


def eat(rng, p):
    x = silence(0.45)
    for i in range(3):
        dur = 0.08
        n = int(dur * SR)
        chomp = bandpass(osc("noise", 2200 * p, dur, rng), 500, 3500) * adsr(n, 0.005, 0.02, 0.6, 0.04)
        x = place(x, chomp, i * 0.13 + rng.uniform(0, 0.02), 1.0)
    return fade_edges(x)


def drink(rng, p):
    x = silence(0.5)
    for i in range(3):
        dur = 0.1
        n = int(dur * SR)
        gulp = osc("sine", slide(300 * p, 650 * p, n, 0.6), dur, rng) * np.sin(np.pi * np.linspace(0, 1, n))
        x = place(x, gulp, i * 0.15, 1.0)
    return fade_edges(x)


def level_up(rng, p):
    return arp(rng, p, [note(n) for n in ("C5", "E5", "G5", "C6", "E6")], 0.07, "square", 0.15, 0.5, 0.4, 5000)


def perk_choose(rng, p):
    return arp(rng, p, [note("G5"), note("D6")], 0.06, "tri", 0.15, 0.5, 0.3, 7000)


def ui_click(rng, p):
    dur = 0.04
    n = int(dur * SR)
    return fade_edges(osc("square", 1400 * p, dur, rng, 0.5) * exp_env(n, 0.008), 0.0005, 0.005)


def ui_open(rng, p):
    dur = 0.12
    n = int(dur * SR)
    return fade_edges(lowpass(osc("tri", slide(500 * p, 1000 * p, n), dur, rng) * adsr(n, 0.003, 0.03, 0.6, 0.05), 5000))


def ui_close(rng, p):
    dur = 0.12
    n = int(dur * SR)
    return fade_edges(lowpass(osc("tri", slide(900 * p, 450 * p, n), dur, rng) * adsr(n, 0.003, 0.03, 0.6, 0.05), 5000))


def ui_error(rng, p):
    x = silence(0.26)
    for i in range(2):
        dur = 0.09
        n = int(dur * SR)
        x = place(x, osc("square", 180 * p, dur, rng, 0.5) * adsr(n, 0.002, 0.02, 0.8, 0.03), i * 0.12)
    return fade_edges(lowpass(x, 2500))


def zombie_groan(rng, p):
    # низкий «ммммх», без жути: мягкая пила, плавное падение высоты, гласная-форманта
    dur = 0.9
    n = int(dur * SR)
    f = slide(105 * p, 82 * p, n, 0.8) * vibrato(n, 0.03, 5.5)
    src = osc("saw", f, dur, rng) + osc("saw", f * 1.007, dur, rng) * 0.6
    voice = bandpass(src, 200, 900) * 1.5 + lowpass(src, 400) * 0.6
    env = adsr(n, 0.12, 0.2, 0.8, 0.35)
    breath = bandpass(white(dur, rng), 300, 1500) * 0.08
    return fade_edges((voice + breath) * env, 0.01, 0.05)


def zombie_hit_wall(rng, p):
    x = thud(rng, 110 * p, 60 * p, 0.3, 1100, 1.8, 0.06)
    wood = dig_wood(rng, p * 0.7)
    return fade_edges(place(x, wood, 0.0, 0.7))


def zombie_crumble(rng, p):
    dur = 0.6
    n = int(dur * SR)
    x = lowpass2(white(dur, rng), slide(2500 * p, 500 * p, n)) * adsr(n, 0.01, 0.1, 0.7, 0.35)
    for _ in range(8):
        x = place(x, dig_dirt(rng, p * rng.uniform(1.2, 1.8))[: int(0.06 * SR)], rng.uniform(0, 0.45), 0.35)
    return fade_edges(x[:n])


def spider_hiss(rng, p):
    dur = 0.45
    n = int(dur * SR)
    hiss = highpass(white(dur, rng), 3500 * p) * adsr(n, 0.05, 0.1, 0.7, 0.2)
    trem = 1 + 0.35 * np.sin(2 * np.pi * 28 * np.arange(n) / SR)
    return fade_edges(hiss * trem)


def spider_attack(rng, p):
    dur = 0.25
    n = int(dur * SR)
    clicks = silence(dur)
    for i in range(4):
        c = highpass(white(0.02, rng), 2500) * exp_env(int(0.02 * SR), 0.003)
        clicks = place(clicks, c, i * 0.025)
    hiss = highpass(white(dur, rng), 3000 * p) * exp_env(n, 0.08)
    return fade_edges(clicks[:n] + hiss * 0.6)


def rabbit_squeak(rng, p):
    dur = 0.14
    n = int(dur * SR)
    f = slide(1500 * p, 2300 * p, n, 0.5) * vibrato(n, 0.04, 40)
    return fade_edges(osc("sine", f, dur, rng) * adsr(n, 0.01, 0.03, 0.7, 0.06) + osc("sine", f * 2, dur, rng) * 0.15)


def deer_call(rng, p):
    dur = 0.7
    n = int(dur * SR)
    f = slide(420 * p, 280 * p, n, 1.2) * vibrato(n, 0.02, 6)
    src = osc("saw", f, dur, rng)
    voice = bandpass(src, 300, 1600)
    return fade_edges(voice * adsr(n, 0.06, 0.15, 0.7, 0.3), 0.01, 0.05)


def boar_grunt(rng, p):
    x = silence(0.4)
    for i in range(2):
        dur = 0.14
        n = int(dur * SR)
        f = slide(95 * p, 70 * p, n) * (1 + 0.3 * (rng.random(n) - 0.5))
        g = lowpass(osc("saw", f, dur, rng), 700) * adsr(n, 0.01, 0.03, 0.8, 0.06)
        x = place(x, g, i * 0.18)
    return fade_edges(x)


def bird_chirp(rng, p):
    x = silence(0.4)
    count = rng.integers(2, 5)
    for i in range(count):
        dur = rng.uniform(0.05, 0.08)
        n = int(dur * SR)
        f0, f1 = rng.uniform(2600, 3400) * p, rng.uniform(3600, 4800) * p
        if rng.random() < 0.5:
            f0, f1 = f1, f0
        c = osc("sine", slide(f0, f1, n), dur, rng) * np.sin(np.pi * np.linspace(0, 1, n))
        x = place(x, c, i * 0.085)
    return fade_edges(x)


def portal_hum(rng, p):
    # петля 2 с: частоты кратны 0.5 Гц — периодичны на длине петли
    dur = 2.0
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = (np.sin(2 * np.pi * 110 * t) * 0.6 + np.sin(2 * np.pi * 165 * t) * 0.3 + np.sin(2 * np.pi * 220.5 * t) * 0.25
         + np.sin(2 * np.pi * 440 * t) * 0.08 * (1 + np.sin(2 * np.pi * 1.5 * t)))
    x *= 1 + 0.2 * np.sin(2 * np.pi * 2.0 * t)
    return x


def portal_hit(rng, p):
    dur = 0.35
    n = int(dur * SR)
    body = thud(rng, 160 * p, 60 * p, dur, 1500, 0.8, 0.06)
    zap = osc("square", slide(900 * p, 200 * p, n, 0.5), dur, rng, 0.3) * exp_env(n, 0.07)
    return fade_edges(body + lowpass(zap, 3000) * 0.5)


def portal_break(rng, p):
    dur = 1.3
    n = int(dur * SR)
    glass = silence(dur)
    for _ in range(14):
        b = bell(rng.uniform(1800, 4200) * p, 0.4, 0.08)
        glass = place(glass, b, rng.uniform(0.0, 0.6), rng.uniform(0.15, 0.35))
    drop = osc("saw", slide(300 * p, 40 * p, n, 0.6), dur, rng) * exp_env(n, 0.35)
    boom = thud(rng, 90 * p, 35 * p, dur, 700, 2.0, 0.2)
    return fade_edges(glass[:n] + lowpass(drop, 1200) * 0.5 + boom)


def portal_repair(rng, p):
    x = arp(rng, p, [note(n) for n in ("A4", "C#5", "E5", "A5")], 0.1, "tri", 0.3, 0.5, 0.7, 6000)
    n = len(x)
    shimmer = bandpass(white(n / SR, rng), 4000, 9000) * adsr(n, 0.2, 0.2, 0.4, 0.5) * 0.15
    return fade_edges(x + shimmer)


def night_falls(rng, p):
    # колокол-предупреждение: два удара, низкий
    x = silence(2.6)
    x = place(x, bell(note("D4") * p, 2.0, 0.6), 0.0)
    x = place(x, bell(note("A3") * p, 2.0, 0.7), 0.55, 0.9)
    return fade_edges(x[: int(2.6 * SR)], 0.002, 0.2)


def dawn(rng, p):
    dur = 2.2
    n = int(dur * SR)
    t = np.arange(n) / SR
    chord = [note("C4"), note("E4"), note("G4"), note("C5")]
    x = np.zeros(n)
    for i, f in enumerate(chord):
        start = int(i * 0.12 * SR)
        m = n - start
        tone = np.sin(2 * np.pi * f * p * t[:m]) + 0.3 * np.sin(2 * np.pi * 2 * f * p * t[:m]) + 0.1 * np.sin(2 * np.pi * 3 * f * p * t[:m])
        x[start:] += tone * adsr(m, 0.25, 0.4, 0.7, 0.9)
    return fade_edges(x, 0.01, 0.1)


def crackle_loop(rng, dur, pops_per_s, roar_lp, roar_amt):
    n = int(dur * SR) + int(0.25 * SR)
    total = n / SR
    roar = lowpass2(white(total, rng), roar_lp) * roar_amt
    roar *= 1 + 0.3 * lowpass(rng.normal(0, 1, n), 3)
    pops = np.zeros(n)
    k = int(pops_per_s * total)
    for _ in range(k):
        i = rng.integers(0, n - 400)
        ln = rng.integers(60, 300)
        pops[i:i + ln] += highpass(rng.uniform(-1, 1, ln), 1500) * np.exp(-np.arange(ln) / (ln / 5)) * rng.uniform(0.3, 1.0)
    return make_loop(roar + pops, 0.25)


def torch_crackle(rng, p):
    return crackle_loop(rng, 2.0, 12, 600 * p, 0.5)


def fire_loop(rng, p):
    return crackle_loop(rng, 3.0, 25, 900 * p, 1.2)


def water_splash(rng, p):
    dur = 0.45
    n = int(dur * SR)
    x = lowpass2(white(dur, rng), slide(5000 * p, 900 * p, n)) * exp_env(n, 0.09)
    for _ in range(6):
        dn = 0.06
        m = int(dn * SR)
        drop = osc("sine", slide(rng.uniform(700, 1400) * p, rng.uniform(1600, 2600) * p, m), dn, rng) * exp_env(m, 0.015)
        x = place(x, drop, rng.uniform(0.05, 0.35), 0.4)
    return fade_edges(x[:n])


def sleep(rng, p):
    return arp(rng, p, [note(n) for n in ("E5", "C5", "A4", "E4")], 0.18, "sine", 0.35, 0.5, 0.8, 4000)


def death(rng, p):
    dur = 1.2
    n = int(dur * SR)
    f = slide(440 * p, 110 * p, n, 1.0) * vibrato(n, 0.03, 6)
    x = lowpass(osc("square", f, dur, rng, 0.5), 2000) * adsr(n, 0.01, 0.2, 0.6, 0.6)
    return fade_edges(x)


def game_over(rng, p):
    return arp(rng, p, [note(n) for n in ("G4", "D#4", "C4", "G3")], 0.28, "tri", 0.5, 0.5, 1.0, 3000)


def heartbeat(rng, p):
    # петля 1 с: «тук-тук» и тишина, края — нули
    dur = 1.0
    x = silence(dur)
    beat = thud(rng, 70 * p, 45 * p, 0.14, 300, 0.4, 0.04)
    beat = fade_edges(beat, 0.003, 0.03)
    x = place(x, beat, 0.05)
    x = place(x, beat * 0.7, 0.3)
    x = x[: int(dur * SR)]
    return lowpass(x, 600)


# имя -> (функция, число вариаций, громкость дБ в sfx.json, шина, петля, разброс высоты)
PRESETS: dict[str, tuple] = {
    "dig_dirt": (dig_dirt, 4, 0, "SFX", False, 0.05),
    "dig_stone": (dig_stone, 4, 0, "SFX", False, 0.05),
    "dig_wood": (dig_wood, 4, 0, "SFX", False, 0.05),
    "dig_leaves": (dig_leaves, 3, -2, "SFX", False, 0.05),
    "block_break_dirt": (block_break("dirt"), 3, 0, "SFX", False, 0.05),
    "block_break_stone": (block_break("stone"), 3, 0, "SFX", False, 0.05),
    "block_break_wood": (block_break("wood"), 3, 0, "SFX", False, 0.05),
    "place_block": (place_block, 3, -1, "SFX", False, 0.05),
    "step_grass": (step("grass"), 4, -12, "SFX", False, 0.06),
    "step_stone": (step("stone"), 4, -12, "SFX", False, 0.06),
    "step_wood": (step("wood"), 4, -12, "SFX", False, 0.06),
    "jump": (jump, 2, -4, "SFX", False, 0.04),
    "land": (land, 3, -4, "SFX", False, 0.05),
    "swing": (swing, 3, -2, "SFX", False, 0.06),
    "hit_enemy": (hit_enemy, 3, 0, "SFX", False, 0.05),
    "hit_player": (hit_player, 3, 0, "SFX", False, 0.04),
    "sword_clang": (sword_clang, 3, -2, "SFX", False, 0.04),
    "bow_shoot": (bow_shoot, 3, -1, "SFX", False, 0.05),
    "arrow_hit": (arrow_hit, 3, -1, "SFX", False, 0.05),
    "dodge_whoosh": (dodge_whoosh, 2, -2, "SFX", False, 0.05),
    "pickup": (pickup, 3, -4, "SFX", False, 0.03),
    "craft_done": (craft_done, 2, -2, "UI", False, 0.0),
    "station_upgrade": (station_upgrade, 2, -1, "UI", False, 0.0),
    "repair": (repair, 2, -2, "SFX", False, 0.03),
    "eat": (eat, 3, -2, "SFX", False, 0.05),
    "drink": (drink, 3, -2, "SFX", False, 0.05),
    "level_up": (level_up, 2, 0, "UI", False, 0.0),
    "perk_choose": (perk_choose, 2, -2, "UI", False, 0.0),
    "ui_click": (ui_click, 3, -6, "UI", False, 0.03),
    "ui_open": (ui_open, 2, -5, "UI", False, 0.02),
    "ui_close": (ui_close, 2, -5, "UI", False, 0.02),
    "ui_error": (ui_error, 2, -4, "UI", False, 0.0),
    "zombie_groan": (zombie_groan, 3, -3, "SFX", False, 0.05),
    "zombie_hit_wall": (zombie_hit_wall, 3, -1, "SFX", False, 0.05),
    "zombie_crumble": (zombie_crumble, 2, -1, "SFX", False, 0.05),
    "spider_hiss": (spider_hiss, 3, -4, "SFX", False, 0.05),
    "spider_attack": (spider_attack, 3, -2, "SFX", False, 0.05),
    "rabbit_squeak": (rabbit_squeak, 3, -6, "SFX", False, 0.05),
    "deer_call": (deer_call, 3, -5, "SFX", False, 0.05),
    "boar_grunt": (boar_grunt, 3, -4, "SFX", False, 0.05),
    "bird_chirp": (bird_chirp, 4, -9, "SFX", False, 0.05),
    "portal_hum": (portal_hum, 1, -10, "SFX", True, 0.0),
    "portal_hit": (portal_hit, 3, -1, "SFX", False, 0.04),
    "portal_break": (portal_break, 2, 0, "SFX", False, 0.0),
    "portal_repair": (portal_repair, 2, -1, "SFX", False, 0.0),
    "night_falls": (night_falls, 2, -2, "UI", False, 0.0),
    "dawn": (dawn, 2, -3, "UI", False, 0.0),
    "torch_crackle": (torch_crackle, 2, -14, "SFX", True, 0.0),
    "fire_loop": (fire_loop, 2, -8, "SFX", True, 0.0),
    "water_splash": (water_splash, 3, -2, "SFX", False, 0.05),
    "sleep": (sleep, 2, -4, "UI", False, 0.0),
    "death": (death, 2, 0, "UI", False, 0.0),
    "game_over": (game_over, 2, -1, "UI", False, 0.0),
    "low_health_heartbeat": (heartbeat, 1, -4, "UI", True, 0.0),
}


def seed_of(name: str, i: int) -> int:
    h = 2166136261
    for ch in f"{name}#{i}".encode():
        h = ((h ^ ch) * 16777619) & 0xFFFFFFFF
    return h


def build(out_dir: str) -> dict:
    os.makedirs(out_dir, exist_ok=True)
    for f in os.listdir(out_dir):
        if f.endswith(".wav"):
            os.remove(os.path.join(out_dir, f))
    manifest = {}
    for name, (fn, count, vol_db, bus, loop, pitch) in PRESETS.items():
        files = []
        for i in range(count):
            rng = np.random.default_rng(seed_of(name, i))
            # вариация: собственный seed + сдвиг высоты в пределах ±4 %
            p = 1.0 if count == 1 else 1.0 + (i - (count - 1) / 2) / max(count - 1, 1) * 0.08
            x = np.asarray(fn(rng, p), dtype=np.float64)
            x = normalize(x, loop=loop)
            fname = f"{name}_{i + 1}.wav"
            write_wav(os.path.join(out_dir, fname), x)
            files.append(fname)
        manifest[name] = {
            "files": files,
            "volume_db": vol_db,
            "pitch_random": pitch,
            "bus": bus,
            "loop": loop,
        }
    with open(os.path.join(out_dir, "sfx.json"), "w", encoding="utf-8") as fh:
        json.dump({"version": 1, "sample_rate": SR, "sounds": manifest}, fh, ensure_ascii=False, indent=1, sort_keys=True)
        fh.write("\n")
    return manifest


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "assets", "sfx"))
    args = ap.parse_args()
    m = build(args.out)
    print(f"{len(m)} звуков, {sum(len(v['files']) for v in m.values())} файлов -> {args.out}")
