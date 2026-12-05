"""Мелкая флора: кусты, ягодный куст, трава, цветы, грибы, пни, саженцы.

Все спрайты на 16 px сетке, земля — нижняя строка картинки (спрайт ставится
на верх блока земли: низ картинки = верх блока). Контур 1 px тоном 0 рампы
соседа добавляется автоматически, щели между травинками становятся контуром.

Запуск: python3 tools/art/plants_small.py  (из корня репозитория)
"""
import json
import os
import random

from plants_lib import Canvas, crown
from plants_trees import trunk_base, ROOTS_BIG, ROOTS_SMALL, EDGES, dark_bottom

OUT = "assets/sprites/plants"
T = 16


def finish(cv, clean=True):
    if clean:
        cv.clean_orphans()
    cv.outline()
    # контур под нижней строкой не нужен: там земля
    return cv


def blade(cv, bx, h, lean, ramp="PLANT_GRASS", base=15, tip_bright=True, curve=2.0):
    """Травинка 1 px от земли вверх: низ темнее, кончик светлее."""
    pts = []
    for j in range(h):
        f = j / max(1, h - 1)
        x = bx + int(round(lean * f ** curve))
        y = base - j
        pts.append((x, y))
        if f < 0.34 and j >= 2 or j < 2:
            t = 2
        elif f < 0.67:
            t = 3
        else:
            t = 4
        if tip_bright and j >= h - 2 and h >= 5 and lean <= 0:
            t = 5
        cv.set(x, y, ramp, t)
    # если шаг по x больше 1 — заполняем, чтобы линия была непрерывной
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if abs(x1 - x0) > 1:
            cv.set((x0 + x1) // 2, y0, ramp, cv.get(x0, y0)[1])
    return pts


def leaf(cv, x, y, side, ramp="PLANT_GRASS", size=2):
    """Листик от стебля в сторону side (−1 влево, 1 вправо), верх светлый."""
    if size == 1:
        cv.set(x + side, y, ramp, 4)
        cv.set(x + 2 * side, y - 1, ramp, 4)
        return
    cv.set(x + side, y, ramp, 3)
    cv.set(x + 2 * side, y, ramp, 4 if side < 0 else 3)
    cv.set(x + 2 * side, y - 1, ramp, 4)
    cv.set(x + 3 * side, y - 1, ramp, 4 if side < 0 else 3)
    if size >= 3:
        cv.set(x + 3 * side, y - 2, ramp, 5 if side < 0 else 4)
        cv.set(x + 4 * side, y - 2, ramp, 4)


def grounded(cv, spread=2):
    """Поставить спрайт ровно на дёрн: самая нижняя непрозрачная строка = низ
    картинки (не висит и не тонет), и добавить у основания полупрозрачную тень
    1 px по обе стороны (spread px)."""
    if not cv.px:
        return cv
    low = max(y for _x, y in cv.px)
    dy = cv.h - 1 - low
    if dy:
        cv.px = {(x, y + dy): v for (x, y), v in cv.px.items()}
    y = cv.h - 1
    xs = [x for (x, yy) in cv.px if yy == y]
    for x in range(min(xs) - spread, max(xs) + spread + 1):
        if 0 <= x < cv.w and (x, y) not in cv.px:
            cv.set(x, y, "SHADOW", 0)
    return cv


# ---------------------------------------------------------------- трава

GRASS_TUFTS = [
    # (лезвия: (x, высота, наклон))
    [(4, 6, -2), (6, 9, -1), (8, 11, 0), (10, 8, 2), (12, 5, 3)],
    [(5, 7, -2), (7, 5, -1), (9, 8, 1), (11, 6, 2)],
    [(3, 5, -2), (5, 8, -1), (7, 12, 1), (9, 10, 0), (11, 7, 2), (13, 4, 2)],
    [(6, 6, -1), (8, 9, 1), (10, 5, 2)],
    [(2, 4, -1), (4, 6, -2), (6, 5, 0), (9, 7, 1), (11, 5, 1), (13, 4, 2)],
    [(5, 10, -3), (7, 13, -1), (9, 11, 2), (11, 8, 3)],
]


def grass_tuft(blades, sway=0):
    cv = Canvas(T, T)
    for bx, h, lean in blades:
        blade(cv, bx, h, lean + sway * (h / 10))
    return finish(cv, clean=False)


# ---------------------------------------------------------------- цветы

FLOWER_HEAD = [
    "..PP..",
    "..Pp..",
    "PPCcpp",
    "ppccqq",
    "..pq..",
    "..qq..",
]
CENTERS = {"FLOWER_RED": ("FLOWER_YELLOW", 3, 2), "FLOWER_YELLOW": ("PUMPKIN", 3, 2),
           "FLOWER_PURPLE": ("FLOWER_YELLOW", 4, 3), "FLOWER_WHITE": ("FLOWER_YELLOW", 3, 2)}


def flower(ramp, h=8, sway=0, seed=0):
    cv = Canvas(T, T)
    sx = 7
    pts = blade(cv, sx, h, sway, tip_bright=False, curve=1.5)
    leaf(cv, sx, 13, -1)
    leaf(cv, sx, 12, 1)
    hx, hy = pts[-1][0] - 2, pts[-1][1] - 5
    cr, ct, cd = CENTERS[ramp]
    legend = {"P": (ramp, 4), "p": (ramp, 3), "q": (ramp, 2), "C": (cr, ct), "c": (cr, cd)}
    cv.map(FLOWER_HEAD, legend, hx, hy)
    return finish(cv, clean=False)


# ---------------------------------------------------------------- грибы

MUSH_RED = [
    "....3344....",
    "..33554433..",
    ".3W5443W43..",
    "33WW4433322.",
    "3344332WW221",
    "2222222WW211",
    ".1111111111.",
    "....sSSs....",
    "....sSSs....",
    "....sSSd....",
    "...sSSSdd...",
]
MUSH_BROWN = [
    "...334443...",
    ".3344443332.",
    "334443333221",
    "322222222211",
    ".1111111111.",
    "....sSSs....",
    "....sSSd....",
    "...sSSSdd...",
]
MUSH_SMALL_RED = [
    ".3344.",
    "3W4432",
    "322W21",
    ".1111.",
    "..Ss..",
    "..Sd..",
]
MUSH_SMALL_BROWN = [
    ".3443.",
    "344332",
    "222221",
    ".1111.",
    "..Ss..",
    "..Sd..",
]


def mushroom(kind, big=True, cluster=False):
    cv = Canvas(T, T)
    cap = "MUSHROOM_RED" if kind == "red" else "MUSHROOM_BROWN"
    legend = {str(i): (cap, i) for i in range(1, 6)}
    legend.update({"W": ("MUSHROOM_STEM", 3), "s": ("MUSHROOM_STEM", 2), "S": ("MUSHROOM_STEM", 3),
                   "d": ("MUSHROOM_STEM", 1)})
    if not cluster:
        rows = MUSH_RED if kind == "red" else MUSH_BROWN
        cv.map(rows, legend, 2, T - len(rows))
    else:
        big_rows = MUSH_RED if kind == "red" else MUSH_BROWN
        small = MUSH_SMALL_RED if kind == "red" else MUSH_SMALL_BROWN
        cv.map(small, legend, 9, T - len(small))
        cv.map(big_rows, legend, 0, T - len(big_rows))
    return finish(cv, clean=False)


# ---------------------------------------------------------------- кусты

def bush(w, caps, seed, ramp="FOLIAGE_BUSH", puff=2.3):
    cv = Canvas(w, T)
    crown(cv, caps, ramp, seed, puff=puff, spacing=1.08, speckle=0.35, dark=0.04)
    cv.clean_orphans()
    dark_bottom(cv, band=2)
    cv.outline()
    return cv


def berries(cv, spots, ramp="FRUIT_RED"):
    """Ягоды 2×2 с бликом (как яблоки), тёмный край снизу-справа."""
    for x, y in spots:
        cv.set(x, y, ramp, 5)
        cv.set(x + 1, y, ramp, 3)
        cv.set(x, y + 1, ramp, 3)
        cv.set(x + 1, y + 1, ramp, 2)
    return cv


# ---------------------------------------------------------------- пни, саженцы

def stump(kind, seed, roots, cut_y=4):
    ramp = "BARK_PINE" if kind == "pine" else "BARK"
    cv = trunk_base(kind, seed, roots)
    (left, right), _ = EDGES[kind]["base"]
    left += T
    right += T
    for (x, y) in list(cv.px):
        if y < cut_y and left <= x <= right:
            cv.erase(x, y)
    # Срез: овал на верхних строках, годовые кольца.
    top = cut_y - 2
    rings = []
    for x in range(left, right + 1):
        cv.set(x, top, "WOOD_CUT", 0)
    for x in range(left + 1, right):
        cv.set(x, top + 1, "WOOD_CUT", 3)
        cv.set(x, top + 2, "WOOD_CUT", 2)
    mid = (left + right) // 2
    for x in range(mid - 2, mid + 2):
        cv.set(x, top + 1, "WOOD_CUT", 4 if x < mid else 3)
    for x in range(mid - 1, mid + 1):
        cv.set(x, top + 2, "WOOD_CUT", 1)
    cv.set(left, top + 1, "WOOD_CUT", 0)
    cv.set(right, top + 1, "WOOD_CUT", 0)
    cv.set(left, top + 2, "WOOD_CUT", 0)
    cv.set(right, top + 2, "WOOD_CUT", 0)
    # кромка коры под срезом
    for x in range(left + 1, right):
        cv.set(x, top + 3, ramp, 1)
    return cv


def sapling(kind, stage):
    """Саженец: стадия 1 — 16×16 росток, стадия 2 — 16×32 молодое деревце."""
    h = T if stage == 1 else 2 * T
    cv = Canvas(T, h)
    base = h - 1
    bark = "BARK_PINE" if kind == "pine" else "BARK"
    leaf_ramp = {"oak": "FOLIAGE_OAK", "pine": "FOLIAGE_PINE", "apple": "FOLIAGE_APPLE"}[kind]
    if kind == "pine":
        if stage == 1:
            rows = ["...5...", "..454..", ".44332.", "...3...", ".454322", "4443332", "...b..."]
            ox, oy = 4, base - len(rows) + 1
        else:
            rows = ["....5....", "...454...", "..44332..", "....4....", "..454322.", ".44443332",
                    "....43...", ".4544322.", "445443332", "4443333221", "....bB...", "....bB...",
                    "....bB...", "....bB..."]
            ox, oy = 3, base - len(rows) + 1
        legend = {str(i): (leaf_ramp, i) for i in range(1, 6)}
        legend.update({"b": (bark, 4), "B": (bark, 2)})
        cv.map(rows, legend, ox, oy)
        return finish(cv)
    # лиственные: стебель + листья или маленькая крона
    if stage == 1:
        for y in range(base - 6, base + 1):
            cv.set(7, y, bark, 3)
        leaf(cv, 7, base - 3, -1, leaf_ramp)
        leaf(cv, 7, base - 5, 1, leaf_ramp)
        cv.set(7, base - 7, leaf_ramp, 4)
        cv.set(8, base - 7, leaf_ramp, 3)
        cv.set(7, base - 8, leaf_ramp, 5)
        cv.set(6, base - 8, leaf_ramp, 4)
        return finish(cv, clean=False)
    for y in range(base - 14, base + 1):
        cv.set(7, y, bark, 4)
        cv.set(8, y, bark, 2)
    leaf(cv, 7, base - 6, -1, leaf_ramp)
    ty = base - 14
    caps = [(5, ty + 1, 5, 4.5, 0.4), (11, ty, 4.5, 4.5, 0.5), (8, ty - 3, 5.5, 4.5, 1.0)]
    crown(cv, caps, leaf_ramp, 5 if kind == "oak" else 9, puff=2.2, speckle=0.3)
    return finish(cv)


def main():
    os.makedirs(OUT, exist_ok=True)
    meta = {"note": "земля — нижняя строка картинки; спрайты шириной 32/48 ставятся по центру клетки "
                    "(для 48: клетка — x 16..31)", "items": {}}

    def save(cv, name, **kw):
        os.makedirs(os.path.dirname(f"{OUT}/{name}.png"), exist_ok=True)
        cv.image().save(f"{OUT}/{name}.png")
        meta["items"][name] = dict(size=[cv.w, cv.h], **kw)

    for i, b in enumerate(GRASS_TUFTS):
        for f, sway in enumerate((0, 1, -1)):
            save(grass_tuft(b, sway), f"small/grass_{i + 1}" + ("" if f == 0 else f"_sway{f}"))
    for name, ramp in (("red", "FLOWER_RED"), ("yellow", "FLOWER_YELLOW"), ("purple", "FLOWER_PURPLE"),
                       ("white", "FLOWER_WHITE")):
        hh = {"red": 8, "yellow": 7, "purple": 9, "white": 6}[name]
        for f, sway in enumerate((0, 1, -1)):
            save(grounded(flower(ramp, hh, sway)), f"small/flower_{name}" + ("" if f == 0 else f"_sway{f}"))
    save(grounded(mushroom("red")), "small/mushroom_red")
    save(grounded(mushroom("brown")), "small/mushroom_brown")
    save(grounded(mushroom("red", cluster=True)), "small/mushroom_red_group")
    save(grounded(mushroom("brown", cluster=True)), "small/mushroom_brown_group")

    save(grounded(bush(16, [(5, 11, 4.2, 3.6, 0.4), (10.8, 11, 4.2, 3.6, 0.5), (8, 8, 5, 4.2, 1.0)], 3)), "small/bush_small")
    save(grounded(bush(32, [(8, 10, 6, 5, 0.3), (23.5, 10, 6, 5, 0.35), (15, 8, 7, 6, 0.6), (10, 11, 6, 4.5, 1.0),
                   (21, 11, 6, 4.5, 0.9)], 5), 3), "small/bush_wide")
    empty = bush(16, [(5, 11, 5, 4.5, 0.4), (11, 11, 4.5, 4.5, 0.6), (8, 8, 5.5, 5, 1.0)], 17)
    save(grounded(empty), "small/berry_bush_empty")
    full = bush(16, [(5, 11, 5, 4.5, 0.4), (11, 11, 4.5, 4.5, 0.6), (8, 8, 5.5, 5, 1.0)], 17)
    berries(full, [(4, 6), (9, 4), (11, 8), (6, 10), (2, 9), (9, 11)])
    save(grounded(full), "small/berry_bush_full")

    save(stump("oak", 3, ROOTS_BIG), "trees/oak_stump", anchor_cell_x=16)
    save(stump("apple", 13, ROOTS_SMALL), "trees/apple_stump", anchor_cell_x=16)
    save(stump("pine", 21, ROOTS_SMALL), "trees/pine_stump", anchor_cell_x=16)
    for kind in ("oak", "pine", "apple"):
        for st in (1, 2):
            save(grounded(sapling(kind, st), 1), f"trees/{kind}_sapling_{st}")

    with open(f"{OUT}/small.json", "w") as f:
        json.dump(meta, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
