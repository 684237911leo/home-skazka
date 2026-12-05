"""Блоки Worldbound: земля, дёрн, камень, стена пещеры, песок, руды, доски, трещины.

Запуск из корня репозитория:  python3 tools/art/blocks_all.py
(этот файл можно запускать и отдельно: python3 tools/art/blocks_terrain.py)

Выход: assets/sprites/blocks/
  dirt.png, grass.png, stone.png, cave_wall.png, sand.png
      атлас автотайла 47-blob: 47 столбцов × 4 строки = 752×64.
      столбец = индекс маски в blob47.json["order"] (LOOKUP[сырая маска] → столбец),
      строка = вариант текстуры 0..3 (выбирать по хешу клетки).
  ores.png        оверлей руды (прозрачный фон) 4 столбца-варианта × 5 строк = 64×80,
                  строки: 0 уголь, 1 железо, 2 медь, 3 золото, 4 самоцвет.
                  Рисуется поверх тайла камня с той же маской (второй слой).
  ore_blocks.png  те же руды на внутреннем камне (без граней) — для иконок, 64×80.
  planks.png      доски 4 варианта 64×16, бесшовные (без автотайла).
  cracks.png      трещины копания, 4 стадии 64×16, прозрачный фон, общий для всех блоков.
  blob47.json     порядок масок и таблица lookup на 256 значений.

Биты маски: N=1 NE=2 E=4 SE=8 S=16 SW=32 W=64 NW=128, бит = сосед твёрдый.
Начало координат тайла — левый верхний угол клетки (как в TileMapLayer).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from PIL import Image

from blocks_common import (BLOB47, N, E, W, T, atlas, cells_of, clean_orphans, compose_edges,
                           copy, grid, inb, render, rng, save_blob_json)

OUT = "assets/sprites/blocks"
VARIANTS = 4

PEBBLE_TONES = [[[5, 5, 4], [3, 3, 4]], [[4, 5, 5], [4, 3, 3]]]


# --- общий генератор «комьев/булыжников» из скруглённых прямоугольников -------

def paint_rects(rects, ramp, gap, deep, light, light2, shade, body, edge_gap, chips=()):
    """rects: [(x0, y0, x1, y1, тон_тела)], включительно, внутри 0..14.
    Между прямоугольниками щель (gap; в широких местах deep). Ряд 15 и столбец 15 —
    шов блока edge_gap. Углы скругляются (у крупных — на 2 px). Свет сверху (light)
    и слева (light2), тень снизу и справа (shade)."""
    own = [[-1] * T for _ in range(T)]
    for i, (x0, y0, x1, y1, _) in enumerate(rects):
        w, h = x1 - x0 + 1, y1 - y0 + 1
        cut = 2 if min(w, h) >= 6 else 1
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                dx = min(x - x0, x1 - x)
                dy = min(y - y0, y1 - y)
                if dx + dy < cut:
                    continue
                assert own[y][x] == -1, ("пересечение", rects[i])
                own[y][x] = i

    def g_(x, y):
        return not inb(x, y) or own[y][x] == -1

    g = grid((ramp, gap))
    for y in range(T):
        for x in range(T):
            i = own[y][x]
            if i == -1:
                if x == T - 1 or y == T - 1:
                    g[y][x] = (ramp, edge_gap)
                elif g_(x - 1, y) and g_(x, y - 1) and g_(x + 1, y) and g_(x, y + 1):
                    g[y][x] = (ramp, deep)
                continue
            b = rects[i][4]
            if g_(x, y - 1):
                t = light if (g_(x - 1, y) or g_(x - 2, y) or g_(x - 3, y)) else light2
            elif g_(x - 1, y):
                t = light2
            elif g_(x, y + 1) or g_(x + 1, y):
                t = shade
            else:
                t = b
            g[y][x] = (ramp, t)
    for x, y, t in chips:
        if own[y][x] != -1 and own[y][x + 1] == own[y][x]:
            g[y][x] = g[y][x + 1] = (ramp, t)
    return g


# --- земля --------------------------------------------------------------------

BALLS = [
    [".##.", "####", ".##."],
    [".##.", "####", "####", ".##."],
    [".###.", "#####", "#####", ".###."],
    [".###.", "#####", "#####", "#####", ".###."],
    [".####.", "######", "######", ".####."],
    [".##..", "####.", "#####", ".###."],
]


def dirt_interior(v):
    """Комья-шарики внахлёст (нижние поверх верхних), под каждым тёмная щель,
    свет сверху-слева; 1–2 камешка; светлая кромка сверху-слева, шов снизу-справа."""
    r = rng(1000 + v)
    D = "DIRT"
    g = grid((D, 2))
    balls = []
    for j in range(4):
        for i in range(3):
            sh = r.choice(BALLS)
            x = i * 5 + r.randint(-1, 1)
            y = j * 4 - 1 + r.randint(-1, 1)
            balls.append((y, x, sh, r.choice([3, 4, 3])))
    for _ in range(2):
        balls.append((r.randint(1, 11), r.randint(1, 11), r.choice(BALLS[:3]), 4))
    balls.sort(key=lambda b: (b[0], b[1]))
    for y0, x0, sh, body in balls:
        pts = set(cells_of(sh, x0, y0))
        lt, sd = (5, 3) if body == 4 else (4, 2)
        for (x, y) in pts:  # тень-щель под комом
            if (x, y + 1) not in pts and 0 <= x <= 14 and 0 <= y + 1 <= 14:
                g[y + 1][x] = (D, 1)
        for (x, y) in pts:
            if not (0 <= x <= 14 and 0 <= y <= 14):
                continue
            if (x, y - 1) not in pts:
                t = lt
            elif (x - 1, y) not in pts and (x, y - 2) not in pts:
                t = lt
            elif (x, y + 1) not in pts or (x + 1, y) not in pts:
                t = sd
            else:
                t = body
            g[y][x] = (D, t)
    clean_orphans(g)
    # камешки 3×2 с тенью: светлый верх, тёмный низ (только в вариантах 1 и 3)
    n = v % 2
    tries = 0
    while n and tries < 60:
        tries += 1
        x, y = r.randint(2, 11), r.randint(2, 11)
        pat = r.choice(PEBBLE_TONES)
        for dy, row in enumerate(pat):
            for dx, t in enumerate(row):
                g[y + dy][x + dx] = ("STONE", t)
        for dx in range(3):
            g[y + 2][x + dx] = (D, 1)
        n -= 1
    # кромка блока: светлее сверху и слева, шов снизу и справа
    for i in range(T):
        for (x, y) in ((i, 0), (0, i)):
            c = g[y][x]
            if c[0] == D and c[1] < 5:
                g[y][x] = (D, min(5, c[1] + 1))
        g[T - 1][i] = (D, 1)
        g[i][T - 1] = (D, 1) if g[i][T - 1][1] >= 3 or g[i][T - 1][0] != D else (D, 0)
    g[T - 1][T - 1] = (D, 0)
    return clean_orphans(g)


def _bevel(g, ramp, light, left, bottom, right):
    """Кромка блока: светлая 1 px сверху и слева, тень снизу и справа."""
    for x in range(T):
        g[0][x] = (ramp, light)
        g[T - 1][x] = (ramp, bottom)
    for y in range(1, T - 1):
        g[y][0] = (ramp, left)
        g[y][T - 1] = (ramp, right)


DIRT_TONES = {"outline": 0, "top": 6, "left": 5, "shade": 1}


def dirt_tile(v, mask):
    return compose_edges(dirt_interior(v), mask, "DIRT", DIRT_TONES)


# --- дёрн ---------------------------------------------------------------------

def grass_tile(v, mask):
    """Земля + шапка травы на открытом верху: неровная кромка, потёки вниз,
    языки по открытым бокам, скругление внешних углов."""
    g = dirt_tile(v, mask)
    if mask & N:
        return g
    r = rng(5000 + v)
    G = "GRASS"
    w_open = not (mask & W)
    e_open = not (mask & E)
    # верх травинок t(x): прогоны ширины 1–3 с высотой 0..2 → кромка 1–3 px
    t = []
    while len(t) < T:
        h = r.choice([0, 1, 1, 2])
        if t and h == t[-1]:
            h = (h + 1) % 3
        t += [h] * (r.choice([2, 2, 3]) if h == 0 else r.choice([1, 2, 2, 3]))
    t = t[:T]
    band = [5] * T  # низ сплошной полосы травы (включительно)
    # потёки: 3 штуки шириной 2 с зазором ≥2, свисают на 2–4 px, кончик сужается
    starts, tries = [], 0
    while len(starts) < 3 and tries < 100:
        tries += 1
        c = r.randint(2, T - 4)
        if all(abs(c - o) >= 4 for o in starts):
            starts.append(c)
    for c in starts:
        d = r.choice([2, 3, 4])
        band[c] = band[c + 1] = 5 + d
        band[c + r.choice([0, 1])] -= 1
    if w_open:
        t[0], t[1] = 2, 1
        band[0] = band[1] = 5 + r.choice([3, 4, 5])
        band[0] -= 1
    if e_open:
        t[T - 1], t[T - 2] = 2, 1
        band[T - 1] = band[T - 2] = 5 + r.choice([3, 4, 5])
        band[T - 1] -= 1
    for x in range(T):
        for y in range(0, t[x]):
            g[y][x] = None
        for y in range(t[x], band[x] + 1):
            depth = y - t[x]
            if y == band[x]:
                tone = 2 if band[x] > 5 else 1
            elif depth == 0:
                tone = 5 if t[x] == 0 else 4
            elif depth == 1:
                tone = 4
            else:
                tone = 3
            g[y][x] = (G, tone)
        # тень дёрна на земле
        y = band[x] + 1
        if y < T and g[y][x] is not None and g[y][x][0] == "DIRT":
            g[y][x] = ("DIRT", 0) if y < T - 1 else g[y][x]
    # тёмные пятна в толще травы (кластеры 2 px)
    for _ in range(2):
        x = r.randint(2, T - 4)
        if band[x] >= 4 and band[x + 1] >= 4 and t[x] <= 1 and t[x + 1] <= 1:
            g[3][x] = g[3][x + 1] = (G, 2)
    # боковые грани: контур и свет/тень
    if w_open:
        for y in range(t[0], band[0] + 1):
            g[y][0] = (G, 0)
        for y in range(t[1] + 1, band[1]):
            g[y][1] = (G, 4)
    if e_open:
        for y in range(t[T - 1], band[T - 1] + 1):
            g[y][T - 1] = (G, 0)
        for y in range(t[T - 2] + 1, band[T - 2]):
            g[y][T - 2] = (G, 2)
    return clean_orphans(g, keep={("DIRT", 0), (G, 0)})


# --- камень и стена пещеры ----------------------------------------------------

# Булыжники камня, нарисованы вручную: (x0, y0, x1, y1) включительно, щели 1 px.
# Булыжники камня, нарисованы вручную: (x0, y0, x1, y1) включительно, щели 1 px.
STONE_LAYOUTS = [
    [(0, 0, 8, 5), (10, 0, 14, 6), (0, 7, 5, 14), (7, 8, 14, 14)],
    [(0, 0, 5, 6), (7, 0, 14, 4), (0, 8, 7, 14), (9, 6, 14, 14)],
    [(0, 0, 4, 4), (6, 0, 14, 5), (0, 6, 5, 14), (7, 7, 14, 14)],
    [(0, 0, 7, 6), (9, 0, 14, 3), (9, 5, 14, 9), (0, 8, 6, 14), (8, 11, 14, 14)],
]


def stone_interior(v):
    """Крупные булыжники 4–5 на блок, свет сверху-слева, тень снизу-справа, сколы."""
    r = rng(2000 + v)
    rects = [(x0, y0, x1, y1, r.choice([4, 4, 3])) for x0, y0, x1, y1 in STONE_LAYOUTS[v]]
    chips = []
    for (x0, y0, x1, y1, _) in rects:
        if x1 - x0 >= 5 and y1 - y0 >= 4:
            chips.append((r.randint(x0 + 2, x1 - 3), r.randint(y0 + 2, y1 - 2), 3))
    g = paint_rects(rects, "STONE", gap=1, deep=1, light=6, light2=5, shade=3, body=4,
                    edge_gap=0, chips=chips)
    clean_orphans(g)
    return g


STONE_TONES = {"outline": 0, "top": 6, "left": 5, "shade": 1}

# камень → стена пещеры: те же формы, без светлых тонов (нет светлой кромки)
WALL_MAP = {0: 0, 1: 1, 2: 2, 3: 3, 4: 4, 5: 4, 6: 4}


def stone_tile(v, mask):
    return compose_edges(stone_interior(v), mask, "STONE", STONE_TONES)


def wall_interior(v):
    g = stone_interior(v)
    return [[("CAVE_WALL", WALL_MAP[c[1]]) if c is not None and c[0] == "STONE" else c for c in row]
            for row in g]


WALL_TONES = {"outline": 0, "top": 4, "left": 4, "shade": 2}


def wall_tile(v, mask):
    return compose_edges(wall_interior(v), mask, "CAVE_WALL", WALL_TONES)


# --- песок --------------------------------------------------------------------

def sand_interior(v):
    """Мягкая рябь короткими штрихами вразбежку, зёрна парами, мягкая кромка блока."""
    r = rng(3000 + v)
    A = "SAND"
    g = grid((A, 3))
    rows = [2, 6, 10]
    r.shuffle(rows)
    for y in rows:
        y += r.randint(0, 1)
        x0 = r.randint(1, 9)
        ln = r.randint(3, 5)
        for x in range(x0, x0 + ln):
            g[y][x] = (A, 4)
            g[y + 1][x + 1] = (A, 2)
    for _ in range(3):
        x, y = r.randint(1, 12), r.randint(1, 13)
        if all(g[y][x + i] == (A, 3) for i in range(2)):
            t = r.choice([2, 4])
            g[y][x] = g[y][x + 1] = (A, t)
    clean_orphans(g)
    _bevel(g, A, light=4, left=4, bottom=1, right=2)
    return g


SAND_TONES = {"outline": 0, "top": 5, "left": 4, "shade": 1}


def sand_tile(v, mask):
    return compose_edges(sand_interior(v), mask, "SAND", SAND_TONES)


# --- руды ---------------------------------------------------------------------

# роли: h блик (5), c ядро (4), b тело (3), d тень тела (2); обод вокруг — тон 0
NUGGETS = {
    "big": [".bbb..", "bhcbb.", "bccbbd", ".bbbdd", "..ddd."],
    "mid": [".bb.", "bhcb", "bcdd", ".dd."],
    "mid2": ["bb.", "hcb", "ccd", ".d."],
    "small": ["hb", "bb"],
}
ROLE = {"h": 5, "c": 4, "b": 3, "d": 2}
ORES = ["COAL", "IRON", "COPPER", "GOLD", "GEM"]

ORE_LAYOUTS = [  # (форма, x, y) — всё в пределах 2..13
    [("big", 2, 3), ("mid", 9, 8), ("small", 4, 11)],
    [("mid", 9, 2), ("big", 2, 7), ("small", 11, 11)],
    [("big", 7, 6), ("mid2", 3, 2), ("small", 3, 11)],
    [("mid", 2, 3), ("big", 7, 8), ("small", 11, 3)],
]
VEINS = [  # (x, y, dx, dy, длина): жилы-ступеньки от самородков наружу
    [(8, 3, 1, -1, 3), (6, 9, -1, 1, 2), (12, 12, 1, 1, 2)],
    [(12, 4, 1, 1, 2), (8, 6, 1, -1, 2), (2, 12, 0, 1, 2), (7, 12, 1, 1, 2)],
    [(13, 9, 1, 1, 1), (6, 3, 1, 0, 3), (7, 11, -1, 1, 2)],
    [(6, 4, 1, -1, 3), (13, 10, 1, 0, 1), (3, 9, -1, 1, 3)],
]


def ore_overlay(kind, v):
    """Самородки с тёмным ободом, яркое ядро 2–3 px, блик 1 px, 2–4 жилы."""
    g = grid(None)
    R = ORES[kind]
    for (x, y, dx, dy, ln) in VEINS[v]:
        for i in range(ln):
            # жила ступенькой без диагональных разрывов (4-связная)
            px, py = x + dx * i, y + dy * i
            for qx, qy in ((px, py), (px + dx, py) if dx and dy else (px, py)):
                if 2 <= qx <= 13 and 2 <= qy <= 13:
                    g[qy][qx] = (R, 2)
    body = {}
    for name, x0, y0 in ORE_LAYOUTS[v]:
        for dy, row in enumerate(NUGGETS[name]):
            for dx, ch in enumerate(row):
                if ch != ".":
                    body[(x0 + dx, y0 + dy)] = ROLE[ch]
    for (x, y) in body:
        for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + ax, y + ay)
            if q not in body and inb(*q):
                g[q[1]][q[0]] = (R, 0)
    for (x, y), tone in body.items():
        g[y][x] = (R, tone)
    return g


# --- доски --------------------------------------------------------------------

def planks_tile(v):
    """4 доски по 4 px: светлая кромка, волокна, шов; стыки вразбежку, гвозди у стыков."""
    r = rng(4000 + v)
    Wd = "WOOD"
    g = grid((Wd, 3))
    joints = [(r.randint(0, 15)) for _ in range(4)]
    for b in range(4):
        y0 = b * 4
        for x in range(T):
            g[y0][x] = (Wd, 4)
            g[y0 + 1][x] = (Wd, 3)
            g[y0 + 2][x] = (Wd, 3)
            g[y0 + 3][x] = (Wd, 1)
        # волокно: 1–2 штриха по 3–5 px
        for _ in range(r.choice([1, 2])):
            yy = y0 + r.choice([1, 2])
            x0 = r.randint(0, 15)
            for i in range(r.randint(3, 5)):
                g[yy][(x0 + i) % T] = (Wd, 2)
        j = joints[b]
        for yy in range(y0, y0 + 3):
            g[yy][j] = (Wd, 1)
            g[yy][(j + 1) % T] = (Wd, 4)
            g[yy][(j - 1) % T] = (Wd, 2)
        # гвозди 2×2 по обе стороны стыка: светлая пара сверху, тёмная снизу
        for nx in ((j - 3) % T, (j + 2) % T):
            g[y0 + 1][nx] = g[y0 + 1][(nx + 1) % T] = (Wd, 5)
            g[y0 + 2][nx] = g[y0 + 2][(nx + 1) % T] = (Wd, 0)
    # сироты с учётом бесшовности (соседи по кругу)
    src = copy(g)
    for y in range(T):
        for x in range(T):
            nb8 = [src[(y + dy) % T][(x + dx) % T] for dx in (-1, 0, 1) for dy in (-1, 0, 1) if dx or dy]
            if src[y][x] not in nb8:
                nb4 = [src[(y + dy) % T][(x + dx) % T] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
                g[y][x] = max(set(nb4), key=nb4.count)
    return g


# --- трещины ------------------------------------------------------------------

CRACK_PATHS = [
    [[(7, 5), (8, 7), (9, 8), (10, 10)]],
    [[(8, 7), (5, 9), (4, 11)], [(7, 5), (6, 3)]],
    [[(9, 8), (12, 6), (13, 4)], [(10, 10), (11, 13)], [(5, 9), (2, 9)]],
    [[(12, 6), (14, 7)], [(4, 11), (3, 14)], [(6, 3), (4, 1)], [(11, 13), (13, 14)],
     [(8, 7), (9, 3)], [(2, 9), (1, 7)]],
]


def _line4(a, b):
    """Отрезок, 4-связный (без диагональных стыков)."""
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
    dark = (11, 9, 18, 230)
    soft = (11, 9, 18, 120)
    pts = set()
    for s in range(stage + 1):
        for path in CRACK_PATHS[s]:
            for a, b in zip(path, path[1:]):
                pts.update(_line4(a, b))
    for x, y in pts:
        if inb(x, y):
            px[x, y] = dark
    if stage >= 2:  # раскрытие у центра: тёмный край справа-снизу
        for x, y in list(pts):
            if abs(x - 8) + abs(y - 7) <= 3 and inb(x + 1, y) and (x + 1, y) not in pts:
                px[x + 1, y] = soft
    return img


# --- сборка атласов -----------------------------------------------------------

def blob_atlas(tile_fn):
    rows = []
    for v in range(VARIANTS):
        rows.append([render(tile_fn(v, m)) for m in BLOB47])
    return atlas(rows)


def build(out=OUT):
    os.makedirs(out, exist_ok=True)
    blob_atlas(dirt_tile).save(f"{out}/dirt.png")
    blob_atlas(grass_tile).save(f"{out}/grass.png")
    blob_atlas(stone_tile).save(f"{out}/stone.png")
    blob_atlas(wall_tile).save(f"{out}/cave_wall.png")
    blob_atlas(sand_tile).save(f"{out}/sand.png")
    ov, full = [], []
    for k in range(len(ORES)):
        ov.append([render(ore_overlay(k, v)) for v in range(VARIANTS)])
        row = []
        for v in range(VARIANTS):
            im = render(stone_interior(v))
            im.alpha_composite(render(ore_overlay(k, v)))
            row.append(im)
        full.append(row)
    atlas(ov).save(f"{out}/ores.png")
    atlas(full).save(f"{out}/ore_blocks.png")
    atlas([[render(planks_tile(v)) for v in range(VARIANTS)]]).save(f"{out}/planks.png")
    atlas([[crack_overlay(s) for s in range(4)]]).save(f"{out}/cracks.png")
    save_blob_json(f"{out}/blob47.json")


if __name__ == "__main__":
    build()
    print("ok:", sorted(os.listdir(OUT)))
