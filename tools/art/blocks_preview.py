"""Самопроверка блоков v2: сцена 20×12, поле 10×6 каждого блока, листы x8 с сеткой,
compare.png «старый / новый (v1) / итог / референс» в одном масштабе (блок = 48 px).

python3 tools/art/blocks_preview.py [папка_превью] [референс.png] [старый_снимок.png] [снимок_v1.png]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from PIL import Image, ImageDraw

from blocks_common import LOOKUP, N, NE, E, SE, S, SW, W, NW, T
from palette import RAMPS, rgba

SPR = "assets/sprites/blocks"
P = 8

# . небо  w пустота пещеры (за ней стена)  g дёрн  d земля  s камень  a песок  p доски
# c уголь  i железо  o медь  G золото  e самоцвет  k камень с трещиной  K земля с трещиной
SCENE = [
    "....................",
    "....................",
    "..............g.....",
    "......ggg.....d.....",
    "gg...gdddg....d...aa",
    "ddg.gdddddgg..dgaaaa",
    "ddddddddsddddgdddaaa",
    "dsssssswwwwwwsssKdss",
    "sscsswwwwwwwwwwisiss",
    "ssssswpppwwwwwwsGsss",
    "sosswwwwwwwwwwwssess",
    "sssskssssssssssssess",
]
SOLID = set("gdsaciGoekKp")
ORE_ROW = {"c": 0, "i": 1, "o": 2, "G": 3, "e": 4}
DIRS = ((N, 0, -1), (NE, 1, -1), (E, 1, 0), (SE, 1, 1), (S, 0, 1), (SW, -1, 1), (W, -1, 0), (NW, -1, -1))


def _mask(grid, x, y, pred, outside):
    m = 0
    for bit, dx, dy in DIRS:
        xx, yy = x + dx, y + dy
        c = grid[yy][xx] if 0 <= yy < len(grid) and 0 <= xx < len(grid[0]) else outside(xx, yy)
        if pred(c):
            m |= bit
    return m


def _tile(sheet, col, row):
    return sheet.crop((col * T, row * T, col * T + T, row * T + T))


def sheets():
    return {k: Image.open(f"{SPR}/{k}.png") for k in
            ("dirt", "grass", "stone", "cave_wall", "sand", "ores", "planks", "cracks")}


def render(grid, sh, sky=True, outside=lambda x, y: "s" if y > 0 else ".", wall_rows=7):
    h, w = len(grid), len(grid[0])
    img = Image.new("RGBA", (w * T, h * T))
    if sky:
        s = RAMPS["SKY"]
        d = ImageDraw.Draw(img)
        for y in range(h * T):
            d.line([(0, y), (w * T, y)], fill=rgba(s[max(0, min(len(s) - 1, 1 + y // 40))]))
    for y in range(h):
        for x in range(w):
            c = grid[y][x]
            col = (x % P) + P * (y % P)
            o = (x * T, y * T)
            if c == "w" or (c != "." and y >= wall_rows):
                m = _mask(grid, x, y, lambda q: q in SOLID, outside)
                img.alpha_composite(_tile(sh["cave_wall"], col, LOOKUP[m]), o)
            if c not in SOLID:
                continue
            m = _mask(grid, x, y, lambda q: q in SOLID, outside)
            key = {"g": "grass", "d": "dirt", "K": "dirt", "a": "sand", "p": "planks"}.get(c, "stone")
            if key == "planks":
                m = _mask(grid, x, y, lambda q: q == "p", outside)
            img.alpha_composite(_tile(sh[key], col, LOOKUP[m]), o)
            if c in ORE_ROW:
                img.alpha_composite(_tile(sh["ores"], (x * 7 + y * 13) % 4, ORE_ROW[c]), o)
            if c == "k":
                img.alpha_composite(_tile(sh["cracks"], 1, 0), o)
            if c == "K":
                img.alpha_composite(_tile(sh["cracks"], 3, 0), o)
    return img


def grid_sheet(img, scale=8, tile=T, bg="#2a2640"):
    base = Image.new("RGBA", img.size, rgba(bg))
    base.alpha_composite(img)
    big = base.resize((img.width * scale, img.height * scale), Image.NEAREST)
    lines = Image.new("RGBA", big.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(lines)
    for x in range(0, big.width, scale):
        d.line([(x, 0), (x, big.height)], fill=(0, 0, 0, 50))
    for y in range(0, big.height, scale):
        d.line([(0, y), (big.width, y)], fill=(0, 0, 0, 50))
    for x in range(0, big.width + 1, tile * scale):
        d.line([(x, 0), (x, big.height)], fill=(255, 220, 80, 200))
    for y in range(0, big.height + 1, tile * scale):
        d.line([(0, y), (big.width, y)], fill=(255, 220, 80, 200))
    big.alpha_composite(lines)
    return big


def _label(img, text):
    out = Image.new("RGBA", (img.width, img.height + 22), (24, 22, 34, 255))
    out.alpha_composite(img, (0, 22))
    ImageDraw.Draw(out).text((6, 5), text, fill=(235, 230, 220, 255))
    return out


def field_test(sh, key, w=10, h=6):
    """Поле w×h из одного блока: грани по маске на краю, внутри без сетки."""
    ch = {"dirt": "d", "grass": "g", "stone": "s", "sand": "a", "planks": "p"}.get(key, "w")
    pad = "." * (w + 2)
    if key == "grass":
        grid = [pad, "." + "g" * w + "."] + ["." + "d" * w + "." for _ in range(h - 1)] + [pad]
    elif key == "cave_wall":
        grid = ["s" * (w + 2)] + ["s" + "w" * w + "s" for _ in range(h)] + ["s" * (w + 2)]
        return render(grid, sh, sky=False, outside=lambda x, y: "s", wall_rows=0)
    else:
        grid = [pad] + ["." + ch * w + "." for _ in range(h)] + [pad]
    return render(grid, sh, sky=False, outside=lambda x, y: ".", wall_rows=99)


def main(dst, ref_path="", old_path="", v1_path=""):
    os.makedirs(dst, exist_ok=True)
    sh = sheets()
    scene = render(SCENE, sh)
    scene.save(f"{dst}/scene_1x.png")
    sc3 = scene.resize((scene.width * 3, scene.height * 3), Image.NEAREST)
    sc3.save(f"{dst}/scene.png")
    panels = []
    for key in ("dirt", "grass", "stone", "cave_wall", "sand", "planks"):
        p = field_test(sh, key)
        panels.append(_label(p.resize((p.width * 4, p.height * 4), Image.NEAREST), key + " 10x6"))
    pw, ph = max(p.width for p in panels), max(p.height for p in panels)
    til = Image.new("RGBA", (pw * 2 + 10, (ph + 10) * 3), (24, 22, 34, 255))
    for i, p in enumerate(panels):
        til.alpha_composite(p, ((i % 2) * (pw + 10), (i // 2) * (ph + 10)))
    til.save(f"{dst}/tiling_x4.png")
    for key in ("dirt", "grass", "stone", "cave_wall", "sand", "planks"):
        s = sh[key]
        field = Image.new("RGBA", (P * T, P * T))
        for c in range(P * P):
            field.alpha_composite(_tile(s, c, 46), ((c % P) * T, (c // P) * T))
        grid_sheet(field, 4).save(f"{dst}/{key}_field_x4.png")
        bl = Image.new("RGBA", (8 * T, 6 * T))
        for i in range(47):
            bl.alpha_composite(_tile(s, 9, i), ((i % 8) * T, (i // 8) * T))
        grid_sheet(bl).save(f"{dst}/{key}_blob_x8.png")
    for key in ("ores", "cracks"):
        grid_sheet(sh[key]).save(f"{dst}/{key}_x8.png")
    grid_sheet(Image.open(f"{SPR}/ore_blocks.png")).save(f"{dst}/ore_blocks_x8.png")
    parts = []
    if old_path and os.path.exists(old_path):
        o = Image.open(old_path).convert("RGBA").crop((0, 470, 1280, 720))
        parts.append(_label(o, "old: round 5 (block 48 px)"))
    if v1_path and os.path.exists(v1_path):
        parts.append(_label(Image.open(v1_path).convert("RGBA"), "new v1"))
    parts.append(_label(sc3, "final v2"))
    if ref_path and os.path.exists(ref_path):
        ref = Image.open(ref_path).convert("RGBA")
        k = 48 / 42
        a = ref.crop((0, 340, 560, 470))
        b = ref.crop((20, 780, 770, 850))
        a = a.resize((int(a.width * k), int(a.height * k)), Image.NEAREST)
        b = b.resize((int(b.width * k), int(b.height * k)), Image.NEAREST)
        rr = Image.new("RGBA", (max(a.width, b.width), a.height + b.height + 10), (24, 22, 34, 255))
        rr.alpha_composite(a, (0, 0))
        rr.alpha_composite(b, (0, a.height + 10))
        parts.append(_label(rr, "reference (x1.14, block ~48 px)"))
    W_ = max(p.width for p in parts)
    H_ = sum(p.height + 12 for p in parts)
    comp = Image.new("RGBA", (W_, H_), (24, 22, 34, 255))
    y = 0
    for p in parts:
        comp.alpha_composite(p, (0, y))
        y += p.height + 12
    comp.save(f"{dst}/compare.png")


if __name__ == "__main__":
    a = sys.argv[1:] + [""] * 4
    main(a[0] or "/tmp/blocks_preview", a[1], a[2], a[3])
    print("preview:", a[0] or "/tmp/blocks_preview")
