"""Посевы и урожай: пшеница, картофель, морковь, тыква, лён — по 4 стадии роста
на 16×16 (земля — нижняя строка, ставятся на верх грядки), иконки урожая и семян
16×16 (предмет по центру, контур тоном 0 рампы).

Стадии: 1 — всходы, 2 — молодое растение, 3 — почти созрело (бутоны/зелёные
колосья/завязь), 4 — созрело (золото, цветы, видимый плод).

Запуск: python3 tools/art/plants_crops.py  (из корня репозитория)
"""
import json
import math
import os

from plants_lib import Canvas, crown, quant, sphere_light
from plants_small import blade, leaf, finish

OUT = "assets/sprites/plants/crops"
ICONS = "assets/sprites/plants/icons"
T = 16
G = "PLANT_GRASS"


def blob(cv, cx, cy, rx, ry, ramp, bias=0.0, maxt=4, hl=True, levels=(0.18, 0.4, 0.62, 0.82)):
    """Круглое тело (плод, клубень): объём по сфере, свет сверху слева, блик 2 px."""
    pts = []
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            if nx * nx + ny * ny > 1:
                continue
            v = 0.5 + 0.5 * sphere_light(nx, ny) + bias
            cv.set(x, y, ramp, min(maxt, quant(v, levels)))
            pts.append((x, y))
    if hl:
        hx, hy = int(cx - rx * 0.45), int(cy - ry * 0.5)
        cv.set(hx, hy, ramp, 5)
        cv.set(hx + 1, hy, ramp, 5)
    return pts


# ---------------------------------------------------------------- пшеница

EAR = [".5.", "454", "454", "343", "343", ".3."]


def ear(cv, x, y, ramp, n=6, lean=0, bias=0):
    """Колос 3 px шириной: зёрна рядами, светлые слева. x — центр."""
    rows = EAR[:n] if n <= len(EAR) else EAR
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch != ".":
                cv.set(x - 1 + i, y + j, ramp, int(ch) + bias - (1 if i == 2 else 0))


def wheat(stage):
    cv = Canvas(T, T)
    if stage == 1:
        for bx, h, ln in ((4, 3, -1), (7, 4, 0), (10, 3, 1), (12, 2, 1)):
            blade(cv, bx, h, ln)
    elif stage == 2:
        for bx, h, ln in ((2, 6, -2), (5, 8, -1), (8, 9, 0), (10, 7, 1), (13, 6, 2)):
            blade(cv, bx, h, ln)
    elif stage == 3:
        for bx, h, ln in ((2, 10, -1), (6, 12, 0), (10, 11, 0), (13, 9, 1)):
            pts = blade(cv, bx, h, ln, tip_bright=False)
            tx, ty = pts[-1]
            ear(cv, tx, ty - 3, G, 5)
        for bx, h, ln in ((4, 6, -2), (8, 5, 2), (12, 5, 2)):
            blade(cv, bx, h, ln)
    else:
        for bx, h, ln in ((2, 10, -1), (6, 12, 0), (10, 11, 1), (13, 9, 1)):
            pts = blade(cv, bx, h, ln, ramp="WHEAT", tip_bright=False)
            tx, ty = pts[-1]
            ear(cv, tx, ty - 5, "WHEAT", 6)
        for bx, h, ln in ((4, 5, -2), (8, 4, 2), (12, 4, 2)):
            blade(cv, bx, h, ln, ramp="WHEAT")
    return finish(cv, clean=False)


# ---------------------------------------------------------------- картофель

def potato(stage):
    cv = Canvas(T, T)
    R = "FOLIAGE_BUSH"
    if stage == 1:
        for y in range(12, 16):
            cv.set(7, y, G, 3)
        leaf(cv, 7, 12, -1, G)
        leaf(cv, 7, 13, 1, G)
        return finish(cv, clean=False)
    if stage == 2:
        for y in range(11, 16):
            cv.set(7, y, G, 2)
        crown(cv, [(5, 11, 3.5, 3, 0.5), (10, 11, 3.5, 3, 0.6), (7.5, 9, 3.5, 3, 1.0)], R, 2, puff=2.0, speckle=0.2)
        return finish(cv)
    caps = [(4, 10, 4, 3.5, 0.4), (12, 10, 4, 3.5, 0.45), (8, 7, 5, 4, 0.8), (8, 11, 5, 3.5, 1.0)]
    for x in (6, 8, 10):
        for y in range(12, 16):
            cv.set(x, y, G, 2)
    crown(cv, caps, R, 4 if stage == 3 else 6, puff=2.2, speckle=0.3, dark=0.0 if stage == 3 else -0.05)
    if stage == 4:
        # цветы: белые 2×2 с жёлтой серединкой; клубень выглядывает из земли
        for x, y in ((4, 6), (9, 3), (12, 7)):
            cv.set(x, y, "FLOWER_PURPLE", 4)
            cv.set(x + 1, y, "FLOWER_PURPLE", 3)
            cv.set(x, y + 1, "FLOWER_YELLOW", 3)
            cv.set(x + 1, y + 1, "FLOWER_PURPLE", 2)
        blob(cv, 11.5, 15.5, 3, 2, "POTATO", hl=False)
    return finish(cv)


# ---------------------------------------------------------------- морковь

def frond(cv, x, h, lean, ramp=G):
    """Перистый лист моркови: стебель и листочки-ёлочки через строку."""
    pts = blade(cv, x, h, lean, ramp, tip_bright=False, curve=1.3)
    for j, (px, py) in enumerate(pts):
        if 2 <= j < len(pts) - 1 and j % 2 == 0:
            cv.set(px - 1, py - 1, ramp, 4)
            cv.set(px - 2, py - 1, ramp, 4)
            cv.set(px + 1, py - 1, ramp, 3)
            cv.set(px + 2, py - 1, ramp, 3)
    tx, ty = pts[-1]
    cv.set(tx, ty - 1, ramp, 5 if lean <= 0 else 4)
    return pts


def carrot(stage):
    cv = Canvas(T, T)
    if stage == 1:
        for bx, h, ln in ((6, 3, -1), (8, 4, 0), (10, 3, 1)):
            frond(cv, bx, h, ln)
    elif stage == 2:
        for bx, h, ln in ((5, 6, -2), (8, 8, 0), (10, 6, 2)):
            frond(cv, bx, h, ln)
    else:
        hh = 10 if stage == 3 else 12
        for bx, h, ln in ((4, hh - 3, -3), (7, hh, -1), (9, hh - 1, 1), (11, hh - 4, 3)):
            frond(cv, bx, h, ln)
        if stage == 4:
            # плечо корнеплода над землёй
            for x, t in ((6, 4), (7, 4), (8, 3), (9, 3), (10, 2)):
                cv.set(x, 14, "CARROT", t)
                cv.set(x, 15, "CARROT", t - 1)
            cv.set(7, 15, "CARROT", 2)
    return finish(cv, clean=False)


# ---------------------------------------------------------------- тыква

def pumpkin_leaf(cv, cx, cy, r=3.0, seed=0):
    """Широкий лист тыквы: круглый, с выемкой у черешка и тёмной жилкой."""
    blob(cv, cx, cy, r, r * 0.8, "FOLIAGE_BUSH", hl=False, bias=0.05)
    cv.erase(int(cx), int(cy - r * 0.8))
    for k in range(int(r * 0.7)):
        cv.set(int(cx), int(cy) + k, "FOLIAGE_BUSH", 2)
    cv.set(int(cx - r * 0.5), int(cy - r * 0.4), "FOLIAGE_BUSH", 5)


def pumpkin_body(cv, cx, cy, rx, ry, ramp="PUMPKIN", green=False):
    r = "FOLIAGE_APPLE" if green else ramp
    pts = blob(cv, cx, cy, rx, ry, r, maxt=4)
    # рёбра: тёмные дуги через треть ширины
    for k in (-1, 1):
        for y in range(int(cy - ry + 1), int(cy + ry)):
            ny = (y + 0.5 - cy) / ry
            x = int(round(cx + k * rx * 0.42 * math.sqrt(max(0, 1 - ny * ny)) - 0.5))
            if (x, y) in pts and abs(ny) < 0.85:
                t = cv.get(x, y)[1]
                cv.set(x, y, r, max(1, t - 1))
    return pts


def pumpkin(stage):
    cv = Canvas(T, T)
    if stage == 1:
        for y in range(12, 16):
            cv.set(7, y, G, 3)
        cv.map(["44.33", "4433 3".replace(" ", "2")], {"4": (G, 4), "3": (G, 3), "2": (G, 2)}, 5, 10)
        return finish(cv, clean=False)
    # плеть по земле
    for x in range(2, 14):
        cv.set(x, 15, G, 2 if x % 3 else 3)
    if stage == 2:
        pumpkin_leaf(cv, 5, 11, 3.6, 1)
        pumpkin_leaf(cv, 10.5, 12, 3.2, 2)
        cv.set(13, 9, "FLOWER_YELLOW", 3)
        cv.set(14, 9, "FLOWER_YELLOW", 2)
        cv.set(13, 8, "FLOWER_YELLOW", 4)
        return finish(cv)
    if stage == 3:
        pumpkin_leaf(cv, 4, 9, 3.6, 3)
        pumpkin_leaf(cv, 12, 8, 3.2, 4)
        pumpkin_body(cv, 9, 12.5, 4, 3, green=True)
        cv.set(9, 9, "BARK", 3)
        cv.set(9, 8, "BARK", 4)
        return finish(cv)
    pumpkin_leaf(cv, 3, 7, 3.0, 5)
    pumpkin_body(cv, 8.5, 10.5, 6.5, 4.8)
    for y in (4, 5):
        cv.set(8, y, "FOLIAGE_BUSH", 3)
        cv.set(9, y, "FOLIAGE_BUSH", 2)
    cv.set(10, 4, "FOLIAGE_BUSH", 3)
    return finish(cv)


# ---------------------------------------------------------------- лён

def flax(stage):
    """Лён: тонкие одиночные стебли с узкими листиками, на 4-й стадии —
    голубые цветки-крестики 3×3 с белёсой серединой."""
    cv = Canvas(T, T)
    if stage == 1:
        for bx, h, ln in ((5, 3, 0), (8, 4, 0), (11, 3, 0)):
            blade(cv, bx, h, ln)
        return finish(cv, clean=False)
    stems = ((3, 8, -1), (8, 10, 0), (12, 9, 1)) if stage == 2 else \
            ((2, 10, -1), (6, 12, 0), (10, 11, 0), (13, 9, 1))
    tops = []
    for bx, h, ln in stems:
        pts = blade(cv, bx, h, ln, tip_bright=False, curve=1.0)
        for j in (3, 6):
            if j < len(pts) - 2:
                px, py = pts[j]
                side = -1 if j == 3 else 1
                cv.set(px + side, py - 1, G, 4)
        tops.append(pts[-1])
    if stage == 3:
        for tx, ty in tops:
            cv.set(tx, ty - 1, G, 5)
            cv.set(tx + 1, ty - 1, G, 4)
            cv.set(tx, ty - 2, G, 4)
            cv.set(tx + 1, ty - 2, G, 3)
    elif stage == 4:
        for tx, ty in tops:
            cx, cy = tx, ty - 2
            for dx, dy, t in ((0, -1, 3), (-1, 0, 3), (1, 0, 2), (0, 1, 2), (0, 0, 4),
                              (-1, -1, 3), (1, 1, 1), (0, -2, 3), (-2, 0, 3), (2, 0, 2)):
                cv.set(cx + dx, cy + dy, "FLAX_BLUE", t)
    return finish(cv, clean=False)


# ---------------------------------------------------------------- иконки

def icon_apple():
    cv = Canvas(T, T)
    blob(cv, 8, 9.5, 5.5, 5, "FRUIT_RED", maxt=3, bias=0.08)
    cv.set(8, 5, "FRUIT_RED", 1)      # ямка у черешка
    cv.set(8, 4, "BARK", 3)
    cv.set(8, 3, "BARK", 4)
    for x, y, t in ((9, 3, 4), (10, 3, 4), (10, 2, 5), (11, 2, 4), (11, 3, 3)):
        cv.set(x, y, G, t)
    return finish(cv, clean=False)


def icon_berries():
    cv = Canvas(T, T)
    for x, y, t in ((8, 4, 3), (9, 3, 4), (10, 3, 4), (10, 2, 5), (7, 3, 3), (6, 3, 4), (6, 2, 4)):
        cv.set(x, y, G, t)
    cv.outline()
    # каждая ягода со своим контуром, чтобы грозди читались по отдельности
    for cx, cy in ((8, 7.2), (4.6, 10.8), (11.4, 10.8)):
        b = Canvas(T, T)
        blob(b, cx, cy, 2.6, 2.6, "FRUIT_RED", hl=False, maxt=3)
        b.set(int(cx) - 1, int(cy) - 1, "FRUIT_RED", 5)
        b.outline()
        cv.paste(b, 0, 0)
    return cv


def icon_potato():
    cv = Canvas(T, T)
    blob(cv, 8, 8.5, 6, 4.5, "POTATO")
    for x, y in ((5, 9), (10, 7), (9, 11)):
        cv.set(x, y, "POTATO", 1)
        cv.set(x + 1, y, "POTATO", 2)
    return finish(cv, clean=False)


def icon_carrot():
    cv = Canvas(T, T)
    # корнеплод по диагонали: широкий верх справа сверху, кончик слева снизу
    for i in range(11):
        f = i / 10
        w = 3.2 * (1 - f) + 0.6
        cx, cy = 10 - i * 0.75, 5 + i * 0.85
        for dy in range(-3, 4):
            for dx in range(-3, 4):
                d = (dx - dy) * 0.7
                if abs(d) <= w / 1.2 and abs(dx + dy) <= 1:
                    t = 4 if d < -w * 0.3 else (3 if d < w * 0.3 else 2)
                    cv.set(int(round(cx + dx)), int(round(cy + dy)), "CARROT", t)
    for x, y in ((8, 8), (6, 10)):
        cv.set(x, y, "CARROT", 1)
        cv.set(x + 1, y, "CARROT", 1)
    for x, y, t in ((11, 3, 3), (12, 2, 4), (13, 1, 5), (12, 4, 3), (13, 4, 4), (14, 3, 4), (10, 2, 4), (10, 1, 5)):
        cv.set(x, y, G, t)
    return finish(cv, clean=False)


def icon_pumpkin():
    cv = Canvas(T, T)
    pumpkin_body(cv, 8, 9.5, 6.5, 5)
    cv.set(8, 4, "FOLIAGE_BUSH", 3)
    cv.set(8, 3, "FOLIAGE_BUSH", 4)
    cv.set(9, 3, "FOLIAGE_BUSH", 3)
    return finish(cv, clean=False)


def icon_wheat():
    cv = Canvas(T, T)
    for bx, ln in ((5, -3), (8, 0), (11, 3)):
        pts = []
        for j in range(9):
            x = 8 + int(round((bx - 8) * j / 8))
            y = 14 - j
            cv.set(x, y, "WHEAT", 3)
            pts.append((x, y))
        tx, ty = pts[-1]
        ear(cv, tx, ty - 5, "WHEAT", 6)
    for x in range(6, 11):
        cv.set(x, 11, "BARK", 4 if x < 8 else 3)
    return finish(cv, clean=False)


def icon_flax():
    cv = Canvas(T, T)
    # пучок льняного волокна, перевязанный посередине
    for x in range(5, 11):
        for y in range(2, 15):
            spread = abs(y - 8) // 3
            if 5 - spread <= x <= 10 + spread:
                t = 4 if (x + y // 3) % 3 == 0 else 3
                if x >= 9 + spread:
                    t = 2
                cv.set(x, y, "WHEAT", t)
    for y in range(2, 15):
        spread = abs(y - 8) // 3
        for x in (4 - spread, 11 + spread):
            if abs(y - 8) > 2:
                cv.set(x, y, "WHEAT", 3 if x < 8 else 2)
    for x in range(4, 12):
        cv.set(x, 8, "FLAX_BLUE", 3 if x < 8 else 2)
        cv.set(x, 9, "FLAX_BLUE", 2 if x < 8 else 1)
    return finish(cv, clean=False)


SEED_BAG = [
    "....kk.k....",
    "...k44k4k...",
    "....3443....",
    "....bBBb....",
    "...244432...",
    "..24444432..",
    ".2444444321.",
    ".2444443321.",
    ".2444443321.",
    ".2344433221.",
    "..22333221..",
    "...111111...",
]
PINECONE = [
    "...43...",
    "..4342..",
    ".432432.",
    ".342321.",
    "43243221",
    "34232121",
    ".432421.",
    ".342321.",
    "..4321..",
    "...21...",
]


def icon_seeds(kind):
    """Семена — мешочек с меткой культуры; жёлудь и шишка — сами по себе."""
    cv = Canvas(T, T)
    if kind in ("wheat", "pumpkin", "flax"):
        lg = {str(i): ("POTATO", i) for i in range(1, 5)}
        lg.update({"k": ("POTATO", 3), "b": ("BARK", 2), "B": ("BARK", 4)})
        cv.map(SEED_BAG, lg, 2, 2)
        if kind == "wheat":
            for x, y, t in ((7, 8, 5), (8, 8, 4), (7, 9, 4), (8, 9, 3), (7, 10, 5), (8, 10, 4), (7, 11, 3), (8, 11, 2)):
                cv.set(x, y, "WHEAT", t)
        elif kind == "pumpkin":
            blob(cv, 7.8, 10, 2.2, 1.8, "PUMPKIN", hl=False)
            cv.set(7, 9, "PUMPKIN", 5)
        else:
            for dx, dy, t in ((0, -1, 3), (-1, 0, 3), (1, 0, 2), (0, 1, 2), (0, 0, 4), (-1, -1, 3), (1, 1, 1)):
                cv.set(8 + dx, 10 + dy, "FLAX_BLUE", t)
        return finish(cv, clean=False)
    if kind == "acorn":
        blob(cv, 8, 9.5, 3.8, 4.2, "WHEAT", maxt=4)
        for x in range(4, 13):
            for y in (5, 6):
                cv.set(x, y, "BARK", 4 if (x + y) % 2 else 3)
        for x in range(5, 12):
            cv.set(x, 7, "BARK", 2)
        cv.set(8, 4, "BARK", 3)
        cv.set(8, 3, "BARK", 3)
    elif kind == "pinecone":
        cv.map(PINECONE, {str(i): ("BARK_PINE", i) for i in range(1, 5)}, 4, 3)
        cv.set(7, 13, "BARK_PINE", 2)
        cv.set(7, 14, "BARK_PINE", 2)
    return finish(cv, clean=False)


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(ICONS, exist_ok=True)
    meta = {"note": "стадии 1–4, земля — нижняя строка; иконки 16×16", "crops": {}, "icons": []}
    for name, fn in (("wheat", wheat), ("potato", potato), ("carrot", carrot), ("pumpkin", pumpkin),
                     ("flax", flax)):
        files = []
        for st in (1, 2, 3, 4):
            f = f"{name}_{st}.png"
            fn(st).image().save(f"{OUT}/{f}")
            files.append(f)
        meta["crops"][name] = files
    icons = {"apple": icon_apple, "berries": icon_berries, "potato": icon_potato, "carrot": icon_carrot,
             "pumpkin": icon_pumpkin, "wheat": icon_wheat, "flax_fiber": icon_flax}
    for k, fn in icons.items():
        fn().image().save(f"{ICONS}/{k}.png")
        meta["icons"].append(f"{k}.png")
    for k in ("wheat", "pumpkin", "flax", "acorn", "pinecone"):
        n = f"seeds_{k}" if k in ("wheat", "pumpkin", "flax") else k
        icon_seeds(k).image().save(f"{ICONS}/{n}.png")
        meta["icons"].append(f"{n}.png")
    with open(f"{OUT}/crops.json", "w") as f:
        json.dump(meta, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
