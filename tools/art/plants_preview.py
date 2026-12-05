"""Самопроверка художника Растений: тестовая сцена 20×12 блоков, compare.png
рядом с референсом в одном масштабе и листы спрайтов ×8 с сеткой.

Запуск: python3 tools/art/plants_preview.py [референс.png] [папка_превью]
(по умолчанию превью в /mnt/project-files/previews/art-plants/).
Земля и небо в сцене — временная заглушка только для превью.
"""
import glob
import os
import sys

from PIL import Image, ImageDraw

from plants_lib import Canvas, rgba, scale_grid
import plants_palette as P

SP = "assets/sprites/plants"
T = 16


BLOCKS = ["assets/sprites/blocks", "/mnt/project-files/previews/art-blocks/atlas"]


def sprite(name, root=None):
    return Image.open(f"{root or SP}/{name}.png")


def atlas_tile(name, col, row=0):
    """Тайл из атласа художника Блоков (47-blob), если он есть; иначе None."""
    for d in BLOCKS:
        f = f"{d}/{name}.png"
        if os.path.exists(f):
            return Image.open(f).convert("RGBA").crop((col * T, row * T, col * T + T, row * T + T))
    return None


def ground_block(kind, seed):
    """Блок-заглушка: дёрн или земля/пашня (только для превью)."""
    cv = Canvas(T, T)
    soil = "PREVIEW_SOIL"
    for y in range(T):
        for x in range(T):
            t = 3 if (x * 7 + y * 13 + seed) % 11 > 2 else 2
            if x == 0 or y == 0:
                t = 4
            if x == T - 1 or y == T - 1:
                t = 1
            cv.set(x, y, soil, t)
    if kind == "grass":
        for x in range(T):
            d = 3 + ((x * 5 + seed) % 3 == 0)
            for y in range(d):
                cv.set(x, y, "PLANT_GRASS", 4 if y == 0 else (3 if y < d - 1 else 2))
    if kind == "farm":
        for x in range(T):
            cv.set(x, 0, soil, 1)
            cv.set(x, 1, soil, 4 if x % 4 else 2)
            cv.set(x, 2, soil, 3 if x % 4 else 1)
    return cv.image()


def scene(root=None):
    W, H = 20 * T, 12 * T
    im = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(im)
    for y in range(H):
        f = y / H
        c = (int(40 + 80 * f), int(110 + 70 * f), int(220 + 20 * f), 255)
        d.line([(0, y), (W, y)], fill=c)
    gy = 9 * T   # верх земли
    farm = range(12, 17)
    for bx in range(20):
        for by in range(9, 12):
            kind = "grass" if by == 9 else "dirt"
            if by == 9 and bx in farm:
                kind = "farm"
            # дёрн сверху: маска E+SE+S+SW+W = 124 → столбец 31; земля внутри — 255 → 46
            real = None
            if kind == "grass":
                real = atlas_tile("grass", 31, (bx * 7) % 4)
            elif kind == "dirt":
                real = atlas_tile("dirt", 46, (bx * 3 + by) % 4)
            im.alpha_composite(real or ground_block(kind, bx * 3 + by), (bx * T, by * T))

    def put(name, x, foot_y=gy):
        s = sprite(name, root)
        im.alpha_composite(s, (x, foot_y - s.height))
        return s

    def put_tree(name, cell_x):
        # full-дерево: клетка ствола по центру картинки
        s = sprite(name, root)
        cx = s.width // 2 - T // 2
        im.alpha_composite(s, (cell_x * T - cx, gy - s.height))

    put_tree("trees/pine_full_2", 1)
    put_tree("trees/oak_full_1", 5)
    put_tree("trees/apple_full_1_fruit", 9)
    put_tree("trees/oak_full_3", 18)
    put("small/bush_wide", 2 * T + 4)
    put("small/grass_3", 0)
    put("small/flower_red", 4 * T)
    put("small/grass_1", 7 * T)
    put("small/berry_bush_full", 7 * T)
    put("small/mushroom_red", 6 * T + 6)
    put("small/flower_purple", 11 * T)
    put("small/grass_5", 10 * T + 8)
    put("small/flower_yellow", 10 * T)
    for i, c in enumerate(("wheat_4", "potato_4", "carrot_4", "pumpkin_4", "flax_4")):
        put(f"crops/{c}", (12 + i) * T)
    put("trees/oak_sapling_2", 17 * T)
    put("small/mushroom_brown_group", 11 * T + 6)
    put("small/flower_white", 19 * T)
    put("small/bush_small", 19 * T + 4)
    return im


def sheets(out):
    groups = {
        "sheet-trees-parts": sorted(n for n in glob.glob(f"{SP}/trees/*.png") if "full" not in n and "crown" not in n),
        "sheet-crowns": sorted(glob.glob(f"{SP}/trees/*crown*.png")),
        "sheet-trees-full": sorted(glob.glob(f"{SP}/trees/*full*.png")),
        "sheet-small": sorted(n for n in glob.glob(f"{SP}/small/*.png") if "sway" not in n),
        "sheet-crops": sorted(glob.glob(f"{SP}/crops/*.png")),
        "sheet-icons": sorted(glob.glob(f"{SP}/icons/*.png")),
    }
    for name, files in groups.items():
        k = 8 if name not in ("sheet-trees-full",) else 4
        ims = [scale_grid(Image.open(f), k) for f in files]
        cols = {"sheet-crops": 4, "sheet-trees-full": 5, "sheet-crowns": 4}.get(name, 6)
        cw = max(i.width for i in ims) + 12
        ch = max(i.height for i in ims) + 12
        rows = (len(ims) + cols - 1) // cols
        s = Image.new("RGBA", (cw * cols, ch * rows), rgba("#22202e"))
        for i, im in enumerate(ims):
            s.alpha_composite(im, ((i % cols) * cw + 6, (i // cols) * ch + 6 + (ch - 12 - im.height)))
        s.save(f"{out}/{name}.png")


def main():
    refs = [sys.argv[1]] if len(sys.argv) > 1 else [
        "/mnt/user-data/uploads/3e82973c-image.png",
        "/mnt/project-files/uploads/hearth/b73f45e5-3c35-4434-9139-700ea82a5b7c"]
    ref = next((r for r in refs if os.path.exists(r)), refs[0])
    out = sys.argv[2] if len(sys.argv) > 2 else "/mnt/project-files/previews/art-plants"
    os.makedirs(out, exist_ok=True)
    sc = scene()
    sc.resize((sc.width * 3, sc.height * 3), Image.NEAREST).save(f"{out}/scene.png")
    # compare: слева кусок референса 1:1, справа сцена ×3 (пиксель арта ≈ 3 px экрана в референсе)
    big = sc.resize((sc.width * 3, sc.height * 3), Image.NEAREST)
    if os.path.exists(ref):
        r = Image.open(ref).convert("RGBA")
        crop = r.crop((0, 0, 1010, 465))
        icons = r.crop((20, 855, 480, 925))
        biome = r.crop((900, 525, 1450, 710))
        W = crop.width + big.width + 30
        H = max(crop.height + icons.height + biome.height + 40, big.height + 20)
        c = Image.new("RGBA", (W, H), rgba("#22202e"))
        c.alpha_composite(crop, (10, 10))
        c.alpha_composite(icons, (10, crop.height + 20))
        c.alpha_composite(biome, (10, crop.height + icons.height + 30))
        c.alpha_composite(big, (crop.width + 20, 10))
        c.save(f"{out}/compare.png")
    sheets(out)
    # было / стало / референс: старые спрайты (если переданы третьим аргументом)
    old = sys.argv[3] if len(sys.argv) > 3 else None
    if old and os.path.exists(old) and os.path.exists(ref):
        was = scene(old)
        was = was.resize((was.width * 3, was.height * 3), Image.NEAREST)
        r = Image.open(ref).convert("RGBA").crop((0, 90, 1010, 465))
        W = max(big.width, r.width) * 2 + 30
        H = big.height + r.height + 30
        c = Image.new("RGBA", (W, H), rgba("#22202e"))
        c.alpha_composite(was, (10, 10))
        c.alpha_composite(big, (big.width + 20, 10))
        c.alpha_composite(r, (10, big.height + 20))
        tree = Image.open(ref).convert("RGBA").crop((900, 525, 1450, 710))
        c.alpha_composite(tree, (r.width + 20, big.height + 20))
        d = ImageDraw.Draw(c)
        for (x, y), t in (((20, 14), "BYLO / WAS"), ((big.width + 30, 14), "STALO / NOW"),
                          ((20, big.height + 24), "REFERENCE")):
            d.rectangle([x - 4, y - 2, x + 8 * len(t), y + 12], fill=(0, 0, 0, 160))
            d.text((x, y), t, fill=(255, 255, 255, 255))
        c.save(f"{out}/was-now-ref.png")


if __name__ == "__main__":
    main()
