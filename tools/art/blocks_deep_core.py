"""Общая механика блоков глубин — та же, что у блоков v2 (tools/art/blocks_terrain.py):
бесшовное поле 128×128 (8×8 блоков) с дробным тоном на пиксель, автотайл 47-blob,
грани и фаска только со стороны воздуха.

Допущение: блоки v2 ещё не слиты в main, поэтому нужные функции повторены здесь
(тот же порядок масок 47-blob и та же раскладка атласа: столбец = (x%8)+8*(y%8),
строка = lookup[маска]). Когда v2 окажется в main, раскладки совпадают побайтно по смыслу.
"""
import math

import numpy as np
from PIL import Image

from blocks_deep_palette import RAMPS, rgba

T = 16
P = 8
F = P * T
N, NE, E, SE, S, SW, W, NW = 1, 2, 4, 8, 16, 32, 64, 128
DIRS = ((N, 0, -1), (NE, 1, -1), (E, 1, 0), (SE, 1, 1), (S, 0, 1), (SW, -1, 1), (W, -1, 0), (NW, -1, -1))


def reduce_mask(m):
    if not (m & N and m & E):
        m &= ~NE
    if not (m & S and m & E):
        m &= ~SE
    if not (m & S and m & W):
        m &= ~SW
    if not (m & N and m & W):
        m &= ~NW
    return m


BLOB47 = sorted({reduce_mask(m) for m in range(256)})
assert len(BLOB47) == 47
LOOKUP = [BLOB47.index(reduce_mask(m)) for m in range(256)]

RAMP_NAMES = list(RAMPS.keys())
RID = {n: i for i, n in enumerate(RAMP_NAMES)}


def inb(x, y):
    return 0 <= x < T and 0 <= y < T


class Field:
    def __init__(self, ramp, t0=3.0):
        self.ramp = np.full((F, F), RID[ramp], dtype=np.int16)
        self.t = np.full((F, F), float(t0))
        self.lo = {RID[ramp]: 1}
        self.hi = {}
        self.main = ramp


def periodic_noise(r, terms=6, amp=1.0, fmax=4):
    yy, xx = np.mgrid[0:F, 0:F] / F * 2 * math.pi
    out = np.zeros((F, F))
    for _ in range(terms):
        fx, fy = r.randint(-fmax, fmax), r.randint(1, fmax)
        out += np.sin(fx * xx + fy * yy + r.random() * 6.28) / terms
    return out / (np.abs(out).max() + 1e-9) * amp


def voronoi(pts, scale=None, cheb=0.0):
    """Периодическая диаграмма. cheb>0 подмешивает чебышёвскую метрику — грани острее."""
    pts = np.array(pts, dtype=float)
    k = len(pts)
    yy, xx = np.mgrid[0:F, 0:F] + 0.5
    dx = xx[None] - pts[:, 0, None, None]
    dy = yy[None] - pts[:, 1, None, None]
    dx = (dx + F / 2) % F - F / 2
    dy = (dy + F / 2) % F - F / 2
    sx, sy = dx, dy
    if scale is not None:
        sc = np.array(scale, dtype=float)
        sx = dx * sc[:, 0, None, None]
        sy = dy * sc[:, 1, None, None]
    d = np.sqrt(sx ** 2 + sy ** 2)
    if cheb:
        d = d * (1 - cheb) + np.maximum(np.abs(sx), np.abs(sy)) * cheb * 1.2
    order = np.argpartition(d, 1, axis=0)
    i1 = order[0]
    d1 = np.take_along_axis(d, order[0:1], 0)[0]
    d2 = np.take_along_axis(d, order[1:2], 0)[0]
    ox = np.take_along_axis(dx, i1[None], 0)[0]
    oy = np.take_along_axis(dy, i1[None], 0)[0]
    return i1, d2 - d1, ox, oy, k


def jitter_grid(r, g):
    step = F / g
    return [((i + r.uniform(0.1, 0.9)) * step, (j + r.uniform(0.1, 0.9)) * step)
            for j in range(g) for i in range(g)]


def darts(r, rmin, rmax, tries=6000):
    pts = []
    for _ in range(tries):
        x, y, rad = r.uniform(0, F), r.uniform(0, F), r.uniform(rmin, rmax)
        ok = True
        for (px, py, pr) in pts:
            ddx = abs(x - px)
            ddy = abs(y - py)
            ddx = min(ddx, F - ddx)
            ddy = min(ddy, F - ddy)
            if ddx * ddx + ddy * ddy < ((rad + pr) * 0.5) ** 2:
                ok = False
                break
        if ok:
            pts.append((x, y, rad))
    return pts


def quant(f, rid, t):
    n = len(RAMPS[RAMP_NAMES[rid]])
    return max(f.lo.get(rid, 0), min(f.hi.get(rid, n - 1), int(round(t))))


CUTS = {
    (N, W): [(0, 0), (1, 0), (0, 1)],
    (N, E): [(15, 0), (14, 0), (15, 1)],
    (S, W): [(0, 15), (1, 15), (0, 14)],
    (S, E): [(15, 15), (14, 15), (15, 14)],
}


def tile_from_field(f, col, mask, bevel=(1.7, 0.7, 0.9, -1.2, -0.5, -0.9)):
    """Клетка из поля; грани, фаска и контур только со стороны воздуха (как v2)."""
    px, py = col % P, col // P
    ramp = f.ramp[py * T:(py + 1) * T, px * T:(px + 1) * T].copy()
    t = f.t[py * T:(py + 1) * T, px * T:(px + 1) * T].copy()
    m = reduce_mask(mask)
    alpha = np.ones((T, T), bool)
    outline = np.zeros((T, T), bool)
    top1, top2, left1, bot1, bot2, right1 = bevel
    if not m & N:
        t[1] += top1
        t[2] += top2
    if not m & W:
        t[1:, 1] += left1
    if not m & S:
        t[14] += bot1
        t[13] += bot2
    if not m & E:
        t[:, 14] += right1
        t[:, 13] += right1 * 0.4
    for (a, b), pts in CUTS.items():
        if not (m & a) and not (m & b):
            for x, y in pts:
                alpha[y, x] = False
    for y in range(T):
        for x in range(T):
            if not alpha[y, x]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                qx, qy = x + dx, y + dy
                if inb(qx, qy):
                    if not alpha[qy, qx]:
                        outline[y, x] = True
                else:
                    bit = N if qy < 0 else S if qy >= T else W if qx < 0 else E
                    if not m & bit:
                        outline[y, x] = True
    for (bx, by, cx, cy, d) in ((N, W, 0, 0, NW), (N, E, 15, 0, NE), (S, W, 0, 15, SW), (S, E, 15, 15, SE)):
        if (m & bx) and (m & by) and not (m & d):
            outline[cy, cx] = True
    img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    pxl = img.load()
    for y in range(T):
        for x in range(T):
            if not alpha[y, x]:
                continue
            if outline[y, x]:
                pxl[x, y] = rgba(RAMPS[f.main][0])
                continue
            rid = int(ramp[y, x])
            pxl[x, y] = rgba(RAMPS[RAMP_NAMES[rid]][quant(f, rid, t[y, x])])
    return img


def wall_tile(f, col, mask, hi=4):
    """Стена: мягкая тень от твёрдых соседей спереди (маска = где сосед твёрдый)."""
    px, py = col % P, col // P
    t = f.t[py * T:(py + 1) * T, px * T:(px + 1) * T].copy()
    m = reduce_mask(mask)
    yy, xx = np.mgrid[0:T, 0:T]
    sh = np.zeros((T, T))
    if m & N:
        sh = np.maximum(sh, 1.9 * np.clip(1 - yy / 7.0, 0, 1))
    if m & W:
        sh = np.maximum(sh, 1.3 * np.clip(1 - xx / 5.0, 0, 1))
    if m & E:
        sh = np.maximum(sh, 1.3 * np.clip(1 - (T - 1 - xx) / 5.0, 0, 1))
    if m & S:
        sh = np.maximum(sh, 0.7 * np.clip(1 - (T - 1 - yy) / 3.0, 0, 1))
    for bit, cx, cy in ((NW, 0, 0), (NE, T - 1, 0)):
        if mask & bit and not (m & N):
            d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
            sh = np.maximum(sh, 1.4 * np.clip(1 - d / 6.0, 0, 1))
    t = t - sh
    ramp = f.ramp[py * T:(py + 1) * T, px * T:(px + 1) * T]
    img = Image.new("RGBA", (T, T))
    pxl = img.load()
    for y in range(T):
        for x in range(T):
            rid = int(ramp[y, x])
            name = RAMP_NAMES[rid]
            top = hi if name == f.main else len(RAMPS[name]) - 1
            pxl[x, y] = rgba(RAMPS[name][max(0, min(top, int(round(t[y, x]))))])
    return img


def big_atlas(f, fn):
    a = Image.new("RGBA", (P * P * T, len(BLOB47) * T), (0, 0, 0, 0))
    for row, m in enumerate(BLOB47):
        for col in range(P * P):
            a.alpha_composite(fn(f, col, m), (col * T, row * T))
    return a


def _qfield(f):
    q = np.zeros((F, F), dtype=np.int32)
    for y in range(F):
        for x in range(F):
            rid = int(f.ramp[y, x])
            q[y, x] = rid * 16 + quant(f, rid, f.t[y, x])
    return q


def orphans(q):
    same = np.zeros(q.shape, bool)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dx or dy:
                same |= np.roll(np.roll(q, dy, 0), dx, 1) == q
    return ~same


def clean_field(f):
    """Пиксель без единого из 8 соседей того же цвета → цвет большинства 4 соседей."""
    q = _qfield(f)
    bad = orphans(q)
    for y, x in zip(*np.where(bad)):
        nb = [(int(f.ramp[(y + dy) % F, (x + dx) % F]), float(f.t[(y + dy) % F, (x + dx) % F]),
               int(q[(y + dy) % F, (x + dx) % F]))
              for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
        best = max(sorted(set(z[2] for z in nb)), key=lambda k: sum(1 for z in nb if z[2] == k))
        rid, tt, _ = next(z for z in nb if z[2] == best)
        f.ramp[y, x], f.t[y, x] = rid, tt
    return int(bad.sum())


def count_orphans(f):
    return int(orphans(_qfield(f)).sum())
