"""Самопроверка блоков: тестовая сцена 20×12, compare.png рядом с референсом, листы x8 с сеткой.

python3 tools/art/blocks_preview.py [папка_превью] [референс.png]
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from PIL import Image, ImageDraw

from blocks_common import LOOKUP, N, NE, E, SE, S, SW, W, NW, T
from palette import RAMPS, rgba

SPR = "assets/sprites/blocks"

# . небо  w стена пещеры (пустота)  g дёрн  d земля  s камень  a песок  p доски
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
SOLID = set("gdsaciGoekK")
ORE_ROW = {"c": 0, "i": 1, "o": 2, "G": 3, "e": 4}


def _cell(x, y):
    if 0 <= y < len(SCENE) and 0 <= x < len(SCENE[0]):
        return SCENE[y][x]
    if y >= len(SCENE):
        return "s"
    return "."


def _mask(x, y, pred):
    m = 0
    for bit, dx, dy in ((N, 0, -1), (NE, 1, -1), (E, 1, 0), (SE, 1, 1),
                        (S, 0, 1), (SW, -1, 1), (W, -1, 0), (NW, -1, -1)):
        if pred(_cell(x + dx, y + dy)):
            m |= bit
    return m


def _tile(sheet, col, row):
    return sheet.crop((col * T, row * T, col * T + T, row * T + T))


def render_scene():
    for row in SCENE:
        assert len(row) == 20, row
    sh = {k: Image.open(f"{SPR}/{k}.png") for k in
          ("dirt", "grass", "stone", "cave_wall", "sand", "ores", "planks", "cracks")}
    w, h = 20 * T, 12 * T
    img = Image.new("RGBA", (w, h))
    sky = RAMPS["SKY"]
    d = ImageDraw.Draw(img)
    for y in range(h):  # небо ступенями по 16 px
        i = max(0, min(len(sky) - 1, 1 + y // 24))
        d.line([(0, y), (w, y)], fill=rgba(sky[i]))
    for y in range(12):
        for x in range(20):
            c = SCENE[y][x]
            v = (x * 7 + y * 13) % 4
            o = (x * T, y * T)
            if c in "wp" or (y >= 7 and c != "."):
                m = _mask(x, y, lambda q: q != ".")
                img.alpha_composite(_tile(sh["cave_wall"], LOOKUP[m], v), o)
            if c == "p":
                img.alpha_composite(_tile(sh["planks"], v, 0), o)
                continue
            if c not in SOLID:
                continue
            m = _mask(x, y, lambda q: q in SOLID)
            if c == "g":
                key = "grass"
            elif c in "dK":
                key = "dirt"
            elif c == "a":
                key = "sand"
            else:
                key = "stone"
            img.alpha_composite(_tile(sh[key], LOOKUP[m], v), o)
            if c in ORE_ROW:
                img.alpha_composite(_tile(sh["ores"], v, ORE_ROW[c]), o)
            if c == "k":
                img.alpha_composite(_tile(sh["cracks"], 1, 0), o)
            if c == "K":
                img.alpha_composite(_tile(sh["cracks"], 3, 0), o)
    return img


def grid_sheet(img, scale=8, tile=T, bg="#2a2640"):
    """Увеличение x8 с сеткой пикселей (тонкая) и тайлов (яркая)."""
    base = Image.new("RGBA", img.size, rgba(bg))
    base.alpha_composite(img)
    big = base.resize((img.width * scale, img.height * scale), Image.NEAREST)
    lines = Image.new("RGBA", big.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(lines)
    for x in range(0, big.width, scale):
        d.line([(x, 0), (x, big.height)], fill=(0, 0, 0, 60))
    for y in range(0, big.height, scale):
        d.line([(0, y), (big.width, y)], fill=(0, 0, 0, 60))
    for x in range(0, big.width + 1, tile * scale):
        d.line([(x, 0), (x, big.height)], fill=(255, 220, 80, 200))
    for y in range(0, big.height + 1, tile * scale):
        d.line([(0, y), (big.width, y)], fill=(255, 220, 80, 200))
    big.alpha_composite(lines)
    return big


def blob_block(sheet_path, variant=0, cols=8):
    """47 тайлов одного варианта строкой 8×6 для листа x8."""
    s = Image.open(sheet_path)
    out = Image.new("RGBA", (cols * T, 6 * T))
    for i in range(47):
        out.alpha_composite(_tile(s, i, variant), ((i % cols) * T, (i // cols) * T))
    return out


def main(dst, ref_path):
    os.makedirs(dst, exist_ok=True)
    scene = render_scene()
    scene.save(f"{dst}/scene_1x.png")
    sc3 = scene.resize((scene.width * 3, scene.height * 3), Image.NEAREST)
    sc3.save(f"{dst}/scene.png")
    if ref_path and os.path.exists(ref_path):
        ref = Image.open(ref_path).convert("RGBA")
        # блок в референсе ≈ 42 px (иконки ресурсов), у нас 16×3 = 48 → x1.14
        k = 48 / 42
        a = ref.crop((0, 340, 560, 470))
        b = ref.crop((20, 780, 770, 850))
        a = a.resize((int(a.width * k), int(a.height * k)), Image.NEAREST)
        b = b.resize((int(b.width * k), int(b.height * k)), Image.NEAREST)
        left = Image.new("RGBA", (max(a.width, b.width), sc3.height), (24, 22, 34, 255))
        left.alpha_composite(a, (0, 0))
        left.alpha_composite(b, (0, a.height + 20))
        # наши блоки той же строкой: дёрн, камень, земля, доски, руды, песок, стена
        row = Image.new("RGBA", (12 * 60, 60), (24, 22, 34, 255))
        icons = [("grass", 0, 0), ("stone", 46, 0), ("dirt", 46, 0), ("planks", 0, 0)]
        x = 0
        for key, col, r in icons:
            t = _tile(Image.open(f"{SPR}/{key}.png"), col if key != "grass" else LOOKUP[E | W | S | SE | SW], r)
            row.alpha_composite(t.resize((48, 48), Image.NEAREST), (x + 6, 6))
            x += 60
        ob = Image.open(f"{SPR}/ore_blocks.png")
        for k_ in range(5):
            row.alpha_composite(_tile(ob, 0, k_).resize((48, 48), Image.NEAREST), (x + 6, 6))
            x += 60
        for key in ("sand", "cave_wall"):
            row.alpha_composite(_tile(Image.open(f"{SPR}/{key}.png"), 46, 0).resize((48, 48), Image.NEAREST),
                                (x + 6, 6))
            x += 60
        left.alpha_composite(row, (0, a.height + 20 + b.height + 20))
        comp = Image.new("RGBA", (left.width + 20 + sc3.width, sc3.height), (24, 22, 34, 255))
        comp.alpha_composite(left, (0, 0))
        comp.alpha_composite(sc3, (left.width + 20, 0))
        comp.save(f"{dst}/compare.png")
    for key in ("dirt", "grass", "stone", "cave_wall", "sand"):
        grid_sheet(blob_block(f"{SPR}/{key}.png", 0)).save(f"{dst}/{key}_blob_x8.png")
        s = Image.open(f"{SPR}/{key}.png")
        iv = Image.new("RGBA", (4 * T, T))
        for v in range(4):
            iv.alpha_composite(_tile(s, 46, v), (v * T, 0))
        grid_sheet(iv).save(f"{dst}/{key}_variants_x8.png")
    for key in ("ores", "ore_blocks", "planks", "cracks"):
        grid_sheet(Image.open(f"{SPR}/{key}.png")).save(f"{dst}/{key}_x8.png")
    # бесшовность: 4×3 копии внутренних тайлов и досок
    tiles = Image.new("RGBA", (8 * T, 3 * T))
    for i, key in enumerate(("dirt", "stone")):
        s = Image.open(f"{SPR}/{key}.png")
        for y in range(3):
            for x in range(4):
                tiles.alpha_composite(_tile(s, 46, (x + y) % 4), ((i * 4 + x) * T, y * T))
    tiles.resize((tiles.width * 4, tiles.height * 4), Image.NEAREST).save(f"{dst}/tiling_x4.png")
    pl = Image.open(f"{SPR}/planks.png")
    t2 = Image.new("RGBA", (4 * T, 3 * T))
    for y in range(3):
        for x in range(4):
            t2.alpha_composite(_tile(pl, (x * 3 + y) % 4, 0), (x * T, y * T))
    t2.resize((t2.width * 6, t2.height * 6), Image.NEAREST).save(f"{dst}/planks_tiling_x6.png")


if __name__ == "__main__":
    dst = sys.argv[1] if len(sys.argv) > 1 else "/tmp/blocks_preview"
    ref = sys.argv[2] if len(sys.argv) > 2 else ""
    main(dst, ref)
    print("preview:", dst)
