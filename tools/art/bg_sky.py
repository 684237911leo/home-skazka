"""Небо (7 плоских ступеней со стыками-«гребёнками»), пиксельное солнце и облака.

python3 tools/art/bg_sky.py → assets/sprites/bg/sky.png, sun.png, cloud_0..4.png, clouds.png
"""
import math
from bg_palette import SKY, SKY_HORIZON, CLOUD, SUN, rgba
from bg_common import Canvas, new, despeckle, save, preview, rng

SKY_W, SKY_H = 64, 240
# Высоты ступеней сверху вниз: у зенита шире, к горизонту уже.
BANDS = [30, 30, 30, 30, 30, 32, 34, 24]


def make_sky():
    c = Canvas(SKY_W, SKY_H)
    cols = SKY + [SKY_HORIZON]
    edges = []
    y = 0
    for i, h in enumerate(BANDS):
        for yy in range(y, min(y + h, SKY_H)):
            for x in range(SKY_W):
                c.set(x, yy, cols[i])
        y += h
        edges.append(y)
    # Стык ступеней: верхний тон заходит вниз «зубцами» 4 px через 4 px
    # в 2 ряда (второй ряд реже) — ровная линейная фактура без шума.
    for i, e in enumerate(edges[:-1]):
        up = cols[i]
        sh = (i * 2) % 8
        for x in range(SKY_W):
            if (x + sh) % 8 < 4:
                c.set(x, e, up)
            if (x + sh) % 16 < 4:
                c.set(x, e + 1, up)
    return c.img


def _disc(cx, cy, r, x, y):
    return (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r


def make_sun(d=28):
    """Диск d px, 3 тона, два ступенчатых ореола (полупрозрачные, чтобы лечь на любую ступень неба)."""
    size = d + 16
    img = new(size, size)
    px = img.load()
    cx = cy = size / 2
    r = d / 2
    for y in range(size):
        for x in range(size):
            if _disc(cx, cy, r, x, y):
                # свет сверху слева: центр смещён к верху-левому краю
                if _disc(cx - 3, cy - 3, r - 6, x, y):
                    col = SUN[4]
                elif _disc(cx - 1, cy - 1, r - 2, x, y):
                    col = SUN[3]
                else:
                    col = SUN[2]
                px[x, y] = rgba(col)
            elif _disc(cx, cy, r + 3, x, y):
                px[x, y] = rgba("#eaf6ff", 110)
            elif _disc(cx, cy, r + 7, x, y):
                px[x, y] = rgba("#eaf6ff", 46)
    return despeckle(img, passes=4, wrap=False)


# Облака: (ширина, высота, затравка). Плоское дно, пухлый верх.
CLOUDS = [(32, 16, 1), (48, 20, 2), (64, 26, 3), (80, 32, 4), (96, 40, 5)]


def make_cloud(w, h, seed):
    """Пухлое облако: ряд шаров по плоскому дну, в середине крупнее, по краям мельче.
    У каждого шара белая «шапка» сверху слева; передние шары перекрывают задние,
    и граница белого с основным тоном рисует пухлость. Дно — плоская полоса тени."""
    r = rng(seed * 131 + 7)
    c = Canvas(w, h, wrap=False)
    base = h - 1
    puffs = []
    n = max(3, round(w / 13)) | 1
    for i in range(n):
        t = (i + 0.5) / n
        bump = math.sin(t * math.pi) ** 0.7
        alt = 1.0 if i % 2 == 0 else 0.78  # чередование крупных и мелких шаров даёт зубцы на силуэте
        top = (h - 1) * (0.40 + 0.60 * bump) * alt + r.uniform(-1.0, 0.5)  # высота шара над дном
        rad = max(top / 2 + 1.0, min(top * 0.62, w / n * 1.05)) + r.uniform(0, 0.5)
        cy = base - top + rad
        puffs.append([t, rad, cy])
    lo = puffs[0][1] - 1
    hi = w - puffs[-1][1] + 1
    for p in puffs:
        p[0] = lo + (hi - lo) * p[0] + r.uniform(-1.0, 1.0)
    # тело облака под шарами: плоское дно на всю ширину между крайними шарами
    body = (h - 1) * 0.42
    for x in range(int(puffs[0][0]), int(puffs[-1][0]) + 1):
        for y in range(int(base - body), base + 1):
            c.set(x, y, CLOUD[1])
    # сначала высокие (дальние), потом нижние — они ложатся поверх
    order = sorted(range(n), key=lambda k: puffs[k][2] - puffs[k][1])
    for k in order:
        cx, rad, cy = puffs[k]
        for y in range(h):
            for x in range(w):
                if y > base or not _disc(cx, cy, rad, x, y):
                    continue
                if y < min(cy + rad * 0.15, base - h * 0.34) + max(0.0, 1 - ((x + 0.5 - cx) / rad) ** 2) * h * 0.14 and _disc(cx - rad * 0.22, cy - rad * 0.30, rad * 0.74, x, y):
                    col = CLOUD[2]
                elif _disc(cx - rad * 0.10, cy - rad * 0.14, rad * 0.97, x, y):
                    col = CLOUD[1]
                else:
                    col = CLOUD[0]
                c.set(x, y, col)
    # плоское дно: тень 2–4 px, высота меняется плавно по шарам (без «сосулек»)
    shade_h = max(2, h // 8)
    for x in range(w):
        k = min(range(n), key=lambda q: abs(puffs[q][0] - x))
        sh = shade_h + (1 if k % 2 else 0)
        for y in range(base - sh + 1, base + 1):
            if c.get(x, y)[3]:
                c.set(x, y, CLOUD[0])
    return despeckle(c.img, wrap=False)


CLOUDS_W, CLOUDS_H = 1024, 96
# Раскладка облаков на ленте: (индекс спрайта, x, y верхнего края).
CLOUD_LAYOUT = [(3, 24, 26), (0, 150, 8), (1, 214, 50), (2, 380, 20), (0, 500, 58),
                (4, 600, 6), (1, 760, 44), (0, 880, 16), (2, 930, 54)]


def make_clouds_strip(sprites):
    strip = new(CLOUDS_W, CLOUDS_H)
    for i, x, y in CLOUD_LAYOUT:
        s = sprites[i]
        strip.alpha_composite(s.crop((0, 0, min(s.width, CLOUDS_W - x), s.height)), (x, y))
        if x + s.width > CLOUDS_W:  # заворот через правый край
            strip.alpha_composite(s.crop((CLOUDS_W - x, 0, s.width, s.height)), (0, y))
    return strip


def main():
    sky = make_sky()
    save(sky, "sky.png")
    preview(sky, "sky_x4.png", 4)
    sun = make_sun()
    save(sun, "sun.png")
    preview(sun, "sun_x8.png", 8, bg=rgba(SKY[3]))
    sprites = []
    for i, (w, h, s) in enumerate(CLOUDS):
        im = make_cloud(w, h, s)
        sprites.append(im)
        save(im, f"cloud_{i}.png")
        preview(im, f"cloud_{i}_x8.png", 8, bg=rgba(SKY[2]))
    strip = make_clouds_strip(sprites)
    save(strip, "clouds.png")
    return sky, sun, sprites, strip


if __name__ == "__main__":
    main()
