"""Тестовая сцена фона для самопроверки (не для игры).

Собирает все слои как в игре (вид 427×240 мировых px, ZOOM 3 → 1280×720),
с землёй и героем из текущей игры, и кладёт рядом сцену из референса в том же
масштабе пикселя. Также сцена со сдвигом камеры (проверка параллакса и шва).

python3 tools/art/bg_scene.py [референс.png] → $BG_PREVIEW/scene.png, scene_pan.png, compare.png
"""
import os
import sys
from PIL import Image

from bg_common import OUT, PREVIEW, ROOT

VIEW_W, VIEW_H = 427, 240
ZOOM = 3
GROUND_Y = 172  # верх травы на экране у старта (как в снимке игры)

# Слои: файл, коэффициент параллакса, низ слоя относительно верха травы (px мира).
LAYERS = [
    ("clouds.png", 0.05, None),
    ("mountains_far.png", 0.10, -24),
    ("mountains_near.png", 0.25, -14),
    ("forest_far.png", 0.45, 2),
    ("forest_near.png", 0.65, 14),
]
CLOUDS_TOP = 6
SUN_POS = (292, 10)
REF = "/mnt/project-files/uploads/hearth/b73f45e5-3c35-4434-9139-700ea82a5b7c"
SURFACE = "/mnt/project-files/previews/round-5/surface.png"


def layer_top(name, bottom):
    im = Image.open(os.path.join(OUT, name))
    return im, GROUND_Y + bottom - im.height


def ground_strip():
    """Земля из снимка текущей игры (пиксели мира, без кнопок интерфейса)."""
    s = Image.open(SURFACE).convert("RGBA")
    world = Image.new("RGBA", (VIEW_W, VIEW_H))
    sp, wp = s.load(), world.load()
    for y in range(VIEW_H):
        for x in range(VIEW_W):
            wp[x, y] = sp[min(x * 3 + 1, s.width - 1), min(y * 3 + 1, s.height - 1)]
    piece = world.crop((90, GROUND_Y, 360, VIEW_H))
    strip = Image.new("RGBA", (VIEW_W, VIEW_H - GROUND_Y))
    x = 0
    while x < VIEW_W:
        strip.paste(piece, (x, 0))
        x += piece.width
    return strip


def hero():
    sheet = Image.open(os.path.join(ROOT, "assets", "sprites", "hero.png"))
    return sheet.crop((0, 0, 44, 56))


def compose(cam_x=0):
    scene = Image.new("RGBA", (VIEW_W, VIEW_H))
    sky = Image.open(os.path.join(OUT, "sky.png"))
    for x in range(0, VIEW_W, sky.width):
        scene.alpha_composite(sky, (x, 0))
    scene.alpha_composite(Image.open(os.path.join(OUT, "sun.png")), SUN_POS)
    for name, k, bottom in LAYERS:
        im = Image.open(os.path.join(OUT, name))
        top = CLOUDS_TOP if bottom is None else GROUND_Y + bottom - im.height
        off = int(cam_x * k) % im.width
        x = -off
        while x < VIEW_W:
            if x + im.width > 0:
                src = im.crop((max(0, -x), 0, min(im.width, VIEW_W - x), im.height))
                scene.alpha_composite(src, (max(0, x), top))
            x += im.width
        # заливка под слоем его нижним рядом (как ColorRect в игре)
        if bottom is not None:
            for yy in range(top + im.height, VIEW_H):
                for xx in range(VIEW_W):
                    c = im.getpixel(((xx + off) % im.width, im.height - 1))
                    if c[3]:
                        scene.putpixel((xx, yy), c)
    scene.alpha_composite(ground_strip(), (0, GROUND_Y))
    h = hero()
    scene.alpha_composite(h, (192, GROUND_Y - h.height))
    return scene


def cave_scene():
    """Макет пещеры: снимок текущей игры, где почти чёрный фон заменён тайлом cave_bg."""
    shot = Image.open(SURFACE.replace("surface", "cave")).convert("RGBA")
    tile = Image.open(os.path.join(OUT, "cave_bg.png")).convert("RGBA")
    out = Image.new("RGBA", (VIEW_W, VIEW_H))
    sp, op, tp = shot.load(), out.load(), tile.load()
    for y in range(VIEW_H):
        for x in range(VIEW_W):
            c = sp[min(x * 3 + 1, shot.width - 1), min(y * 3 + 1, shot.height - 1)]
            op[x, y] = tp[x % tile.width, y % tile.height] if max(c[:3]) <= 12 else c
    return out.resize((VIEW_W * ZOOM, VIEW_H * ZOOM), Image.NEAREST).crop((0, 0, 1280, 720))


def main():
    os.makedirs(PREVIEW, exist_ok=True)
    s = compose(0)
    big = s.resize((VIEW_W * ZOOM, VIEW_H * ZOOM), Image.NEAREST).crop((0, 0, 1280, 720))
    big.save(os.path.join(PREVIEW, "scene.png"))
    compose(700).resize((VIEW_W * ZOOM, VIEW_H * ZOOM), Image.NEAREST).crop((0, 0, 1280, 720)).save(os.path.join(PREVIEW, "scene_pan.png"))
    cave_scene().save(os.path.join(PREVIEW, "cave_scene.png"))
    ref_path = sys.argv[1] if len(sys.argv) > 1 else REF
    if os.path.exists(ref_path):
        ref = Image.open(ref_path).convert("RGBA").crop((0, 0, 1010, 460))
        # одинаковая высота кадра 720 (герой и горизонт в сопоставимом масштабе)
        k = 720 / ref.height
        ref = ref.resize((round(ref.width * k), round(ref.height * k)), Image.NEAREST)
        comp = Image.new("RGBA", (1280 + ref.width + 20, 720), (24, 24, 32, 255))
        comp.alpha_composite(big, (0, 0))
        comp.alpha_composite(ref, (1300, 0))
        comp.save(os.path.join(PREVIEW, "compare.png"))


if __name__ == "__main__":
    main()
