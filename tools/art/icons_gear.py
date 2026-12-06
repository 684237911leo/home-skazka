"""Иконки снаряжения Worldbound 16×16: инструменты, оружие, одежда, броня, факел.

Одна команда пересобирает всё:
    python3 tools/art/icons_gear.py
→ assets/sprites/icons/gear/<id>.png (16×16), gear_atlas.png + gear_atlas.json.

Устройство:
- каждая иконка — слои-сетки 16×16 из символов; символ → (рампа, ступень);
- общие части (рукоять, головки кирки/топора/мотыги, клинок, наконечник копья)
  нарисованы один раз, материал — параметр (WOOD / STONE / IRON): форма, кривизна
  и контур одинаковы, меняются только цвета (и мелкая фактура материала);
- контур добавляется сам: каждый пустой пиксель, касающийся предмета сбоку,
  получает [0] рампы соседа — цветной тёмный контур, не чёрный;
- инструменты по диагонали 45°: рукоять снизу слева, головка сверху справа;
  свет сверху слева; альфа только 0 или 255.
"""

import json
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from icons_gear_palette import RAMPS, hex_rgb  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_DIR = os.path.join(ROOT, "assets", "sprites", "icons", "gear")
S = 16

# --- тона материалов: [0] контур, [1..5] тень → блик ----------------------------
TONES = {
    # головки из дерева светлее рукояти: доски
    "WOOD": ["#2a1208", "#76421e", "#9e602c", "#c2803c", "#e0a65a", "#f6cc84"],
    "STONE": [RAMPS["STONE"][0]] + RAMPS["STONE"][1:6],
    "IRON": RAMPS["IRON_METAL"],
}
MATERIALS = ("wood", "stone", "iron")
MAT_KEY = {"wood": "WOOD", "stone": "STONE", "iron": "IRON"}


def tone(ramp, i):
    r = TONES.get(ramp) or RAMPS[ramp]
    return hex_rgb(r[max(0, min(i, len(r) - 1))])


def outline_of(ramp):
    r = TONES.get(ramp) or RAMPS[ramp]
    return hex_rgb(r[0])


# Общие символы сеток. Цифры 1..5 — материал головки (подставляется "M").
BASE_MAP = {
    "1": ("M", 1), "2": ("M", 2), "3": ("M", 3), "4": ("M", 4), "5": ("M", 5),
    # рукоять
    "a": ("HANDLE", 2), "b": ("HANDLE", 3), "c": ("HANDLE", 4), "d": ("HANDLE", 5),
    "e": ("HANDLE", 1),
    # обмотка (кожа)
    "g": ("GRIP", 2), "h": ("GRIP", 3), "i": ("GRIP", 4),
    # латунь
    "y": ("GOLD", 1), "Y": ("GOLD", 2), "u": ("GOLD", 3), "U": ("GOLD", 4),
    # явный контур материала головки
    "o": ("M", 0),
}


class Icon:
    def __init__(self):
        self.px = [[None] * S for _ in range(S)]  # (ramp, idx)

    def layer(self, grid, cmap=None, mat="WOOD", dx=0, dy=0):
        m = dict(BASE_MAP)
        if cmap:
            m.update(cmap)
        assert len(grid) == S, len(grid)
        for y, row in enumerate(grid):
            assert len(row) == S, (y, row)
            for x, ch in enumerate(row):
                if ch in (".", " "):
                    continue
                ramp, i = m[ch]
                if ramp == "M":
                    ramp = mat
                xx, yy = x + dx, y + dy
                if 0 <= xx < S and 0 <= yy < S:
                    self.px[yy][xx] = (ramp, i)
        return self

    def put(self, x, y, ramp, i):
        self.px[y][x] = (ramp, i)
        return self

    def image(self):
        img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        out = {}
        for y in range(S):
            for x in range(S):
                if self.px[y][x] is not None:
                    continue
                # контур: по 4 соседям; берём рампу самого тёмного соседа
                best = None
                for nx, ny in ((x, y - 1), (x - 1, y), (x + 1, y), (x, y + 1)):
                    if 0 <= nx < S and 0 <= ny < S and self.px[ny][nx] is not None:
                        ramp, i = self.px[ny][nx]
                        if i == 0:
                            continue  # контур не обводится
                        c = outline_of(ramp)
                        if best is None or sum(c) < sum(best):
                            best = c
                if best is not None:
                    out[(x, y)] = best
        for y in range(S):
            for x in range(S):
                p = self.px[y][x]
                if p is not None:
                    img.putpixel((x, y), tone(*p) + (255,))
                elif (x, y) in out:
                    img.putpixel((x, y), out[(x, y)] + (255,))
        return img


def g(text):
    """Сетка из многострочной строки: 16 строк по 16 символов."""
    rows = [r for r in text.strip("\n").split("\n")]
    rows = [r.ljust(S, ".")[:S] if r.strip() else "." * S for r in rows]
    while len(rows) < S:
        rows.append("." * S)
    return rows


# =============================================================================
# Общие части
# =============================================================================

def handle(top_y, bottom_y=14):
    """Рукоять по диагонали 45°: снизу слева вверх вправо, 2 пикселя толщиной.
    Левый пиксель пары (сторона к свету) светлый, правый тёмный."""
    rows = [["."] * S for _ in range(S)]
    for y in range(top_y, bottom_y + 1):
        x = 15 - y
        light = "c"
        if (y - top_y) % 4 == 1:
            light = "d"  # блик по длине
        rows[y][x] = light
        if x + 1 < S:
            rows[y][x + 1] = "a"
    # торец снизу
    rows[bottom_y][15 - bottom_y] = "b"
    return ["".join(r) for r in rows]


# --- кирка: головка-полумесяц, симметрична оси рукояти --------------------------
PICK_HEAD = g("""
................
................
.....4554.......
....23333544....
......22233454..
........1223344.
..........12334.
...........1234.
...........1234.
............234.
............23..
............3...
""")

# --- топор: клин на верхнем конце рукояти, лезвие к свету (вверх-влево) ----------
AXE_HEAD = g("""
................
.......555......
......54433.....
.....5433322....
....54333222....
....5433221.....
.....54321......
......521.......
.......1........
""")

# --- мотыга: узкая пластина, загнутая вниз-влево от верхнего конца рукояти --------
HOE_HEAD = g("""
................
................
.........5543...
......55433.....
......5432......
......5432......
......4321......
.......11.......
""")


def tool_icon(kind, mat):
    m = MAT_KEY[mat]
    ic = Icon()
    if kind == "pickaxe":
        ic.layer(handle(5), mat=m)
        ic.layer(PICK_HEAD, mat=m)
    elif kind == "axe":
        ic.layer(handle(2), mat=m)
        ic.layer(AXE_HEAD, mat=m)
    elif kind == "hoe":
        ic.layer(handle(2), mat=m)
        ic.layer(HOE_HEAD, mat=m)
    texture(ic, mat)
    return ic.image()


def texture(ic, mat):
    """Мелкая фактура материала на головке: волокна дерева, крапины камня,
    блик железа. Не трогает контур и рукоять."""
    key = MAT_KEY[mat]
    cells = [(x, y) for y in range(S) for x in range(S)
             if ic.px[y][x] is not None and ic.px[y][x][0] == key and ic.px[y][x][1] in (2, 3, 4)]
    for x, y in cells:
        r, i = ic.px[y][x]
        if mat == "stone" and (x * 7 + y * 13) % 9 == 0 and i >= 3:
            ic.px[y][x] = (r, i - 2)  # тёмная крапина-скол
        elif mat == "wood" and (x + 2 * y) % 5 == 0 and i >= 3:
            ic.px[y][x] = (r, i - 1)  # волокно
        elif mat == "iron" and i == 4 and (x + y) % 4 == 0:
            ic.px[y][x] = (r, 5)  # блик


# =============================================================================
# Сборка
# =============================================================================

def build():
    icons = {}
    for mat in MATERIALS:
        for kind in ("pickaxe", "axe", "hoe"):
            icons[f"{mat}_{kind}"] = tool_icon(kind, mat)
    return icons


def save(icons):
    os.makedirs(OUT_DIR, exist_ok=True)
    ids = list(icons.keys())
    cols = 8
    rows = (len(ids) + cols - 1) // cols
    atlas = Image.new("RGBA", (cols * S, rows * S), (0, 0, 0, 0))
    meta = {"tile": S, "columns": cols, "icons": {}}
    for n, iid in enumerate(ids):
        img = icons[iid]
        img.save(os.path.join(OUT_DIR, f"{iid}.png"))
        x, y = (n % cols) * S, (n // cols) * S
        atlas.paste(img, (x, y))
        meta["icons"][iid] = [x, y, S, S]
    atlas.save(os.path.join(OUT_DIR, "gear_atlas.png"))
    with open(os.path.join(OUT_DIR, "gear_atlas.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=1)
        f.write("\n")
    return ids


if __name__ == "__main__":
    ids = save(build())
    print(f"{len(ids)} иконок → {OUT_DIR}")
