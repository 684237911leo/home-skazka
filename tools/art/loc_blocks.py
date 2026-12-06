"""Блоки локаций вылазки (горы, лес) в устройстве блоков v2: бесшовные поля 128×128 (8×8 блоков),
атлас 1024×752, столбец = (x mod 8) + 8·(y mod 8), строка = blob47.json["lookup"][маска].

Запуск из корня репозитория:  python3 tools/art/loc_all.py   (или этот файл отдельно)

Выход: assets/sprites/locations/blocks/
  snow.png               SNOW (14): плотный снег; открытый верх — сугроб-шапка с бликом, по бокам свисает
  snow_dirt.png          земля под снегом: DIRT с открытым верхом в горах (аналог grass.png)
  ice.png                ICE (15): голубые пластины, блики и трещины, альфа только 0/255
  granite.png            GRANITE (16): серо-розовые плиты с крупным зерном
  moss_dirt.png          MOSS_DIRT (17): лесная земля с пятнами мха; открытый верх — толстая моховая шапка
  cave_wall_granite.png  стена пещеры гор (маска = твёрдые соседи перед стеной, как cave_wall.png)
  cave_wall_moss.png     стена пещеры леса: тёмная порода с пятнами мха
SAND (18) — общий атлас assets/sprites/blocks/sand.png (v2), не дублируется.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import loc_palette  # noqa: E402

loc_palette.register()  # до импорта blocks_terrain: он строит список рамп при импорте

import blocks_terrain as bt  # noqa: E402
from blocks_common import E, N, NE, NW, S, SE, SW, T, W, reduce_mask  # noqa: E402
from palette import RAMPS, rgba  # noqa: E402

OUT = "assets/sprites/locations/blocks"
F, P = bt.F, bt.P


# --- поля ---------------------------------------------------------------------

def snow_field():
    """Плотный снег: пологие вытянутые комья (слои наметённого снега), голубые тени под комьями."""
    r = random.Random(41)
    f = bt.Field("SNOW_BLOCK", 4.0)
    pts = bt.jitter_grid(r, 13)
    near, e, ox, oy, k = bt.voronoi(pts, [(r.uniform(0.55, 0.7), r.uniform(1.3, 1.6)) for _ in pts])
    tone = np.array([r.uniform(-0.35, 0.35) for _ in range(k)])
    big = bt.periodic_noise(r, amp=0.35)
    t = 4.4 + tone[near] + big
    t = np.where(oy < -2.0, t + 0.7, t)
    t = np.where(oy > 1.6, t - 0.8, t)
    t = np.where((e < 1.0) & ((oy > -0.3) | (ox > 1.0)), t - 1.3, t)
    f.t = np.clip(t, 2.0, 5.4)
    for _ in range(26):  # искры: пары бликов
        x, y = r.randrange(F), r.randrange(F)
        if f.t[y, x] >= 4.5:
            f.put(x, y, "SNOW_BLOCK", 6)
            f.put(x + 1, y, "SNOW_BLOCK", 6)
    return f


def _forest_dirt():
    """Лесная земля: поле земли v2, сдвинутое и отражённое (бесшовность сохраняется), в рампе перегноя."""
    f = bt.dirt_field()
    f.t = np.roll(np.roll(f.t[:, ::-1], 37, 1), 53, 0).copy()
    f.ramp = np.roll(np.roll(f.ramp[:, ::-1], 37, 1), 53, 0).copy()
    f.ramp[f.ramp == bt.RID["DIRT"]] = bt.RID["FOREST_DIRT"]
    f.main = "FOREST_DIRT"
    f.lo = {bt.RID["FOREST_DIRT"]: 1}
    return f


def moss_dirt_field():
    r = random.Random(42)
    f = _forest_dirt()
    noise = bt.periodic_noise(r, terms=10, amp=1.0, fmax=7)
    patch = noise > 0.5
    rid = bt.RID["MOSS"]
    up = np.roll(patch, 1, 0)      # пиксель сверху тоже мох
    down = np.roll(patch, -1, 0)
    base_t = f.t.copy()
    for y, x in zip(*np.where(patch)):
        t = 2.6 + (base_t[y, x] - 3.0) * 0.9   # мох повторяет комья земли под собой
        if not up[y, x]:
            t = 4.2                 # светлая кромка сверху пятна
        elif not down[y, x]:
            t = 1.2                 # тёмный край снизу
        f.ramp[y, x] = rid
        f.t[y, x] = t
    # светлые «листики» мха парами внутри пятен
    for _ in range(90):
        x, y = r.randrange(F - 1), r.randrange(1, F)
        if patch[y, x] and patch[y, x + 1] and up[y, x]:
            f.t[y, x] = f.t[y, x + 1] = 4.6
    f.lo[rid] = 1
    return f, patch


def ice_field():
    r = random.Random(43)
    f = bt.Field("ICE", 3.5)
    pts = bt.darts(r, 9.0, 17.0)
    scale = [(r.uniform(0.8, 1.2), r.uniform(0.8, 1.2)) for _ in pts]
    near, e, ox, oy, k = bt.voronoi([(x, y) for x, y, _ in pts], scale)
    tone = np.array([r.uniform(-0.4, 0.4) for _ in range(k)])
    phase = np.array([r.randrange(23) for _ in range(k)])
    big = bt.periodic_noise(r, amp=0.3)
    ln = np.sqrt(ox ** 2 + oy ** 2) + 1e-6
    lit = (-ox - oy) / ln / math.sqrt(2)
    t = 3.4 + tone[near] + big + lit * 0.3
    edge = e < 2.0
    t = np.where(edge & (lit > 0.3), t + 1.4, t)
    t = np.where(edge & (lit < -0.3), t - 0.9, t)
    t = np.where(e < 0.8, 1.6, t)                         # тонкий шов между пластинами
    # блики: короткие диагональные штрихи (два параллельных) в верхне-левой части пластины
    yy, xx = np.mgrid[0:F, 0:F]
    diag = (xx + yy + phase[near]) % 23
    zone = (ln < 6.5) & (lit > -0.2) & (e > 2.2)
    t = np.where(zone & (diag == 0), 6.0, t)
    t = np.where(zone & (diag == 1), 5.2, t)
    t = np.where(zone & (diag == 4), 5.0, t)
    f.t = t
    # трещины: ломаные тёмные линии со светлой кромкой снизу-справа
    for _ in range(9):
        x, y = r.uniform(0, F), r.uniform(0, F)
        a = r.uniform(0, math.tau)
        px_, py_ = int(x), int(y)
        for _s in range(r.randint(6, 12)):
            a += r.uniform(-0.7, 0.7)
            x += math.cos(a)
            y += math.sin(a)
            nx, ny = int(x), int(y)
            if nx != px_ and ny != py_:
                f.put(nx, py_, "ICE", 1)
            f.put(nx, ny, "ICE", 1)
            f.put(nx + 1, ny + 1, "ICE", 5)
            px_, py_ = nx, ny
    f.lo[bt.RID["ICE"]] = 1
    return f


GRAIN_SHAPES = [[(0, 0), (1, 0)], [(0, 0), (0, 1)], [(0, 0), (1, 0), (0, 1)], [(0, 0), (1, 0), (1, 1)],
                [(0, 0), (1, 0), (2, 0)], [(0, 0), (1, 0), (0, 1), (1, 1)]]


def granite_field():
    r = random.Random(44)
    f = bt.Field("GRANITE", 3.6)
    pts = bt.darts(r, 7.0, 14.0)
    scale = [(r.uniform(0.75, 1.25), r.uniform(0.75, 1.25)) for _ in pts]
    near, e, ox, oy, k = bt.voronoi([(x, y) for x, y, _ in pts], scale)
    tone = np.array([r.uniform(-0.4, 0.4) for _ in range(k)])
    big = bt.periodic_noise(r, amp=0.3)
    ln = np.sqrt(ox ** 2 + oy ** 2) + 1e-6
    lit = (-ox - oy) / ln / math.sqrt(2)
    t = 3.6 + tone[near] + big
    edge = e < 2.4
    t = np.where(edge & (lit > 0.25), t + 1.0, t)
    t = np.where(edge & (lit < -0.25), t - 0.8, t)
    t = np.where(~edge, t + lit * 0.3, t)
    t = np.where(e < 0.95, 1.8, t)
    t = np.where(e < 0.45, 1.2, t)
    f.t = t
    # крупные зёрна: розовый шпат, тёмная слюда, светлый кварц — кластеры 2–4 px вдали от швов
    placed = 0
    while placed < 300:
        x, y = r.randrange(F), r.randrange(F)
        if e[y, x] < 1.6:
            continue
        shape = r.choice(GRAIN_SHAPES)
        kind = r.random()
        lt = lit[y, x] > 0
        for i, (dx, dy) in enumerate(shape):
            if kind < 0.5:
                f.put(x + dx, y + dy, "FELDSPAR", (3 if lt else 2) if i == 0 else 2)
            elif kind < 0.8:
                f.put(x + dx, y + dy, "GRANITE", 1)
            else:
                f.put(x + dx, y + dy, "GRANITE", 6 if (i == 0 and lt) else 5)
        placed += 1
    f.lo[bt.RID["FELDSPAR"]] = 1
    return f


def wall_field(ramp, seed, cells=24, moss=False):
    """Стена пещеры локации: щебень низкого контраста (тоны 1..4), у лесной — пятна мха сверху камней."""
    r = random.Random(seed)
    f = bt.Field(ramp)
    near, e, ox, oy, k = bt.voronoi(bt.jitter_grid(r, cells))
    tone = np.array([r.uniform(-0.5, 0.5) for _ in range(k)])
    big = bt.periodic_noise(r, amp=0.45)
    t = 3.0 + tone[near] + big
    t = np.where(oy < -1.2, t + 0.6, t)
    t = np.where(oy > 1.2, t - 0.4, t)
    t = np.where(e < 0.8, 1.6 + big * 0.3, t)
    f.t = np.clip(t, 1.0, 4.4)
    if moss:
        noise = bt.periodic_noise(r, terms=7, amp=1.0, fmax=5)
        cap = (noise > 0.25) & (oy < -0.5) & (e > 0.9)   # мох на верхних гранях камней
        rid = bt.RID["WALL_MOSS"]
        up = np.roll(cap, 1, 0)
        for y, x in zip(*np.where(cap)):
            f.ramp[y, x] = rid
            f.t[y, x] = 3.4 if not up[y, x] else 2.2 + (noise[y, x] - 0.25)
        f.lo[rid] = 1
    return f


# --- шапки (дёрн из снега и мха) --------------------------------------------------

def _profile(seed, dip_max, bot_lo, bot_hi, drip_p, drip_lo, drip_hi, round_=False):
    r = random.Random(seed)
    top = [0] * F
    bottom = [bot_lo] * F
    x = r.randint(0, 3)
    while x < F:
        w = r.randint(3, 6) if round_ else r.randint(2, 4)
        dip = r.randint(1, dip_max)
        for k in range(w):
            if x + k < F:
                edge = k == 0 or k == w - 1
                top[x + k] = max(0, dip - 1) if edge else dip
        x += w + r.randint(4, 9)
    x = 0
    while x < F:
        w = r.randint(2, 4) if round_ else r.randint(1, 3)
        drip = r.randint(drip_lo, drip_hi) if r.random() < drip_p else r.randint(bot_lo, bot_hi)
        for k in range(w):
            if x + k < F:
                edge = (k == 0 or k == w - 1) and w > 1
                bottom[x + k] = drip - (1 if edge else 0)
        x += w
    return top, bottom


SNOW_TOP, SNOW_BOTTOM = _profile(51, 1, 5, 6, 0.4, 7, 9, round_=True)
MOSS_TOP, MOSS_BOTTOM = _profile(52, 2, 5, 6, 0.45, 8, 11)


def cap_tile(f, col, mask, body, kind):
    """Тайл тела + шапка, если верх открыт. kind: 'snow' (сугроб) или 'moss' (моховой дёрн)."""
    img = bt.tile_from_field(f, col, mask)
    if mask & N:
        return img
    snow = kind == "snow"
    R = RAMPS["SNOW_BLOCK"] if snow else RAMPS["MOSS"]
    TOP, BOT = (SNOW_TOP, SNOW_BOTTOM) if snow else (MOSS_TOP, MOSS_BOTTOM)
    px0 = col % P
    pxl = img.load()
    w_open, e_open = not (mask & W), not (mask & E)
    shadow_under = rgba(RAMPS[body][1]) if body else rgba(R[3])
    for x in range(T):
        X = px0 * T + x
        top, bot = TOP[X], BOT[X]
        if (x <= 1 and w_open) or (x >= 14 and e_open):
            top = max(top, 2 - min(x, 15 - x))
        for y in range(0, top):
            pxl[x, y] = (0, 0, 0, 0)
        for y in range(top, bot + 1):
            d = y - top
            if snow:
                if d == 0:
                    tt = 1 if (x == 0 and w_open) or (x == 15 and e_open) else 6 if X % 5 else 5
                elif d == 1:
                    tt = 5
                elif y == bot:
                    tt = 2
                elif y == bot - 1:
                    tt = 3
                else:
                    tt = 4 if (X * 3 + y) % 9 else 5
                if d == 0 and top > 0:
                    tt = 0 if tt == 1 else tt
                pxl[x, y] = rgba(R[tt])
            else:
                tt = 4.6 - d * 0.45
                if (X * 5 + y * 3) % 7 == 0:
                    tt -= 0.8
                if y == bot:
                    tt = 0
                elif y == bot - 1:
                    tt = min(tt, 1)
                if d == 0:
                    tt = 5 if X % 3 else 4
                pxl[x, y] = rgba(R[max(0, min(5, int(round(tt))))])
        # контур сверху у сугроба: тёмная линия только на краях выемок (силуэт читается на снежном фоне)
        if bot + 1 < T and pxl[x, bot + 1][3] and shadow_under is not None:
            pxl[x, bot + 1] = shadow_under
    # открытые бока: снег сползает округлым валиком, мох свисает прядями
    for side, open_ in ((0, w_open), (1, e_open)):
        if not open_:
            continue
        rr = random.Random(900 + col * 2 + side + (0 if snow else 500))
        for k in range(3):
            x = k if side == 0 else T - 1 - k
            if snow:
                ln = (8, 7, 5)[k] + rr.randint(-1, 1)
            else:
                ln = 11 - k * 2 + rr.randint(-1, 1)
                if k == 2 and rr.random() < 0.5:
                    continue
            for y in range(2 - min(k, 2), ln):
                if snow:
                    tt = 2 if y >= ln - 1 else (3 if k == 0 or y >= ln - 2 else 5)
                    if k == 0:
                        tt = 0 if y >= ln - 1 else 2 if side == 1 else 3
                    c = R[tt]
                else:
                    tt = 3.4 - y * 0.25 - (0.8 if k == 0 else 0)
                    c = R[0] if y >= ln - 1 else R[max(0, min(5, int(round(tt))))]
                pxl[x, y] = rgba(c)
    return img


def wall_tile(f, col, mask):
    """Стена: тень от твёрдых соседей перед стеной (как wall_tile блоков v2, но в рампе поля)."""
    px, py = col % P, col // P
    t = f.t[py * T:(py + 1) * T, px * T:(px + 1) * T].copy()
    ramp = f.ramp[py * T:(py + 1) * T, px * T:(px + 1) * T]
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
    img = Image.new("RGBA", (T, T))
    pxl = img.load()
    for y in range(T):
        for x in range(T):
            rn = bt.RAMP_NAMES[int(ramp[y, x])]
            hi = 4 if rn != "WALL_MOSS" else 4
            pxl[x, y] = rgba(RAMPS[rn][max(0, min(hi, int(round(t[y, x]))))])
    return img


def fields():
    fs = {
        "snow": snow_field(),
        "dirt": bt.dirt_field(),
        "ice": ice_field(),
        "granite": granite_field(),
        "moss_dirt": moss_dirt_field()[0],
        "cave_wall_granite": wall_field("CAVE_WALL_GRANITE", 45, cells=20),
        "cave_wall_moss": wall_field("CAVE_WALL_MOSS", 46, cells=26, moss=True),
    }
    for f in fs.values():
        for _ in range(4):
            if bt.clean_field(f) == 0:
                break
    return fs


ATLASES = ("snow", "snow_dirt", "ice", "granite", "moss_dirt", "cave_wall_granite", "cave_wall_moss")


def build(out=OUT):
    os.makedirs(out, exist_ok=True)
    fs = fields()
    bt.big_atlas(fs["snow"], lambda f, c, m: cap_tile(f, c, m, None, "snow")).save(f"{out}/snow.png")
    bt.big_atlas(fs["dirt"], lambda f, c, m: cap_tile(f, c, m, "DIRT", "snow")).save(f"{out}/snow_dirt.png")
    bt.big_atlas(fs["ice"], bt.tile_from_field).save(f"{out}/ice.png")
    bt.big_atlas(fs["granite"], bt.tile_from_field).save(f"{out}/granite.png")
    bt.big_atlas(fs["moss_dirt"], lambda f, c, m: cap_tile(f, c, m, "FOREST_DIRT", "moss")).save(f"{out}/moss_dirt.png")
    bt.big_atlas(fs["cave_wall_granite"], wall_tile).save(f"{out}/cave_wall_granite.png")
    bt.big_atlas(fs["cave_wall_moss"], wall_tile).save(f"{out}/cave_wall_moss.png")
    return fs


if __name__ == "__main__":
    build()
    print("ok:", sorted(os.listdir(OUT)))
