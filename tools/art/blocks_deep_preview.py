"""Самопроверка глубин: листы ×8, поля ×4, GIF воды и лавы ×4, сцена глубокой пещеры
в темноте (свет кристаллов, лавы и факела героя), compare.png с пещерой референса.

python3 tools/art/blocks_deep_preview.py [папка_превью] [референс.png]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np
from PIL import Image, ImageDraw

from blocks_deep_core import DIRS, LOOKUP, P, T
from blocks_deep_palette import hex_rgb

DEEP = "assets/sprites/blocks/deep"
LIQ = "assets/sprites/liquids"
HERO = "assets/sprites/hero/hero_idle.png"

# D глубинный камень  C кристальная руда  B коренная порода  O застывшая лава
# . пустота (за ней стена глубин)  w вода  l лава  (уровень поверхности — LEVELS)
SCENE = [
    "DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD",
    "DDDDDDDDDDDCDDDDDDDDDDDDDDDDDDDDDDDDCDDD",
    "DDDD...DDDD.....DDDDDDDDDD.....DDDDD.DDD",
    "DDD......D........DDDDDD.........DD...DD",
    "DDC...............CDDD...............CDD",
    "DD.................DD..................D",
    "DD...................................DDD",
    "DDD...................................DD",
    "DD...................................CDD",
    "DC....................................DD",
    "DD.........................DDDD.......DD",
    "DDD.......................DDDDDDD.....DD",
    "DDDD.........DD..........DDDDDDDDC...DDD",
    "DDDDDD......DDDD........DDDDDDDDDD..DDDD",
    "DDDDCDDDDDDDDDDDD.......DOOOOOODDDDDDDDD",
    "DDDDDwwwwwwwDDDDDDllllllOllllllOOODDCDDD",
    "DDDDDwwwwwwwDDDDDDllllllllllllllllDDDDDD",
    "DCDDDDwwwwwDDDDDDDDlllllllllllllllDDDDDD",
    "DDDDDDDDDDDDDCDDDDDDDllllllllllllDDDBDDD",
    "BBDDDDBBBDDDDDDBBBDDDDDDDDDDDDDDDBBBBBBB",
    "BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB",
    "BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB",
]
SOLID = set("DCBO")
ATLAS = {"D": "deepstone", "C": "deepstone", "B": "bedrock", "O": "cooled_lava"}
HERO_AT = (9, 13)        # клетка под ногами героя (x, y пола)
SURF_LEVEL = 6           # уровень поверхности бассейнов (из 8)
AMBIENT = (0.13, 0.11, 0.20)   # CanvasModulate глубин
TORCH = ((1.0, 0.72, 0.42), 1.25, 110)
CRYSTAL_L = (hex_rgb("#7a7cff"), 0.85, 60)
LAVA_L = (hex_rgb("#ff7a2a"), 1.1, 72)


def _mask(grid, x, y):
    m = 0
    for bit, dx, dy in DIRS:
        xx, yy = x + dx, y + dy
        c = grid[yy][xx] if 0 <= yy < len(grid) and 0 <= xx < len(grid[0]) else "D"
        if c in SOLID:
            m |= bit
    return m


def _tile(sheet, col, row, w=T):
    return sheet.crop((col * w, row * w, col * w + w, row * w + w))


def load():
    sh = {k: Image.open(f"{DEEP}/{k}.png").convert("RGBA") for k in
          ("deepstone", "bedrock", "cooled_lava", "cave_wall_deep", "crystal_ore", "crystal_glow")}
    sh["water"] = Image.open(f"{LIQ}/water.png").convert("RGBA")
    sh["lava"] = Image.open(f"{LIQ}/lava.png").convert("RGBA")
    sh["water_fall"] = Image.open(f"{LIQ}/water_fall.png").convert("RGBA")
    sh["lava_fall"] = Image.open(f"{LIQ}/lava_fall.png").convert("RGBA")
    return sh


def liquid_tile(sh, kind, grid, x, y, frame, level=SURF_LEVEL):
    above = grid[y - 1][x] if y > 0 else "D"
    if above == kind:
        col = 32 + x % 4
    else:
        col = (level - 1) * 4 + x % 4
    return _tile(sh["water" if kind == "w" else "lava"], col, frame % 8)


def render_layers(grid, sh, frame=0, fall=None):
    """Слои: стена+вода+блоки (освещаемые), лава и свечение (без освещения), список огней."""
    h, w = len(grid), len(grid[0])
    lit = Image.new("RGBA", (w * T, h * T), (0, 0, 0, 255))
    emis = Image.new("RGBA", (w * T, h * T), (0, 0, 0, 0))
    lights = []
    for y in range(h):
        for x in range(w):
            c = grid[y][x]
            col = (x % P) + P * (y % P)
            o = (x * T, y * T)
            if c not in SOLID or c == "O":
                lit.alpha_composite(_tile(sh["cave_wall_deep"], col, LOOKUP[_mask(grid, x, y)]), o)
            if c == "w":
                lit.alpha_composite(liquid_tile(sh, "w", grid, x, y, frame), o)
            if c == "l":
                emis.alpha_composite(liquid_tile(sh, "l", grid, x, y, frame), o)
                if grid[y - 1][x] != "l" and x % 2 == 0:
                    lights.append((x * T + 8, y * T + 6) + LAVA_L)
            if fall and (x, y) in fall:
                k = fall[(x, y)]
                im = _tile(sh[k + "_fall"], frame % 4, 0)
                (emis if k == "lava" else lit).alpha_composite(im, o)
    for y in range(h):
        for x in range(w):
            c = grid[y][x]
            if c not in SOLID:
                continue
            col = (x % P) + P * (y % P)
            lit.alpha_composite(_tile(sh[ATLAS[c]], col, LOOKUP[_mask(grid, x, y)]), (x * T, y * T))
            if c == "C":
                v = (x * 7 + y * 13) % 3
                lit.alpha_composite(_tile(sh["crystal_ore"], v, 0), (x * T, y * T))
                g = _tile(sh["crystal_glow"], v, 0, 32)
                emis.alpha_composite(g, (x * T - 8, y * T - 8)) if x > 0 and y > 0 else None
                lights.append((x * T + 8, y * T + 8) + CRYSTAL_L)
    return lit, emis, lights


def shade(lit, emis, lights, ambient=AMBIENT):
    a = np.asarray(lit, dtype=float)[..., :3] / 255
    H, W_ = a.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W_] + 0.5
    L = np.zeros((H, W_, 3)) + np.array(ambient)
    for lx, ly, col, en, rad in lights:
        d = np.hypot(xx - lx, yy - ly) / rad
        fall = np.clip(1 - d, 0, 1) ** 1.6 * en
        L += fall[..., None] * (np.array(col) / (255 if max(col) > 1 else 1))
    out = np.clip(a * L, 0, 1)
    img = Image.fromarray((out * 255).astype(np.uint8), "RGB").convert("RGBA")
    img.alpha_composite(emis)
    return img


def scene(sh, frame=0, dark=True):
    grid = [list(r) for r in SCENE]
    fall = {(30, y): "lava" for y in range(10, 15)}
    lit, emis, lights = render_layers(grid, sh, frame, fall)
    hero = Image.open(HERO).convert("RGBA").crop((0, 0, 32, 48)) if os.path.exists(HERO) else None
    hx, hy = HERO_AT
    if hero:
        lit.alpha_composite(hero, (hx * T + 8 - 16, hy * T - 48))
    # факел в руке героя: огонёк рисуется без освещения
    tx, ty = hx * T + 8 + 9, hy * T - 30
    d = ImageDraw.Draw(emis)
    d.rectangle([tx, ty + 2, tx, ty + 9], fill=(110, 70, 40, 255))
    d.rectangle([tx - 1, ty - 1, tx + 1, ty + 1], fill=(255, 196, 80, 255))
    d.point([(tx, ty - 2)], fill=(255, 240, 170, 255))
    lights.append((tx, ty) + TORCH)
    return shade(lit, emis, lights) if dark else shade(lit, emis, [], (1, 1, 1))


def grid_sheet(img, scale=8, tile=T, bg="#2a2640"):
    base = Image.new("RGBA", img.size, hex_rgb(bg) + (255,))
    base.alpha_composite(img)
    big = base.resize((img.width * scale, img.height * scale), Image.NEAREST)
    lines = Image.new("RGBA", big.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(lines)
    if scale >= 4:
        for x in range(0, big.width, scale):
            d.line([(x, 0), (x, big.height)], fill=(0, 0, 0, 40))
        for y in range(0, big.height, scale):
            d.line([(0, y), (big.width, y)], fill=(0, 0, 0, 40))
    for x in range(0, big.width + 1, tile * scale):
        d.line([(x, 0), (x, big.height)], fill=(255, 220, 80, 170))
    for y in range(0, big.height + 1, tile * scale):
        d.line([(0, y), (big.width, y)], fill=(255, 220, 80, 170))
    big.alpha_composite(lines)
    return big


def label(img, text):
    out = Image.new("RGBA", (img.width, img.height + 22), (24, 22, 34, 255))
    out.alpha_composite(img, (0, 22))
    ImageDraw.Draw(out).text((6, 5), text, fill=(235, 230, 220, 255))
    return out


def field_test(sh, key, w=10, h=6):
    if key == "cave_wall_deep":
        grid = ["D" * (w + 2)] + ["D" + "." * w + "D" for _ in range(h)] + ["D" * (w + 2)]
    else:
        ch = {"deepstone": "D", "bedrock": "B", "cooled_lava": "O"}[key]
        grid = ["." * (w + 2)] + ["." + ch * w + "." for _ in range(h)] + ["." * (w + 2)]
    g = [list(r) for r in grid]
    H, W_ = len(g), len(g[0])
    img = Image.new("RGBA", (W_ * T, H * T), (30, 28, 44, 255))
    for y in range(H):
        for x in range(W_):
            c = g[y][x]
            col = (x % P) + P * (y % P)
            if key == "cave_wall_deep" and c == ".":
                img.alpha_composite(_tile(sh["cave_wall_deep"], col, LOOKUP[_mask(g, x, y)]), (x * T, y * T))
            elif c in SOLID and key != "cave_wall_deep":
                m = 0
                for bit, dx, dy in DIRS:
                    xx, yy = x + dx, y + dy
                    if 0 <= yy < H and 0 <= xx < W_ and g[yy][xx] in SOLID:
                        m |= bit
                img.alpha_composite(_tile(sh[key], col, LOOKUP[m]), (x * T, y * T))
    return img


def pool_frames(sh, kind):
    """Бассейн 10×5 клеток: разные уровни, тело, падающая струя — для GIF ×4."""
    lv = [8, 8, 7, 6, 6, 6, 5, 6, 7, 8]
    frames = []
    for f in range(8):
        img = Image.new("RGBA", (12 * T, 7 * T), (0, 0, 0, 255))
        wall = sh["cave_wall_deep"]
        for y in range(7):
            for x in range(12):
                img.alpha_composite(_tile(wall, (x % 8) + 8 * (y % 8), LOOKUP[0]), (x * T, y * T))
        lay = Image.new("RGBA", img.size, (0, 0, 0, 0))
        for x in range(1, 11):
            for y in range(2, 6):
                if y == 2:
                    col = (lv[x - 1] - 1) * 4 + x % 4
                else:
                    col = 32 + x % 4
                lay.alpha_composite(_tile(sh["water" if kind == "water" else "lava"], col, f), (x * T, y * T))
        for y in range(0, 2):
            lay.alpha_composite(_tile(sh[kind + "_fall"], f % 4, 0), (4 * T, y * T))
        img.alpha_composite(lay)
        g = ["DDDDDDDDDDDD", "D..........D", "D..........D", "D..........D", "D..........D",
             "D..........D", "DDDDDDDDDDDD"]
        for y in range(7):
            for x in range(12):
                if g[y][x] == "D":
                    gg = [list(r) for r in g]
                    img.alpha_composite(_tile(sh["deepstone"], (x % 8) + 8 * (y % 8), LOOKUP[_mask(gg, x, y)]),
                                        (x * T, y * T))
        frames.append(img.resize((img.width * 4, img.height * 4), Image.NEAREST).convert("RGB"))
    return frames


def ref_cave(ref_path, scale):
    ref = Image.open(ref_path).convert("RGBA")
    c = ref.crop((1492, 782, 1660, 930))
    return c.resize((int(c.width * scale), int(c.height * scale)), Image.NEAREST)


def main(dst, ref_path=""):
    os.makedirs(dst, exist_ok=True)
    sh = load()
    sc = scene(sh)
    sc.save(f"{dst}/scene_1x.png")
    sc2 = sc.resize((sc.width * 2, sc.height * 2), Image.NEAREST)
    sc2.save(f"{dst}/scene.png")
    scene(sh, dark=False).resize((sc.width * 2, sc.height * 2), Image.NEAREST).save(f"{dst}/scene_fullbright.png")
    frames = [scene(sh, f).resize((sc.width * 2, sc.height * 2), Image.NEAREST).convert("RGB") for f in range(8)]
    frames[0].save(f"{dst}/scene.gif", save_all=True, append_images=frames[1:], duration=200, loop=0)
    for key in ("deepstone", "cave_wall_deep", "bedrock", "cooled_lava"):
        s = sh[key]
        field = Image.new("RGBA", (P * T, P * T))
        for c in range(P * P):
            field.alpha_composite(_tile(s, c, 46), ((c % P) * T, (c // P) * T))
        grid_sheet(field, 4).save(f"{dst}/{key}_field_x4.png")
        bl = Image.new("RGBA", (8 * T, 6 * T))
        for i in range(47):
            bl.alpha_composite(_tile(s, 9, i), ((i % 8) * T, (i // 8) * T))
        grid_sheet(bl).save(f"{dst}/{key}_blob_x8.png")
    panels = []
    for key in ("deepstone", "cave_wall_deep", "bedrock", "cooled_lava"):
        p = field_test(sh, key)
        panels.append(label(p.resize((p.width * 4, p.height * 4), Image.NEAREST), key + " 10x6 x4"))
    pw, ph = max(p.width for p in panels), max(p.height for p in panels)
    til = Image.new("RGBA", (pw * 2 + 10, (ph + 10) * 2), (24, 22, 34, 255))
    for i, p in enumerate(panels):
        til.alpha_composite(p, ((i % 2) * (pw + 10), (i // 2) * (ph + 10)))
    til.save(f"{dst}/tiling_x4.png")
    for key in ("crystal_ore",):
        grid_sheet(sh[key]).save(f"{dst}/{key}_x8.png")
    grid_sheet(Image.open(f"{DEEP}/crystal_ore_blocks.png")).save(f"{dst}/crystal_ore_blocks_x8.png")
    grid_sheet(sh["crystal_glow"], 8, 32, bg="#0a0814").save(f"{dst}/crystal_glow_x8.png")
    for kind in ("water", "lava"):
        grid_sheet(sh[kind], 4).save(f"{dst}/{kind}_sheet_x4.png")
        fr = pool_frames(sh, kind)
        fr[0].save(f"{dst}/{kind}_x4.gif", save_all=True, append_images=fr[1:],
                   duration=125 if kind == "water" else 200, loop=0)
        fr[0].save(f"{dst}/{kind}_frame0_x4.png")
    # compare: сцена ×2 рядом с пещерой референса (блок в референсе ~8 px → ×4 = 32 px)
    parts = [label(sc2, "deep cave scene x2 (block 32 px)")]
    if ref_path and os.path.exists(ref_path):
        parts.append(label(ref_cave(ref_path, 4), "reference: purple cave x4 (block ~32 px)"))
    W_ = sum(p.width + 12 for p in parts)
    H_ = max(p.height for p in parts)
    comp = Image.new("RGBA", (W_, H_), (24, 22, 34, 255))
    x = 0
    for p in parts:
        comp.alpha_composite(p, (x, 0))
        x += p.width + 12
    comp.save(f"{dst}/compare.png")


if __name__ == "__main__":
    a = sys.argv[1:] + [""] * 2
    main(a[0] or "/tmp/deep_preview", a[1])
    print("preview:", a[0] or "/tmp/deep_preview")
