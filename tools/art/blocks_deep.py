"""Блоки глубин Worldbound: глубинный камень, стена глубин, коренная порода, застывшая лава,
кристальная руда и её свечение.

Запуск из корня репозитория:  python3 tools/art/blocks_deep_all.py

Выход: assets/sprites/blocks/deep/
  deepstone.png, bedrock.png, cooled_lava.png   1024×752 — раскладка блоков v2:
      столбец = (x mod 8) + 8·(y mod 8), строка = lookup[маска] (blob47.json, биты N1 NE2 E4 SE8
      S16 SW32 W64 NW128, бит = сосед твёрдый). Грани и контур только со стороны воздуха.
  cave_wall_deep.png  1024×752 — стена глубин, та же раскладка, маска = твёрдые соседи (тень).
  crystal_ore.png     48×16 — оверлей кристаллов, столбец = вариант 0..2, рисуется поверх deepstone.
  crystal_ore_blocks.png 48×16 — то же на глубинном камне (для иконок).
  crystal_glow.png    96×32 — свечение: на вариант кадр 32×32, клетка блока в его центре
      (смещение −8, −8). Сами кристаллы непрозрачны, ореол полупрозрачный. Рисовать без
      освещения (unshaded) поверх блоков — в темноте кристаллы остаются яркими.
  deep.json           описание файлов, свет, кандидаты в enum.
"""
import json
import math
import os
import random

import numpy as np
from PIL import Image

from blocks_deep_core import (BLOB47, LOOKUP, P, T, F, Field, big_atlas, clean_field, darts,
                              jitter_grid, periodic_noise, tile_from_field, voronoi, wall_tile)
from blocks_deep_palette import RAMPS, rgba

OUT = "assets/sprites/blocks/deep"


# --- поля -----------------------------------------------------------------------

def _cracks(r, f, n, tone, length=(5, 12)):
    """Тонкие трещины внутри плит: ломаная 4-связная линия тона tone."""
    for _ in range(n):
        x, y = r.uniform(0, F), r.uniform(0, F)
        ang = r.uniform(0, math.pi)
        for _ in range(r.randint(*length)):
            ang += r.uniform(-0.6, 0.6)
            nx, ny = x + math.cos(ang), y + math.sin(ang)
            for qx, qy in ((int(nx), int(y)), (int(nx), int(ny))):
                f.t[qy % F, qx % F] = min(f.t[qy % F, qx % F], tone)
            x, y = nx, ny


def deepstone_field():
    """Крупные плиты 8–16 px с трещинами, холодный сине-фиолетовый, темнее STONE."""
    r = random.Random(1207)
    f = Field("DEEPSTONE")
    pts = darts(r, 9.0, 17.0)
    scale = [(r.uniform(0.7, 1.35), r.uniform(0.8, 1.25)) for _ in pts]
    near, e, ox, oy, k = voronoi([(x, y) for x, y, _ in pts], scale, cheb=0.45)
    tone = np.array([r.uniform(-0.5, 0.4) for _ in range(k)])
    big = periodic_noise(r, amp=0.4)
    ln = np.sqrt(ox ** 2 + oy ** 2) + 1e-6
    lit = (-ox - oy) / ln / math.sqrt(2)
    t = 3.1 + tone[near] + big
    edge = e < 2.4
    t = np.where(edge & (lit > 0.3), t + 1.0, t)
    t = np.where(edge & (lit < -0.3), t - 0.9, t)
    t = np.where(~edge, t + lit * 0.3, t)
    t = np.where(e < 1.1, 1.3, t)
    t = np.where(e < 0.5, 0.6, t)
    f.t = t
    _cracks(r, f, 22, 1.4)
    for _ in range(30):  # поры
        x, y = r.randrange(F), r.randrange(F)
        if f.t[y, x] > 2.6 and f.t[y, (x + 1) % F] > 2.6:
            f.t[y, x] = f.t[y, (x + 1) % F] = f.t[y, x] - 1.0
    return f


def deep_wall_field():
    """Стена глубин: крупный тёмный щебень, редкие отсветы кристаллической пыли."""
    r = random.Random(1208)
    f = Field("DEEP_WALL")
    pts = darts(r, 4.0, 8.0)
    near, e, ox, oy, k = voronoi([(x, y) for x, y, _ in pts], cheb=0.3)
    tone = np.array([r.uniform(-0.55, 0.55) for _ in range(k)])
    big = periodic_noise(r, amp=0.55)
    t = 2.7 + tone[near] + big
    t = np.where(oy < -1.5, t + 0.6, t)
    t = np.where(oy > 1.5, t - 0.45, t)
    t = np.where(e < 0.9, 1.2 + big * 0.3, t)
    f.t = np.clip(t, 1.0, 4.4)
    # кристаллическая пыль: пары пикселей CRYSTAL[2] на светлых камнях
    cr = RID_CRYSTAL
    for _ in range(26):
        x, y = r.randrange(F), r.randrange(F)
        if f.t[y, x] > 3.0:
            for qx, qy in ((x, y), ((x + 1) % F, y)) if r.random() < 0.5 else ((x, y), (x, (y + 1) % F)):
                f.ramp[qy, qx] = cr
                f.t[qy, qx] = 2.0
    return f


def bedrock_field():
    """Коренная порода: грубые угловатые глыбы, почти чёрная, редкие острые блики."""
    r = random.Random(1209)
    f = Field("BEDROCK")
    near, e, ox, oy, k = voronoi(jitter_grid(r, 13), cheb=0.7)
    tone = np.array([r.uniform(-0.7, 0.7) for _ in range(k)])
    big = periodic_noise(r, amp=0.5, fmax=6)
    ln = np.sqrt(ox ** 2 + oy ** 2) + 1e-6
    lit = (-ox - oy) / ln / math.sqrt(2)
    t = 2.4 + tone[near] + big
    edge = e < 1.8
    t = np.where(edge & (lit > 0.45), t + 1.4, t)
    t = np.where(edge & (lit < -0.2), t - 0.8, t)
    t = np.where(e < 0.9, 0.7, t)
    f.t = t
    _cracks(r, f, 40, 0.8, (3, 8))
    for _ in range(90):  # выбоины
        x, y = r.randrange(F), r.randrange(F)
        f.t[y, x] = f.t[y, (x + 1) % F] = 1.0
        f.t[(y + 1) % F, x] = 1.2
    f.lo[f.ramp[0, 0]] = 1
    return f


def cooled_lava_field():
    """Застывшая лава (обсидиан): острые стеклянные осколки с бликом, тёмно-багровые жилки."""
    r = random.Random(1210)
    f = Field("COOLED_LAVA")
    pts = darts(r, 7.0, 15.0)
    near, e, ox, oy, k = voronoi([(x, y) for x, y, _ in pts], cheb=0.85)
    ang = np.array([r.uniform(0.3, 1.2) for _ in range(k)])
    base = np.array([r.uniform(-0.5, 0.5) for _ in range(k)])
    g = (-ox * np.cos(ang[near]) - oy * np.sin(ang[near]))  # градиент блеска по осколку
    t = 2.6 + base[near] + np.clip(g / 6.0, -1.0, 1.4)
    edge = e < 1.6
    lit = (-ox - oy) > 0
    t = np.where(edge & lit, t + 1.7, t)
    t = np.where(e < 0.8, 0.6, t)
    f.t = t
    # блики-полосы: короткие диагональные штрихи тона 6
    for _ in range(14):
        x, y = r.randrange(F), r.randrange(F)
        if f.t[y, x] > 2.6:
            for i in range(r.randint(2, 4)):
                f.t[(y + i) % F, (x - i) % F] = 6.0
    # багровые жилки (лава внутри)
    lava = RID_LAVA
    for _ in range(6):
        x, y = r.uniform(0, F), r.uniform(0, F)
        a = r.uniform(0, math.pi)
        for i in range(r.randint(4, 9)):
            a += r.uniform(-0.5, 0.5)
            x, y = x + math.cos(a), y + math.sin(a)
            qx, qy = int(x) % F, int(y) % F
            if f.t[qy, qx] < 3.5:
                f.ramp[qy, qx] = lava
                f.t[qy, qx] = 1.6 if i % 3 else 2.2
    return f


from blocks_deep_core import RID  # noqa: E402

RID_CRYSTAL = RID["CRYSTAL"]
RID_LAVA = RID["LAVA"]


def fields():
    fs = {"deepstone": deepstone_field(), "cave_wall_deep": deep_wall_field(),
          "bedrock": bedrock_field(), "cooled_lava": cooled_lava_field()}
    for key, f in fs.items():
        if key == "cooled_lava":
            continue  # одиночные блики обсидиана намеренные
        for _ in range(4):
            if clean_field(f) == 0:
                break
    return fs


# --- кристаллы ------------------------------------------------------------------

def crystal_pixels(cx, base, h, w, lean):
    """Призма кристалла: от основания (cx, base) вверх на h, полуширина w, наклон lean px на h.

    Роли тонов CRYSTAL: левая грань светлая (бирюза), правая тень (фиолетовый),
    ребро посередине, острие с белым бликом. Возвращает {(x, y): тон}."""
    px = {}
    tip = max(2, int(round(w * 1.2)))
    for i in range(h):
        y = base - i
        c = cx + lean * i / max(1, h - 1)
        hw = w if i < h - tip else w * (h - 1 - i) / tip
        x0, x1 = int(math.floor(c - hw + 0.5)), int(math.floor(c + hw + 0.5))
        if x1 < x0:
            x1 = x0
        mid = int(math.floor(c + 0.5))
        for x in range(x0, x1 + 1):
            if x < mid:
                tone = 5 if x > x0 else 4
            elif x == mid:
                tone = 6 if i >= h - tip - 1 else 5 if i > h // 3 else 4
            else:
                tone = 3 if x < x1 else 2
            if i == 0:
                tone = max(1, tone - 2)
            elif i == 1 and tone > 2:
                tone -= 1
            px[(x, y)] = tone
    # блик на острие
    top = max(px, key=lambda p: (-p[1], p[0]))
    px[top] = 6
    return px


CRYSTAL_LAYOUTS = [
    # (cx, основание, высота, полуширина, наклон)
    [(3, 14, 8, 1.5, -3), (12, 14, 8, 1.4, 3), (8, 14, 14, 2.6, 1)],
    [(4, 14, 12, 2.0, -3), (11, 14, 13, 2.2, 3), (8, 14, 6, 1.3, 0)],
    [(3, 14, 6, 1.3, -2), (7, 14, 11, 2.2, -2), (12, 14, 14, 2.0, 2)],
]


def crystal_overlay(v):
    body = {}
    for cx, base, h, w, lean in CRYSTAL_LAYOUTS[v]:
        for p, tone in crystal_pixels(cx, base, h, w, lean).items():
            if 0 <= p[0] < T and 0 <= p[1] < T:
                body[p] = max(body.get(p, 0), tone) if p in body else tone
    # тёмная порода у основания: 1–2 ряда «щётки»
    R = RAMPS["CRYSTAL"]
    img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    px = img.load()
    for (x, y) in body:
        for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + ax, y + ay)
            if q not in body and 0 <= q[0] < T and 0 <= q[1] < T:
                px[q] = rgba(R[0])
    for (x, y), tone in body.items():
        px[x, y] = rgba(R[tone])
    return img


def crystal_glow(ov):
    """Кадр 32×32: ореол бирюзово-фиолетовый (альфа по расстоянию) + сами кристаллы."""
    a = np.array(ov)
    solid = a[:, :, 3] > 0
    ys, xs = np.where(solid)
    G = 32
    yy, xx = np.mgrid[0:G, 0:G]
    d = np.full((G, G), 99.0)
    for y, x in zip(ys, xs):
        d = np.minimum(d, np.hypot(xx - (x + 8), yy - (y + 8)))
    alpha = np.clip(150 * np.exp(-d / 3.2), 0, 255)
    # цвет: ближе к кристаллу — бирюза, дальше — фиолетовый
    c_in = np.array([79, 228, 242], float)
    c_out = np.array([133, 70, 238], float)
    k = np.clip(d / 6.0, 0, 1)[..., None]
    col = c_in * (1 - k) + c_out * k
    out = np.zeros((G, G, 4), np.uint8)
    out[..., :3] = col.astype(np.uint8)
    out[..., 3] = (alpha // 8 * 8).astype(np.uint8)  # ступени альфы — без «шума»
    out[d > 9.5, 3] = 0
    im = Image.fromarray(out, "RGBA")
    im.alpha_composite(ov, (8, 8))
    return im


# --- сборка ---------------------------------------------------------------------

def build(out=OUT):
    os.makedirs(out, exist_ok=True)
    fs = fields()
    for key in ("deepstone", "bedrock", "cooled_lava"):
        big_atlas(fs[key], tile_from_field).save(f"{out}/{key}.png")
    big_atlas(fs["cave_wall_deep"], wall_tile).save(f"{out}/cave_wall_deep.png")
    ov = Image.new("RGBA", (3 * T, T))
    full = Image.new("RGBA", (3 * T, T))
    glow = Image.new("RGBA", (3 * 32, 32))
    for v in range(3):
        o = crystal_overlay(v)
        ov.alpha_composite(o, (v * T, 0))
        base = tile_from_field(fs["deepstone"], (v * 5 + 3) % (P * P), 255)
        base.alpha_composite(o)
        full.alpha_composite(base, (v * T, 0))
        glow.alpha_composite(crystal_glow(o), (v * 32, 0))
    ov.save(f"{out}/crystal_ore.png")
    full.save(f"{out}/crystal_ore_blocks.png")
    glow.save(f"{out}/crystal_glow.png")
    meta = {
        "tile": T,
        "atlas_layout": "столбец = (x % 8) + 8 * (y % 8); строка = lookup[маска] (blob47.json); "
                        "бит маски = сосед твёрдый: N1 NE2 E4 SE8 S16 SW32 W64 NW128",
        "lookup": LOOKUP,
        "order": BLOB47,
        "blocks": {
            "deepstone": {"file": "deepstone.png", "size": [1024, 752], "id": "DEEPSTONE (12)"},
            "bedrock": {"file": "bedrock.png", "size": [1024, 752], "id": "BEDROCK (8)"},
            "cave_wall_deep": {"file": "cave_wall_deep.png", "size": [1024, 752],
                               "note": "фон глубин; маска = твёрдые соседи спереди, от них тень"},
            "cooled_lava": {"file": "cooled_lava.png", "size": [1024, 752],
                            "id": "кандидат COOLED_LAVA (номера ещё нет)",
                            "note": "появляется там, где лава встречает воду"},
        },
        "crystal_ore": {
            "id": "CRYSTAL_ORE (13)", "overlay": "crystal_ore.png", "variants": 3,
            "layout": "столбец = вариант (хеш клетки % 3), рисуется поверх тайла deepstone",
            "icons": "crystal_ore_blocks.png",
            "glow": {"file": "crystal_glow.png", "frame": [32, 32], "offset": [-8, -8],
                     "draw": "unshaded поверх блоков (CanvasItemMaterial.light_mode = UNSHADED)"},
            "light": {"color": "#7a7cff", "energy": 0.8, "radius_px": 56,
                      "note": "PointLight2D в центре клетки; цвет между бирюзой и фиолетом"},
        },
        "enum_candidates": ["COOLED_LAVA — застывшая лава, следующий свободный номер после 18"],
    }
    with open(f"{out}/deep.json", "w", encoding="utf-8") as fp:
        json.dump(meta, fp, ensure_ascii=False, indent=1)
    return fs


if __name__ == "__main__":
    build()
    print("ok:", sorted(os.listdir(OUT)))
