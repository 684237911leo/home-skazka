"""Жидкости Worldbound: вода и лава (отдельный слой, не блоки; логика — тред 1-17).

Запуск из корня репозитория:  python3 tools/art/blocks_deep_all.py

Выход: assets/sprites/liquids/
  water.png, lava.png   576×128 — 36 столбцов × 8 строк по 16×16:
      строка = кадр волны 0..7;
      столбец = (уровень − 1)·4 + (x mod 4) для уровней 1..8 (восьмые доли клетки, поверхность
      сверху с волной); столбцы 32..35 = (x mod 4) — «тело»: клетка полна и над ней тоже жидкость.
      Волна бесшовна по x с периодом 4 клетки и по кадрам с периодом 8.
  water_fall.png, lava_fall.png  64×16 — падающая струя, столбец = кадр 0..3, бесшовна по вертикали.
  lava_light.png        64×64 — маска света лавы (белый, альфа плавно спадает), для PointLight2D.
  liquids.json          уровни, кадры, fps, прозрачность, цвет света, порядок слоёв.

Стык с блоком без щели: тайл жидкости заполняет клетку на всю ширину 16 px, а слой жидкости
рисуется ПОД слоем блоков (над стеной пещеры) — скруглённые углы блоков открывают жидкость,
а не пустоту.
"""
import json
import math
import os

import numpy as np
from PIL import Image

from blocks_deep_palette import RAMPS, hex_rgb

T = 16
FR = 8      # кадров волны
PER = 4     # период по x в клетках
W = PER * T  # 64 px
OUT = "assets/sprites/liquids"


def _surf(X, f, kind):
    """Высота поверхности (смещение в px, + вниз) для мировой x и кадра."""
    if kind == "water":
        v = 0.9 * math.sin(2 * math.pi * (2 * X / W - f / FR)) + 0.5 * math.sin(2 * math.pi * (3 * X / W + 2 * f / FR) + 1.3)
    else:
        v = 0.7 * math.sin(2 * math.pi * (X / W - f / FR)) + 0.35 * math.sin(2 * math.pi * (2 * X / W + f / FR) + 2.1)
    return int(round(v))


def _glints(kind):
    """Блики в теле: короткие штрихи (x, y, длина) в области 64×16, бесшовно."""
    rng = np.random.RandomState(17 if kind == "water" else 29)
    out = []
    for _ in range(9 if kind == "water" else 7):
        out.append((int(rng.randint(0, W)), int(rng.randint(1, T - 1)), int(rng.randint(2, 5))))
    return out


# --- вода ---------------------------------------------------------------------------

WATER_A = {"foam": 240, "crest": 215, "band": 190, "body": 170, "glint": 200}


def water_frame(level, xm, f, body=False):
    R = [hex_rgb(h) for h in RAMPS["WATER"]]
    a = np.zeros((T, T, 4), np.uint8)
    top0 = T - level * 2
    for x in range(T):
        X = xm * T + x
        top = 0 if body else max(0, min(T - 1, top0 + _surf(X, f, "water")))
        for y in range(top, T):
            d = y - top
            if body:
                tone, al = 3, WATER_A["body"]
            elif d == 0:
                tone, al = 6, WATER_A["foam"]
            elif d == 1:
                tone, al = 5, WATER_A["crest"]
            elif d <= 3:
                tone, al = 4, WATER_A["band"]
            else:
                tone, al = 3, WATER_A["body"]
            # тень у дна клетки уровня 1–2 не нужна: вода однородна, глубину даёт слой тела
            a[y, x] = R[tone] + (al,)
        # пена: разрыв гребня — точки тона 5 через 6 px, движутся с волной
        if not body and (X + f * 2) % 11 == 0 and top + 1 < T:
            a[top, x] = R[5] + (WATER_A["crest"],)
    # блики дрейфуют вправо на 8 px за кадр (период 64 = 8 кадров)
    for gx, gy, ln in _glints("water"):
        for i in range(ln):
            X = (gx + i + f * 8) % W
            if X // T != xm:
                continue
            x = X % T
            if a[gy, x, 3] and (body or gy > T - level * 2 + 4):
                a[gy, x] = R[4] + (WATER_A["glint"],)
    return Image.fromarray(a, "RGBA")


def water_fall(f):
    R = [hex_rgb(h) for h in RAMPS["WATER"]]
    a = np.zeros((T, T, 4), np.uint8)
    for y in range(T):
        for x in range(2, 14):
            yy = (y - f * 4) % T
            if x in (2, 13):
                tone, al = 5, 220
            elif x in (3, 12):
                tone, al = 4, 200
            else:
                stripe = (x * 5 + (yy // 4) * 3) % 7
                tone = 5 if stripe == 0 else (4 if stripe in (1, 4) else 3)
                al = 205 if tone == 5 else 185
            a[y, x] = R[tone] + (al,)
    return Image.fromarray(a, "RGBA")


# --- лава ---------------------------------------------------------------------------

BUBBLES = [  # (x в периоде 64, фаза в кадрах)
    (9, 0), (30, 3), (51, 5),
]
CRUST_PLATES = [  # (x0, ширина) — плиты шлака на поверхности
    (2, 5), (19, 7), (40, 4), (55, 6),
]


def _lava_cells():
    """Тело лавы: клетки-ячейки с яркими жилками, яркость пульсирует по фазе ячейки."""
    rng = np.random.RandomState(41)
    pts = [(rng.uniform(0, W), rng.uniform(0, T)) for _ in range(14)]
    ph = [rng.randint(0, FR) for _ in pts]
    yy, xx = np.mgrid[0:T, 0:W] + 0.5
    ds = []
    for px, py in pts:
        dx = (xx - px + W / 2) % W - W / 2
        dy = (yy - py + T / 2) % T - T / 2
        ds.append(np.sqrt(dx * dx + dy * dy * 1.6))
    ds = np.array(ds)
    o = np.argsort(ds, axis=0)
    d1 = np.take_along_axis(ds, o[0:1], 0)[0]
    d2 = np.take_along_axis(ds, o[1:2], 0)[0]
    return o[0], d2 - d1, ph


_CELLS = None


def lava_frame(level, xm, f, body=False):
    global _CELLS
    if _CELLS is None:
        _CELLS = _lava_cells()
    near, e, ph = _CELLS
    L = [hex_rgb(h) for h in RAMPS["LAVA"]]
    C = [hex_rgb(h) for h in RAMPS["CRUST"]]
    a = np.zeros((T, T, 4), np.uint8)
    top0 = T - level * 2
    for x in range(T):
        X = xm * T + x
        top = 0 if body else max(0, min(T - 1, top0 + _surf(X, f, "lava")))
        crust = (not body) and any(x0 <= X < x0 + w for x0, w in CRUST_PLATES)
        for y in range(top, T):
            d = y - top
            puls = math.cos(2 * math.pi * (f - ph[near[y, X]]) / FR)
            if e[y, X] < 1.2:
                tone = 6 if puls > 0.3 else 5          # светящиеся жилки
            else:
                tone = 3 if puls < -0.4 else 4         # тело ячейки
            col = L[tone]
            if not body:
                if d == 0:
                    col = C[3] if crust else L[7]
                elif d == 1:
                    col = C[1] if crust else L[6]
                elif d == 2:
                    col = C[2] if crust and X % 3 == 0 else L[5]
            a[y, x] = col + (255,)
    # пузыри: растут 3 кадра, лопаются брызгами
    if not body:
        for bx, p in BUBBLES:
            k = (f - p) % FR
            if bx // T != xm or k > 4:
                continue
            x = bx % T
            top = max(0, min(T - 1, top0 + _surf(bx, f, "lava")))
            shape = {0: [(0, 0)], 1: [(0, -1), (-1, 0), (1, 0)], 2: [(0, -2), (-1, -1), (1, -1), (-1, 0), (1, 0)],
                     3: [(-1, -2), (1, -2), (0, -1)], 4: [(-2, -3), (2, -3)]}[k]
            for dx, dy in shape:
                qx, qy = x + dx, top + dy
                if 0 <= qx < T and 0 <= qy < T:
                    a[qy, qx] = (L[7] if k < 3 else L[6]) + (255,)
            if k == 2 and 0 <= top - 1 < T:
                a[top - 1, x] = L[5] + (255,)  # тёмная середина купола
    return Image.fromarray(a, "RGBA")


def lava_fall(f):
    L = [hex_rgb(h) for h in RAMPS["LAVA"]]
    a = np.zeros((T, T, 4), np.uint8)
    for y in range(T):
        for x in range(2, 14):
            yy = (y - f * 4) % T
            if x in (2, 13):
                tone = 3
            elif x in (3, 12):
                tone = 4
            else:
                s = (x * 3 + (yy // 4) * 5) % 6
                tone = 7 if s == 0 else (6 if s in (1, 3) else 5)
            a[y, x] = L[tone] + (255,)
    return Image.fromarray(a, "RGBA")


def lava_light():
    S = 64
    yy, xx = np.mgrid[0:S, 0:S] + 0.5
    d = np.hypot(xx - S / 2, yy - S / 2) / (S / 2)
    al = np.clip(1 - d, 0, 1) ** 1.6 * 255
    a = np.zeros((S, S, 4), np.uint8)
    a[..., :3] = 255
    a[..., 3] = al.astype(np.uint8)
    return Image.fromarray(a, "RGBA")


# --- сборка -------------------------------------------------------------------------

def sheet(fn):
    img = Image.new("RGBA", ((8 * PER + PER) * T, FR * T), (0, 0, 0, 0))
    for f in range(FR):
        for lv in range(1, 9):
            for xm in range(PER):
                img.alpha_composite(fn(lv, xm, f), (((lv - 1) * PER + xm) * T, f * T))
        for xm in range(PER):
            img.alpha_composite(fn(8, xm, f, body=True), ((8 * PER + xm) * T, f * T))
    return img


def fall_sheet(fn):
    img = Image.new("RGBA", (4 * T, T), (0, 0, 0, 0))
    for f in range(4):
        img.alpha_composite(fn(f), (f * T, 0))
    return img


def build(out=OUT):
    os.makedirs(out, exist_ok=True)
    sheet(water_frame).save(f"{out}/water.png")
    sheet(lava_frame).save(f"{out}/lava.png")
    fall_sheet(water_fall).save(f"{out}/water_fall.png")
    fall_sheet(lava_fall).save(f"{out}/lava_fall.png")
    lava_light().save(f"{out}/lava_light.png")
    meta = {
        "tile": T,
        "levels": 8,
        "level_px": 2,
        "layout": {
            "sheet": "строка = кадр; столбец = (уровень-1)*4 + (x % 4) для уровней 1..8; "
                     "столбцы 32..35 = тело (x % 4): клетка полна и над ней жидкость",
            "columns": 36, "rows": 8, "body_column": 32, "period_x": 4,
            "fall": "столбец = кадр 0..3, бесшовно по вертикали",
        },
        "layer_order": "стена пещеры → жидкости → блоки → руды/свечение",
        "liquids": {
            "water": {"sheet": "water.png", "fall": "water_fall.png", "frames": FR, "fps": 8,
                      "fall_frames": 4, "fall_fps": 12, "alpha": "полупрозрачная (170–240)",
                      "unshaded": False, "light": None},
            "lava": {"sheet": "lava.png", "fall": "lava_fall.png", "frames": FR, "fps": 5,
                     "fall_frames": 4, "fall_fps": 8, "alpha": "непрозрачная",
                     "unshaded": True,
                     "light": {"texture": "lava_light.png", "color": "#ff7a2a", "energy": 1.1,
                               "radius_px": 64, "note": "PointLight2D раз в 2 клетки поверхности лавы"}},
        },
        "cooled_lava": "лава + вода → блок застывшей лавы: assets/sprites/blocks/deep/cooled_lava.png",
    }
    with open(f"{out}/liquids.json", "w", encoding="utf-8") as fp:
        json.dump(meta, fp, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    build()
    print("ok:", sorted(os.listdir(OUT)))
