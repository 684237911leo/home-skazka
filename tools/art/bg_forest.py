"""Леса для параллакса: дальний хвойный (силуэты в тумане) и ближний лиственный с хвоей.

python3 tools/art/bg_forest.py → assets/sprites/bg/forest_far.png, forest_near.png
"""
import math
from bg_palette import FOREST_FAR, FOREST_NEAR, FOG, mix, rgba
from bg_common import Canvas, despeckle, save, preview, seam, rng

FAR_W, FAR_H = 512, 64
NEAR_W, NEAR_H = 512, 80


def _ground(w, base, amp, k, ph):
    """Линия земли под лесом: плавные холмы, период делит ширину."""
    return [int(round(base + amp * math.sin(x / w * math.tau * k + ph) + amp * 0.5 * math.sin(x / w * math.tau * (k * 2 + 1) + ph * 2))) for x in range(w)]


def pine(c, cx, base, h, body, lit, dark=None):
    """Ель ярусами: края пилой (ярус расширяется на 1 px за 2 ряда, следующий начинается уже),
    левый край каждого яруса светлее, правый край — тень (если задана)."""
    top = base - h
    tiers = max(2, h // 6)
    tier_h = h / tiers
    for y in range(top, base + 1):
        k = y - top
        t = min(tiers - 1, int(k / tier_h))
        kt = k - t * tier_h
        half = int(t * 0.9 + kt * 0.9)  # ярус: расширяется ~1:1, следующий снова уже — пила
        if k < 2:
            half = 0
        for dx in range(-half, half + 1):
            col = body
            if dx <= -half + 1 and half >= 2:
                col = lit
            elif dark and dx >= half - 1 and half >= 2:
                col = dark
            c.set(cx + dx, y, col)


def make_far(seed=31):
    r = rng(seed)
    w, h = FAR_W, FAR_H
    c = Canvas(w, h)
    ground = _ground(w, 46, 3, 3, r.uniform(0, math.tau))
    # задний ряд: светлее, в дымке
    x = 0
    back = mix(FOREST_FAR[2], FOG[1], 0.45)
    back_lit = mix(FOREST_FAR[3], FOG[0], 0.45)
    while x < w:
        pine(c, x, ground[x % w] - 3, r.randint(14, 24), back, back_lit)
        x += r.randint(4, 8)
    for x in range(w):
        for y in range(ground[x] - 3, h):
            c.set(x, y, back)
    # передний ряд: темнее
    x = r.randint(0, 5)
    while x < w:
        pine(c, x, ground[x % w] + 2, r.randint(18, 32), FOREST_FAR[1], FOREST_FAR[2], FOREST_FAR[0])
        x += r.randint(6, 11)
    for x in range(w):
        for y in range(ground[x] + 2, h):
            c.set(x, y, FOREST_FAR[1])
    img = despeckle(c.img)
    _fog(img, [(ground_min(ground) + 4, FOG[1], 0.3), (ground_min(ground) + 10, FOG[1], 0.5), (ground_min(ground) + 15, FOG[0], 0.7)], r)
    return despeckle(img)


def ground_min(g):
    return min(g)


def _fog(img, levels, r):
    """Туман ступенями снизу; край ступени — пологая волна (ровная лесенка, без шума)."""
    w, h = img.size
    px = img.load()
    ph = r.uniform(0, math.tau)
    for x in range(w):
        wave = round(1.5 * math.sin(x / w * math.tau * 6 + ph) + math.sin(x / w * math.tau * 15 + ph * 3))
        for y0, col, t in levels:
            for y in range(max(0, y0 + wave), h):
                cur = px[x, y]
                if cur[3]:
                    px[x, y] = rgba(mix("#%02x%02x%02x" % cur[:3], col, t))


def _leafy(cx, cy, rad, ph, x, y):
    """Круг кроны с волнистым краем (пучки листвы по краю)."""
    dx, dy = x + 0.5 - cx, y + 0.5 - cy
    d = math.hypot(dx, dy)
    a = math.atan2(dy, dx)
    rr = rad * (1 + 0.13 * math.cos(5 * a + ph))
    return d <= rr


def crown(c, cx, base_y, size, r, pal):
    """Лиственная крона из 3–5 шаров с пучками листвы: у каждого пучка светлая шапка
    сверху слева и тёмный край снизу справа (кластеры 2–4 px). pal: [тень, основной, свет]."""
    blobs = []
    n = r.randint(3, 5)
    for i in range(n):
        ang = -math.pi / 2 + r.uniform(-1.3, 1.3)
        dist = size * r.uniform(0.2, 0.55) if i else 0
        rad = size * r.uniform(0.45, 0.62) if i else size * 0.62
        blobs.append((cx + math.cos(ang) * dist, base_y - size + math.sin(ang) * dist * 0.8, rad, r.uniform(0, math.tau)))
    blobs.sort(key=lambda b: b[1])
    for bx, by, rad, ph in blobs:
        inside = []
        for y in range(int(by - rad - 2), int(by + rad + 2)):
            for x in range(int(bx - rad - 2), int(bx + rad + 3)):
                if not _leafy(bx, by, rad, ph, x, y):
                    continue
                inside.append((x, y))
                # основа шара: верх-лево основной, низ-право тень
                if _leafy(bx - rad * 0.2, by - rad * 0.25, rad * 0.9, ph, x, y):
                    col = pal[1]
                else:
                    col = pal[0]
                c.set(x, y, col)
        # пучки листвы в верхней-левой части шара
        for _ in range(max(3, int(rad))):
            a = r.uniform(-math.pi, 0.4)
            d = r.uniform(0, rad * 0.65)
            px_, py_ = bx + math.cos(a) * d - rad * 0.15, by + math.sin(a) * d - rad * 0.15
            cr = r.uniform(2.2, 3.4)
            for y in range(int(py_ - cr - 1), int(py_ + cr + 2)):
                for x in range(int(px_ - cr - 1), int(px_ + cr + 2)):
                    if not _leafy(bx, by, rad, ph, x, y):
                        continue
                    if (x + 0.5 - px_ + 0.9) ** 2 + (y + 0.5 - py_ + 1.1) ** 2 <= (cr - 0.6) ** 2:
                        c.set(x, y, pal[2])
                    elif (x + 0.5 - px_) ** 2 + (y + 0.5 - py_) ** 2 <= cr * cr and (x + 0.5 > px_ or y + 0.5 > py_):
                        c.set(x, y, pal[0] if y + 0.5 > py_ + 1 and x + 0.5 > px_ else pal[1])
    return size


def make_near(seed=47):
    """Плотная опушка: задний ряд крон темнее, передний — светлее, ели торчат над кронами.
    Стволы видны только короткими кусками в просветах у земли."""
    r = rng(seed)
    w, h = NEAR_W, NEAR_H
    c = Canvas(w, h)
    ground = _ground(w, 66, 2, 4, r.uniform(0, math.tau))
    back_pal = [FOREST_NEAR[0], FOREST_NEAR[1], FOREST_NEAR[2]]
    pal = [FOREST_NEAR[1], FOREST_NEAR[2], FOREST_NEAR[3]]
    # 1) масса чащи под кронами
    for x in range(w):
        for y in range(ground[x] - 22 - round(2 * math.sin(x / w * math.tau * 23)), h):
            c.set(x, y, FOREST_NEAR[0])
    # 2) ели позади крон
    x = r.randint(0, 20)
    while x < w:
        pine(c, x, ground[x % w] - 4, r.randint(30, 44), FOREST_NEAR[1], FOREST_NEAR[2], FOREST_NEAR[0])
        x += r.randint(28, 60)
    # 3) задний ряд крон
    x = r.randint(0, 6)
    while x < w:
        s = r.randint(9, 16)
        crown(c, x, ground[x % w] - 8 - r.randint(0, 6), s, r, back_pal)
        x += r.randint(9, 15)
    # 4) передний ряд: стволы + кроны
    x = r.randint(4, 12)
    while x < w:
        s = r.choice((10, 12, 13, 15, 17, 19))
        g = ground[x % w]
        trunk = r.randint(4, 8) + (s - 10) // 2
        for y in range(g - trunk - s // 2, g + 1):
            c.set(x, y, FOREST_NEAR[0])
            c.set(x + 1, y, FOREST_NEAR[0])
        crown(c, x + 1, g - trunk + 2, s, r, pal)
        x += r.randint(14, 24)
    # 5) подлесок: кусты по низу
    x = 0
    while x < w:
        rad = r.randint(3, 6)
        g = ground[x % w]
        for yy in range(g - rad, g + 2):
            for xx in range(x - rad - 1, x + rad + 2):
                if (xx + 0.5 - x) ** 2 + ((yy + 0.5 - g) * 1.4) ** 2 <= rad * rad:
                    lit = (xx + 0.5 - x + 1.5) ** 2 + ((yy + 0.5 - g + 1.5) * 1.4) ** 2 <= (rad - 1.5) ** 2
                    c.set(xx, yy, FOREST_NEAR[2] if lit and yy < g - 1 else FOREST_NEAR[1])
        x += r.randint(5, 9)
    for x in range(w):
        for y in range(ground[x] + 1, h):
            c.set(x, y, FOREST_NEAR[0])
    return despeckle(c.img)


def main():
    far = make_far()
    save(far, "forest_far.png")
    seam(far, "forest_far_seam_x4.png")
    preview(far.crop((0, 0, 200, FAR_H)), "forest_far_x6.png", 6, bg=rgba("#a9cbe6"))
    near = make_near()
    save(near, "forest_near.png")
    seam(near, "forest_near_seam_x4.png")
    preview(near.crop((0, 0, 200, NEAR_H)), "forest_near_x6.png", 6, bg=rgba("#a9cbe6"))
    return far, near


if __name__ == "__main__":
    main()
