"""Блоки Worldbound, версия 2: сплошные пласты без сетки 16×16 + автотайл 47-blob по краю массива.

Запуск из корня репозитория:  python3 tools/art/blocks_all.py

Как устроено
------------
Каждый материал — большая бесшовная текстура-«поле» 128×128 (8×8 блоков) с периодом по краям,
как в старом генераторе игры (PixelArt.big_dirt / big_stone), но в общей палитре palette.py.
Поле хранится как дробный тон рампы на пиксель; грани, фаска и тени у кромок добавляются
сдвигом тона, потом тон округляется до цветов рампы — так тени мягкие, а палитра чистая.

Выход: assets/sprites/blocks/
  dirt.png, grass.png, stone.png, sand.png, planks.png   1024×752
      столбец = (x mod 8) + 8·(y mod 8) — место клетки в поле 8×8 (x, y — клетка мира);
      строка  = индекс маски 47-blob (blob47.json["lookup"][маска]).
      Маска: бит = сосед твёрдый. Грань с контуром и фаской рисуется только там, где сосед — воздух.
  cave_wall.png  1024×752, та же раскладка, но маска = какие соседи — твёрдые блоки ПЕРЕД стеной:
      от них на стену падает мягкая тень (глубина). Контура у стены нет.
  ores.png       оверлей руды 64×80: столбец = вариант 0..3, строка 0 уголь, 1 железо, 2 медь,
                 3 золото, 4 самоцвет. Рисуется вторым слоем поверх тайла камня.
  ore_blocks.png та же руда на камне (для иконок) 64×80.
  cracks.png     трещины копания, стадии 1..4, 64×16.
  blob47.json    order (47 масок) и lookup (256 → строка).
Биты маски: N=1 NE=2 E=4 SE=8 S=16 SW=32 W=64 NW=128.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np
from PIL import Image

from blocks_common import BLOB47, E, N, NE, NW, S, SE, SW, T, W, inb, reduce_mask, save_blob_json
from palette import RAMPS, rgba

OUT = "assets/sprites/blocks"
P = 8          # период поля в блоках
F = P * T      # 128 px
RAMP_NAMES = list(RAMPS.keys())
RID = {n: i for i, n in enumerate(RAMP_NAMES)}


# --- поле: тон + рампа на пиксель ---------------------------------------------

class Field:
    def __init__(self, ramp, t0=3.0):
        self.ramp = np.full((F, F), RID[ramp], dtype=np.int16)
        self.t = np.full((F, F), float(t0))
        self.lo = {RID[ramp]: 1}      # нижний тон при округлении (0 — только контур)
        self.main = ramp

    def put(self, x, y, ramp, tone):
        x %= F
        y %= F
        self.ramp[y, x] = RID[ramp]
        self.t[y, x] = tone


def periodic_noise(r, terms=6, amp=1.0, fmax=4):
    """Сумма синусов с целыми частотами по периоду F — бесшовно."""
    yy, xx = np.mgrid[0:F, 0:F] / F * 2 * math.pi
    out = np.zeros((F, F))
    for _ in range(terms):
        fx, fy = r.randint(-fmax, fmax), r.randint(1, fmax)
        out += np.sin(fx * xx + fy * yy + r.random() * 6.28) / terms
    return out / (np.abs(out).max() + 1e-9) * amp


def voronoi(pts, scale=None):
    """Периодическая диаграмма: ближайший центр, зазор до второго (e) и смещение от центра."""
    pts = np.array(pts, dtype=float)
    k = len(pts)
    yy, xx = np.mgrid[0:F, 0:F] + 0.5
    dx = xx[None] - pts[:, 0, None, None]
    dy = yy[None] - pts[:, 1, None, None]
    dx = (dx + F / 2) % F - F / 2
    dy = (dy + F / 2) % F - F / 2
    if scale is not None:
        sc = np.array(scale, dtype=float)
        d = np.sqrt((dx * sc[:, 0, None, None]) ** 2 + (dy * sc[:, 1, None, None]) ** 2)
    else:
        d = np.sqrt(dx ** 2 + dy ** 2)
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
    """Точки разной «величины»: расстояние между центрами ≥ полусуммы радиусов (на торе)."""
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


def pebble(cx, cy, rx, ry, tones):
    """Эллипс-камешек: тень по нижнему краю, свет сверху слева. tones = (тень, тело, свет, блик)."""
    pix = []
    for y in range(-4, 5):
        for x in range(-4, 5):
            vx, vy = x / rx, y / ry
            ln = math.hypot(vx, vy)
            if ln > 1.0:
                continue
            if ln > 0.72 and vy > -0.2:
                t = tones[0]
            elif vx + vy < -0.5:
                t = tones[3] if ln < 0.55 else tones[2]
            else:
                t = tones[1]
            pix.append((int(cx) + x, int(cy) + y, t))
    return pix


# --- материалы ----------------------------------------------------------------

def dirt_field():
    r = random.Random(31)
    f = Field("DIRT")
    pts = jitter_grid(r, 23)
    near, e, ox, oy, k = voronoi(pts, [(r.uniform(0.7, 0.85), r.uniform(1.15, 1.35)) for _ in pts])
    tone = np.array([r.uniform(-0.4, 0.4) for _ in range(k)])
    big = periodic_noise(r, amp=0.7)
    t = 3.0 + tone[near] + big
    t = np.where(oy < -1.3, t + 0.8, t)            # светлый верх кома
    t = np.where(oy > 1.2, t - 0.6, t)             # тёмный низ кома
    # щели только под комьями и справа (свет сверху слева), не сплошной рамкой
    t = np.where((e < 0.9) & ((oy > -0.3) | (ox > 0.8)), t - 1.2, t)
    f.t = t
    # включения: светлая глина и тёмный перегной (кластеры 3–6 px)
    for i in range(12):
        cx, cy = r.randrange(F), r.randrange(F)
        light = i % 2 == 0
        for _ in range(r.randint(3, 6)):
            qx, qy = cx + r.randint(-2, 2), cy + r.randint(-1, 1)
            f.put(qx, qy, "DIRT", 5 if light else 1)
            if light:
                f.put(qx, qy + 1, "DIRT", 4)
    # корешки: тонкие извилистые линии (4-связные)
    for _ in range(5):
        x, y = r.uniform(0, F), r.uniform(0, F)
        a = r.uniform(0.6, 2.5)
        px, py = int(x), int(y)
        for kk in range(r.randint(8, 16)):
            a += r.uniform(-0.5, 0.5)
            x += math.cos(a)
            y += abs(math.sin(a))
            nx, ny = int(x), int(y)
            if nx != px and ny != py:
                f.put(nx, py, "WOOD", 1)
            f.put(nx, ny, "WOOD", 1)
            f.put(nx, ny - 1, "WOOD", 3 if kk % 3 == 0 else 2)
            px, py = nx, ny
    # камешки разной величины, редко (≈1 на 5 блоков)
    for _ in range(12):
        cx, cy = r.uniform(0, F), r.uniform(0, F)
        rx = r.uniform(1.4, 3.2)
        ry = rx * r.uniform(0.6, 0.9)
        pix = pebble(cx, cy, rx, ry, (2, 3, 4, 5))
        for (x, y, tt) in pix:
            f.put(x, y + 1, "DIRT", 1)
        for (x, y, tt) in pix:
            f.put(x, y, "STONE", tt)
    return f


def stone_field():
    r = random.Random(32)
    f = Field("STONE")
    pts = darts(r, 5.0, 11.0)
    scale = [(r.uniform(0.75, 1.3), r.uniform(0.75, 1.3)) for _ in pts]
    near, e, ox, oy, k = voronoi([(x, y) for x, y, _ in pts], scale)
    tone = np.array([r.uniform(-0.45, 0.45) for _ in range(k)])
    big = periodic_noise(r, amp=0.35)
    ln = np.sqrt(ox ** 2 + oy ** 2) + 1e-6
    lit = (-ox - oy) / ln / math.sqrt(2)
    t = 3.6 + tone[near] + big
    edge = e < 2.6
    t = np.where(edge & (lit > 0.25), t + 1.1, t)
    t = np.where(edge & (lit < -0.25), t - 0.9, t)
    t = np.where(~edge, t + lit * 0.35, t)
    t = np.where(e < 1.0, 2.0, t)                  # шов тёмный, не чёрный
    t = np.where(e < 0.45, 1.4, t)                 # стыки трёх плит глубже
    f.t = t
    for _ in range(40):  # поры: пары пикселей чуть темнее
        x, y = r.randrange(F), r.randrange(F)
        if f.t[y, x] > 3.0 and f.t[y, (x + 1) % F] > 3.0:
            f.t[y, x] = f.t[y, (x + 1) % F] = f.t[y, x] - 1.0
    return f


def wall_field():
    """Стена пещеры: мелкий щебень, низкий контраст, холоднее и темнее камня."""
    r = random.Random(33)
    f = Field("CAVE_WALL")
    near, e, ox, oy, k = voronoi(jitter_grid(r, 28))
    tone = np.array([r.uniform(-0.5, 0.5) for _ in range(k)])
    big = periodic_noise(r, amp=0.45)
    t = 3.0 + tone[near] + big
    t = np.where(oy < -1.2, t + 0.6, t)
    t = np.where(oy > 1.2, t - 0.4, t)
    t = np.where(e < 0.8, 1.6 + big * 0.3, t)
    f.t = np.clip(t, 1.0, 4.4)  # тона стены 1..4: светлые 5, 6 не нужны
    return f


def sand_field():
    r = random.Random(34)
    f = Field("SAND")
    near, e, ox, oy, k = voronoi(jitter_grid(r, 16))
    tone = np.array([r.uniform(-0.25, 0.25) for _ in range(k)])
    yy, xx = np.mgrid[0:F, 0:F] / F * 2 * math.pi
    ripple = np.sin(yy * 10 + 0.9 * np.sin(xx * 2) + 0.4 * np.sin(xx * 5 + 1.3))
    t = 3.0 + tone[near] + 0.45 * ripple
    t = np.where(ripple > 0.85, t + 0.5, t)
    f.t = t
    for _ in range(60):  # зёрна парами
        x, y = r.randrange(F), r.randrange(F)
        tt = r.choice([1.6, 4.6])
        f.put(x, y, "SAND", tt)
        f.put(x + 1, y, "SAND", tt)
    return f


def planks_field():
    """Доски по 4 px, стыки вразбежку с разным шагом, волокно штрихами, гвозди у стыков."""
    r = random.Random(35)
    f = Field("WOOD", 3.0)
    for b in range(F // 4):
        y0 = b * 4
        base = r.uniform(-0.3, 0.3)
        f.t[y0, :] = 4.1 + base
        f.t[y0 + 1, :] = 3.1 + base
        f.t[y0 + 2, :] = 2.9 + base
        f.t[y0 + 3, :] = 1.0
        for _ in range(r.randint(8, 12)):  # волокно
            yy = y0 + r.choice([1, 2])
            x0 = r.randrange(F)
            for i in range(r.randint(3, 7)):
                f.t[yy, (x0 + i) % F] = 2.0 + base
        x = r.randrange(16)
        while x < F:
            j = x % F
            for yy in range(y0, y0 + 3):
                f.t[yy, j] = 1.0
                f.t[yy, (j + 1) % F] = 4.0
                f.t[yy, (j - 1) % F] = 2.0
            if r.random() < 0.5:  # гвозди не у каждого стыка
                for nx in ((j - 3) % F, (j + 2) % F):
                    f.t[y0 + 1, nx] = f.t[y0 + 1, (nx + 1) % F] = 5.0
                    f.t[y0 + 2, nx] = f.t[y0 + 2, (nx + 1) % F] = 0.0
            x += r.randint(24, 44)
    f.lo[RID["WOOD"]] = 0
    return f


# --- дёрн: профиль шапки по периоду 128 ---------------------------------------

def grass_profile():
    r = random.Random(36)
    top = [0] * F
    bottom = [6] * F
    x = r.randint(0, 3)
    while x < F:  # впадины сверху 1–2 px
        w = r.randint(2, 4)
        dip = r.randint(1, 2)
        for k in range(w):
            if x + k < F:
                top[x + k] = dip if 0 < k < w - 1 else dip - 1
        x += w + r.randint(3, 6)
    x = 0
    while x < F:  # низ: волна и пряди на 2–4 px
        w = r.randint(1, 3)
        drip = r.randint(5, 7) if r.random() < 0.6 else r.randint(8, 10)
        for k in range(w):
            if x + k < F:
                bottom[x + k] = drip - (1 if (k == 0 or k == w - 1) and w > 1 else 0)
        x += w
    return top, bottom


GRASS_TOP, GRASS_BOTTOM = grass_profile()


# --- сборка тайла ---------------------------------------------------------------

CUTS = {  # внешний угол (оба ребра открыты) → вырезанные пиксели
    (N, W): [(0, 0), (1, 0), (0, 1)],
    (N, E): [(15, 0), (14, 0), (15, 1)],
    (S, W): [(0, 15), (1, 15), (0, 14)],
    (S, E): [(15, 15), (14, 15), (15, 14)],
}


def _quant(ramp_id, t, lo):
    n = len(RAMPS[RAMP_NAMES[ramp_id]])
    return max(lo.get(ramp_id, 0), min(n - 1, int(round(t))))


def tile_from_field(f, col, mask, bevel=(1.7, 0.7, 0.9, -1.2, -0.5, -0.9)):
    """Вырезать клетку из поля и добавить грани только со стороны воздуха."""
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
            pxl[x, y] = rgba(RAMPS[RAMP_NAMES[rid]][_quant(rid, t[y, x], f.lo)])
    return img


def grass_tile(f, col, mask):
    """Земля + шапка дёрна, если верх открыт; пряди по открытым бокам."""
    img = tile_from_field(f, col, mask)
    if mask & N:
        return img
    px = col % P
    pxl = img.load()
    G = RAMPS["GRASS"]
    w_open, e_open = not (mask & W), not (mask & E)
    for x in range(T):
        X = px * T + x
        top, bot = GRASS_TOP[X], GRASS_BOTTOM[X]
        if (x <= 1 and w_open) or (x >= 14 and e_open):
            top = max(top, 2 - min(x, 15 - x))
        for y in range(0, top):
            pxl[x, y] = (0, 0, 0, 0)
        for y in range(top, bot + 1):
            depth = y - top
            tt = 4.8 - depth * 0.5
            if (X * 5 + y * 3) % 7 == 0:
                tt -= 0.8
            if y == bot:
                tt = 1
            elif y == bot - 1:
                tt = min(tt, 2)
            if depth == 0:
                tt = 5 if (X % 4) else 4
            pxl[x, y] = rgba(G[max(0, min(5, int(round(tt))))])
        if bot + 1 < T:  # тень дёрна на земле
            if pxl[x, bot + 1][3]:
                pxl[x, bot + 1] = rgba(RAMPS["DIRT"][1])
    # пряди по открытым бокам: 2–3 столбца, свисают ниже шапки
    for side, open_ in ((0, w_open), (1, e_open)):
        if not open_:
            continue
        rr = random.Random(700 + col * 2 + side)
        for k in range(3):
            x = k if side == 0 else T - 1 - k
            ln = 10 - k * 2 + rr.randint(-1, 1)
            if k == 2 and rr.random() < 0.5:
                continue
            for y in range(2 - min(k, 2), ln):
                tt = 3.6 - y * 0.25 - (0.8 if k == 0 else 0)
                c = G[0] if y >= ln - 1 else G[max(0, min(5, int(round(tt))))]
                pxl[x, y] = rgba(c)
    return img


def wall_tile(f, col, mask):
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
        if mask & bit and not (m & N):  # угол твёрдого блока сверху-сбоку
            d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
            sh = np.maximum(sh, 1.4 * np.clip(1 - d / 6.0, 0, 1))
    t = t - sh
    img = Image.new("RGBA", (T, T))
    pxl = img.load()
    ramp = RAMPS["CAVE_WALL"]
    for y in range(T):
        for x in range(T):
            pxl[x, y] = rgba(ramp[max(0, min(4, int(round(t[y, x]))))])
    return img


def big_atlas(f, fn):
    a = Image.new("RGBA", (P * P * T, len(BLOB47) * T), (0, 0, 0, 0))
    for row, m in enumerate(BLOB47):
        for col in range(P * P):
            a.alpha_composite(fn(f, col, m), (col * T, row * T))
    return a


# --- руды ---------------------------------------------------------------------

# роли: h блик (5), c свет (4), b тело (3), d тень (2); обод вокруг — тон 0
NUGGETS = {
    "big": ["..bbb..", ".bhccb.", "bhcccbd", "bccbbdd", ".bbbdd.", "..ddd.."],
    "mid": [".bbb.", "bhcbd", "bccdd", ".bdd."],
    "small": [".bb", "hcb", "bbd"],
    "tiny": ["hb", "bd"],
}
CRYSTALS = {
    "big": [".h...", "hcb..", "hccb.", "ccbbd", "cbbdd", ".bdd.", "..d.."],
    "mid": [".h.", "hcb", "ccd", "cbd", ".d."],
    "small": [".h.", "cbd", ".d."],
    "tiny": ["h", "c", "d"],
}
ROLE = {"h": 5, "c": 4, "b": 3, "d": 2}
ORES = ["COAL", "IRON", "COPPER", "GOLD", "GEM"]
ORE_LAYOUTS = [
    [("big", 2, 2), ("mid", 9, 8), ("tiny", 3, 11)],
    [("mid", 8, 2), ("big", 2, 7), ("small", 11, 11)],
    [("big", 7, 6), ("small", 3, 2), ("tiny", 3, 11)],
    [("mid", 2, 3), ("big", 7, 8), ("small", 11, 2)],
]
GEM_LAYOUTS = [
    [("big", 3, 3), ("mid", 9, 6), ("small", 6, 11)],
    [("mid", 3, 2), ("big", 8, 4), ("tiny", 3, 9)],
    [("big", 6, 2), ("small", 2, 8), ("mid", 10, 9)],
    [("mid", 2, 5), ("big", 9, 6), ("small", 6, 2)],
]


def ore_overlay(kind):
    imgs = []
    R = RAMPS[ORES[kind]]
    shapes, layouts = (CRYSTALS, GEM_LAYOUTS) if ORES[kind] == "GEM" else (NUGGETS, ORE_LAYOUTS)
    for v in range(4):
        body = {}
        for name, x0, y0 in layouts[v]:
            for dy, row in enumerate(shapes[name]):
                for dx, ch in enumerate(row):
                    if ch != ".":
                        body[(x0 + dx, y0 + dy)] = ROLE[ch]
        img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        px = img.load()
        for (x, y) in body:
            for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + ax, y + ay)
                if q not in body and 1 <= q[0] <= 14 and 1 <= q[1] <= 14:
                    px[q] = rgba(R[0])
        for (x, y), tone in body.items():
            px[x, y] = rgba(R[tone])
        imgs.append(img)
    return imgs


# --- трещины ------------------------------------------------------------------

CRACK_PATHS = [
    [[(7, 5), (8, 7), (9, 8), (10, 10)]],
    [[(8, 7), (5, 9), (4, 11)], [(7, 5), (6, 3)]],
    [[(9, 8), (12, 6), (13, 4)], [(10, 10), (11, 13)], [(5, 9), (2, 9)]],
    [[(12, 6), (14, 7)], [(4, 11), (3, 14)], [(6, 3), (4, 1)], [(11, 13), (13, 14)],
     [(8, 7), (9, 3)], [(2, 9), (1, 7)]],
]


def _line4(a, b):
    (x0, y0), (x1, y1) = a, b
    pts = [(x0, y0)]
    x, y = x0, y0
    while (x, y) != (x1, y1):
        dx, dy = x1 - x, y1 - y
        if abs(dx) >= abs(dy):
            x += 1 if dx > 0 else -1
        else:
            y += 1 if dy > 0 else -1
        pts.append((x, y))
    return pts


def crack_overlay(stage):
    img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    px = img.load()
    pts = set()
    for s in range(stage + 1):
        for path in CRACK_PATHS[s]:
            for a, b in zip(path, path[1:]):
                pts.update(_line4(a, b))
    for x, y in pts:
        if inb(x, y):
            px[x, y] = (11, 9, 18, 230)
    if stage >= 2:
        for x, y in list(pts):
            if abs(x - 8) + abs(y - 7) <= 3 and inb(x + 1, y) and (x + 1, y) not in pts:
                px[x + 1, y] = (11, 9, 18, 120)
    return img


# --- чистка сирот в поле (с переносом по краям) ------------------------------------

def _qfield(f):
    q = np.zeros((F, F), dtype=np.int32)
    for y in range(F):
        for x in range(F):
            rid = int(f.ramp[y, x])
            q[y, x] = rid * 16 + _quant(rid, f.t[y, x], f.lo)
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


# --- сборка ---------------------------------------------------------------------

def fields():
    fs = {"dirt": dirt_field(), "stone": stone_field(), "cave_wall": wall_field(),
          "sand": sand_field(), "planks": planks_field()}
    for f in fs.values():
        for _ in range(4):
            if clean_field(f) == 0:
                break
    return fs


def build(out=OUT):
    os.makedirs(out, exist_ok=True)
    fs = fields()
    big_atlas(fs["dirt"], tile_from_field).save(f"{out}/dirt.png")
    big_atlas(fs["dirt"], grass_tile).save(f"{out}/grass.png")
    big_atlas(fs["stone"], tile_from_field).save(f"{out}/stone.png")
    big_atlas(fs["sand"], tile_from_field).save(f"{out}/sand.png")
    big_atlas(fs["planks"], tile_from_field).save(f"{out}/planks.png")
    big_atlas(fs["cave_wall"], wall_tile).save(f"{out}/cave_wall.png")
    ov = Image.new("RGBA", (4 * T, 5 * T))
    full = Image.new("RGBA", (4 * T, 5 * T))
    for k in range(5):
        for v, im in enumerate(ore_overlay(k)):
            ov.alpha_composite(im, (v * T, k * T))
            base = tile_from_field(fs["stone"], (v * 3 + k * 7) % (P * P), 255)
            base.alpha_composite(im)
            full.alpha_composite(base, (v * T, k * T))
    ov.save(f"{out}/ores.png")
    full.save(f"{out}/ore_blocks.png")
    cr = Image.new("RGBA", (4 * T, T))
    for s in range(4):
        cr.alpha_composite(crack_overlay(s), (s * T, 0))
    cr.save(f"{out}/cracks.png")
    save_blob_json(f"{out}/blob47.json")
    return fs


if __name__ == "__main__":
    build()
    print("ok:", sorted(os.listdir(OUT)))
