"""Рисование кадров эффектов точка за точкой (тред 1-15).

Каждая функция возвращает список кадров PIL.Image RGBA одного размера.
Альфа только 0 или 255, кроме свечения (glow).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from PIL import Image  # noqa: E402

from fx_palette import FX, CHIP_MATERIALS  # noqa: E402
from palette import RAMPS  # noqa: E402
from plants_palette import FOLIAGE_OAK, FOLIAGE_APPLE, BARK, WOOD_CUT  # noqa: E402


def rgba(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def put(img, x, y, col):
    x, y = int(x), int(y)
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), rgba(col) if isinstance(col, str) else col)


def get_a(img, x, y):
    if 0 <= x < img.width and 0 <= y < img.height:
        return img.getpixel((x, y))[3]
    return 0


def draw_map(img, rows, ramp, x0=0, y0=0, flip=False):
    """Карта цифр: '1'..'9' -> ramp[d-1], '.' пусто."""
    w = max(len(r) for r in rows)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in ". ":
                continue
            xx = (w - 1 - x) if flip else x
            put(img, x0 + xx, y0 + y, ramp[int(ch) - 1])


def outline(img, col, diagonal=False):
    src = img.copy()
    dirs = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    if diagonal:
        dirs += [(1, 1), (-1, -1), (1, -1), (-1, 1)]
    for y in range(img.height):
        for x in range(img.width):
            if get_a(src, x, y):
                continue
            if any(get_a(src, x + dx, y + dy) for dx, dy in dirs):
                put(img, x, y, col)
    return img


def hash01(*k):
    """Детерминированное «случайное» 0..1 по целым ключам."""
    v = 0
    for i in k:
        v = (v * 1103515245 + int(i) * 2654435761 + 12345) & 0xFFFFFFFF
    v ^= v >> 13
    v = (v * 0x5BD1E995) & 0xFFFFFFFF
    v ^= v >> 15
    return (v & 0xFFFF) / 65535.0


def puff(img, cx, cy, r, ramp, hole_cut=0.0, seed=0):
    """Клуб пыли/дыма: круг, свет сверху слева, тень снизу справа.
    hole_cut > 0 выедает крупные куски (рассеивание), а не отдельные пиксели."""
    if r <= 0.3:
        return
    n = len(ramp)
    ri = int(math.ceil(r)) + 1
    for y in range(int(cy) - ri, int(cy) + ri + 1):
        for x in range(int(cx) - ri, int(cx) + ri + 1):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            d = math.hypot(dx, dy)
            if d > r:
                continue
            if hole_cut > 0:
                # дыры кластерами 2×2: решение по ячейке, не по пикселю
                if hash01(x // 2, y // 2, seed) < hole_cut:
                    continue
            lit = (-dx - dy) / (r * 1.414)  # -1..1, +1 = сверху слева
            k = 0.55 + 0.5 * lit - 0.25 * (d / r) ** 3
            idx = max(0, min(n - 1, int(round(k * (n - 1)))))
            put(img, x, y, ramp[idx])


# --- крошки копания -----------------------------------------------------------

CHIP_SHAPES = [
    [".54.", "5432", "4321", ".21."],
    ["54..", "432.", "3321", ".21."],
    ["54.", "431", ".1."],
    ["543", "321"],
    ["53", "31"],
    ["4.", "21"],
]


def chips(material):
    main, extra = CHIP_MATERIALS[material]
    frames = []
    for shape in CHIP_SHAPES:
        im = new(4, 4)
        draw_map(im, shape, main)
        frames.append(im)
    if extra:
        for shape in (CHIP_SHAPES[0], CHIP_SHAPES[2], CHIP_SHAPES[4]):
            im = new(4, 4)
            draw_map(im, shape, extra)
            frames.append(im)
    return frames


# --- пыль ---------------------------------------------------------------------

def block_break():
    """Облако пыли при сломе блока: 6 кадров 24×24."""
    ramp = FX["DUST"]
    frames = []
    radii = [3.2, 4.6, 5.2, 5.0, 4.2, 3.0]
    dist = [1.5, 3.5, 5.0, 6.2, 7.2, 8.0]
    cuts = [0, 0, 0.08, 0.3, 0.5, 0.68]
    shift = [0, 0, 1, 1, 2, 2]  # к концу пыль светлее и реже
    for f in range(6):
        im = new(24, 24)
        rp = ramp[shift[f]:] if shift[f] else ramp
        for k in range(5):
            a = -math.pi / 2 + k * 2 * math.pi / 5 + 0.3
            cx = 12 + math.cos(a) * dist[f]
            cy = 12.5 + math.sin(a) * dist[f] * 0.85 - f * 0.4
            r = radii[f] * (0.85 if k % 2 else 1.0)
            puff(im, cx, cy, r, rp, cuts[f], seed=k + 7)
        if f < 3:
            puff(im, 12, 12.5 - f * 0.3, radii[f] * 0.9, rp, 0, 0)
        if f >= 3:  # отдельные крупинки, разлетающиеся наружу
            for k in range(6):
                a = k * math.pi / 3 + 0.5
                d = dist[f] + 3
                put(im, 12 + math.cos(a) * d, 12 + math.sin(a) * d, ramp[3 + (k % 2)])
        frames.append(im)
    return frames


def land_dust():
    """Пыль приземления: 5 кадров 32×8, клубы расходятся влево и вправо по земле."""
    ramp = FX["DUST"]
    frames = []
    for f in range(5):
        im = new(32, 8)
        cut = [0, 0, 0.15, 0.4, 0.62][f]
        rp = ramp[1:] if f >= 2 else ramp
        for side in (-1, 1):
            x = 16 + side * (3 + f * 2.6)
            r = [2.6, 3.2, 3.2, 2.7, 2.0][f]
            puff(im, x, 7.6 - r * 0.8, r, rp, cut, seed=side + 3)
            x2 = 16 + side * (1 + f * 1.4)
            r2 = [1.8, 2.2, 2.0, 1.5, 0.9][f]
            puff(im, x2, 7.6 - r2 * 0.7 - f * 0.3, r2, rp, cut, seed=side + 9)
        frames.append(im)
    return frames


def step_dust():
    """Пылинка шага: 3 кадра 8×6, клуб за пяткой (позади — слева)."""
    ramp = FX["DUST"]
    frames = []
    for f in range(3):
        im = new(8, 6)
        r = [1.6, 2.2, 1.9][f]
        puff(im, 4.5 - f * 0.8, 5.6 - r * 0.8 - f * 0.4, r, ramp[f:], [0, 0.1, 0.5][f], seed=f)
        if f >= 1:
            put(im, 6 - f, 5, ramp[3])
        frames.append(im)
    return frames


# --- искры и вспышки ---------------------------------------------------------

def _ray(im, cx, cy, dx, dy, r0, r1, cols):
    """Луч от r0 до r1 (включительно), цвет по длине от cols[0] (у центра) к cols[-1]."""
    n = r1 - r0 + 1
    for i in range(n):
        t = i / max(1, n - 1)
        c = cols[min(len(cols) - 1, int(t * len(cols)))]
        put(im, cx + dx * (r0 + i), cy + dy * (r0 + i), c)


def hit_spark():
    """Искра удара: 4 кадра 16×16, центр (7, 7)."""
    s = FX["SPARK"]
    W = s[3]
    frames = []
    cx = cy = 7
    orth = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    diag = [(1, 1), (-1, -1), (1, -1), (-1, 1)]
    # кадр 0: плотная белая звезда
    im = new(16, 16)
    for d in orth:
        _ray(im, cx, cy, *d, 1, 3, [W, s[2], s[1]])
    for d in diag:
        _ray(im, cx, cy, *d, 1, 1, [s[2]])
    put(im, cx, cy, W)
    frames.append(outline(im, s[0]))
    # кадр 1: длинные лучи
    im = new(16, 16)
    for d in orth:
        _ray(im, cx, cy, *d, 1, 6, [W, W, s[2], s[2], s[1], s[1]])
    for d in diag:
        _ray(im, cx, cy, *d, 1, 4, [W, s[2], s[1], s[0]])
    put(im, cx, cy, W)
    frames.append(im)
    # кадр 2: лучи оторвались от центра
    im = new(16, 16)
    for d in orth:
        _ray(im, cx, cy, *d, 4, 7, [s[2], s[1], s[1], s[0]])
    for d in diag:
        _ray(im, cx, cy, *d, 3, 5, [s[2], s[1], s[0]])
    frames.append(im)
    # кадр 3: угасающие точки
    im = new(16, 16)
    for d in orth:
        put(im, cx + d[0] * 7, cy + d[1] * 7, s[1])
    for d in diag:
        put(im, cx + d[0] * 5, cy + d[1] * 5, s[0])
    frames.append(im)
    return frames


def pickup_sparkle():
    """Блеск подбора: 4 кадра 9×9, центр (4, 4)."""
    g = FX["GLORY"]
    frames = []
    arms = [1, 3, 4, 2]
    for f in range(4):
        im = new(9, 9)
        for d in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
            _ray(im, 4, 4, *d, 1, arms[f], [g[5], g[4], g[3], g[2]][: max(1, arms[f])])
        if f in (1, 2):
            for d in [(1, 1), (-1, -1), (1, -1), (-1, 1)]:
                put(im, 4 + d[0], 4 + d[1], g[3] if f == 1 else g[2])
        put(im, 4, 4, g[5] if f < 3 else g[4])
        frames.append(im)
    return frames


def _star4(im, cx, cy, size, ramp):
    """Маленькая четырёхлучевая звёздочка."""
    put(im, cx, cy, ramp[-1])
    for d in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
        for i in range(1, size + 1):
            put(im, cx + d[0] * i, cy + d[1] * i, ramp[-2] if i == 1 else ramp[-3])


def level_up():
    """Повышение навыка: 10 кадров 48×48. Центр кольца (24, 30); луч света вверх."""
    g = FX["GLORY"]
    frames = []
    cx, cy = 24, 30
    for f in range(10):
        im = new(48, 48)
        # столб света вверх: узкий, светлеет к центру, гаснет к концу
        beam_h = [0, 6, 14, 22, 28, 30, 30, 26, 18, 8][f]
        beam_w = [0, 1, 2, 2, 2, 2, 1, 1, 1, 0][f]
        for y in range(cy - beam_h, cy):
            t = (cy - y) / max(1, beam_h)
            for x in range(cx - beam_w, cx + beam_w + 1):
                if beam_w == 0:
                    continue
                c = g[5] if x == cx and t < 0.7 else (g[4] if abs(x - cx) < beam_w else g[3])
                if t > 0.85:
                    c = g[3]
                put(im, x, y, c)
        # ядро-вспышка
        core = [3, 5, 4, 2, 1, 0, 0, 0, 0, 0][f]
        if core:
            for y in range(cy - core, cy + core + 1):
                for x in range(cx - core, cx + core + 1):
                    d = abs(x - cx) + abs(y - cy)
                    if d <= core:
                        put(im, x, y, g[5] if d < core - 1 else g[4])
        # кольцо (эллипс сплюснутый — лежит на земле)
        rr = [0, 0, 6, 9, 12, 15, 17, 19, 20, 21][f]
        if rr:
            thick = [0, 0, 2, 2, 2, 2, 1, 1, 1, 1][f]
            broken = f >= 7
            for i in range(int(rr * 8)):
                a = i / (rr * 8) * 2 * math.pi
                if broken and (int(a / (2 * math.pi) * 16) % 2 == f % 2):
                    continue
                for k in range(thick):
                    x = cx + math.cos(a) * (rr - k)
                    y = cy + math.sin(a) * (rr - k) * 0.45
                    c = g[4] if k == 0 else g[3]
                    if f >= 8:
                        c = g[3] if k == 0 else g[2]
                    put(im, round(x), round(y), c)
        # звёздочки поднимаются по краям
        if 3 <= f <= 9:
            for k, (sx, sy0) in enumerate([(-14, 0), (13, -3), (-7, -6), (9, -9), (0, -4)]):
                y = cy + sy0 - (f - 3) * 3 - k
                size = 2 if (f + k) % 3 else 1
                if f == 9 and k % 2:
                    continue
                _star4(im, cx + sx, y, size if f < 8 else 1, g)
        frames.append(im)
    return frames


# --- огонь --------------------------------------------------------------------

def _flame(im, cx, base_y, half, hmax, t, n, ramp, seed=0, tongues=True):
    """Пламя столбцами: высота столбца по профилю и синусам, ядро светлее.
    t/n — фаза цикла, цикл без рывка."""
    ph = 2 * math.pi * t / n
    heights = {}
    for x in range(int(cx - half - 1), int(cx + half + 2)):
        dx = (x + 0.5 - cx) / half
        if abs(dx) >= 1:
            continue
        p = (1 - dx * dx) ** 0.8
        m = 0.78 + 0.16 * math.sin(ph + x * 1.3 + seed) + 0.1 * math.sin(2 * ph - x * 2.1 + seed)
        if tongues:
            m += 0.22 * max(0.0, math.sin(ph * 1 + x * 2.6 + seed * 2)) * (abs(dx) < 0.7)
        heights[x] = max(1, int(round(hmax * p * m)))
    for x, h in heights.items():
        dx = abs((x + 0.5 - cx) / half)
        for i in range(h):
            y = base_y - i
            r = i / h
            core = 1.0 - dx * 1.15 - r * 0.95
            if core > 0.55:
                idx = 5
            elif core > 0.33:
                idx = 4
            elif core > 0.12:
                idx = 3
            elif core > -0.15:
                idx = 2
            else:
                idx = 1
            if i == h - 1:
                idx = min(idx, 2)
            put(im, x, y, ramp[idx])
    # оторвавшиеся язычки летят вверх и исчезают за цикл
    for k in range(2):
        life = (t + k * n // 2) % n
        x = int(cx + (-2 if k else 2) * half / 3 + math.sin(ph + k) * 1.2)
        top = base_y - int(hmax * 0.9)
        y = top - life
        if life < n - 1:
            put(im, x, y, ramp[3] if life < n // 2 else ramp[2])
            if life < 2:
                put(im, x, y + 1, ramp[2])


def campfire():
    """Костёр: 6 кадров 24×24. Поленья крест-накрест, угли, пламя. Низ на y=23."""
    fire = FX["FIRE"]
    bark = BARK
    cut = WOOD_CUT
    frames = []
    for t in range(6):
        im = new(24, 24)
        # пламя
        _flame(im, 12, 19, 6.5, 15, t, 6, fire, seed=0.7)
        # два наклонных полена (крест) — поверх основания пламени
        logs = [
            "..........................",
        ]
        del logs
        for i in range(16):  # полено слева-вниз -> вправо-вверх
            x = 4 + i
            y = 22 - i // 4
            for k, c in enumerate([bark[4], bark[3], bark[2], bark[1]]):
                put(im, x, y - 1 + k - 1, c) if k else put(im, x, y - 2, bark[4])
        for i in range(16):  # полено справа-вниз -> влево-вверх
            x = 19 - i
            y = 22 - i // 4
            for k, c in enumerate([bark[3], bark[2], bark[1], bark[0]]):
                put(im, x, y - 2 + k, c)
        # срезы торцов светлым деревом
        for (x, y) in [(3, 20), (3, 21), (20, 20), (20, 21)]:
            put(im, x, y, cut[3])
        put(im, 3, 22, cut[1])
        put(im, 20, 22, cut[1])
        # угли между поленьями мерцают
        for k, x in enumerate(range(8, 16)):
            v = 0.5 + 0.5 * math.sin(2 * math.pi * t / 6 + k * 1.9)
            put(im, x, 22, fire[4] if v > 0.66 else (fire[3] if v > 0.33 else fire[2]))
            if k % 3 == 1:
                put(im, x, 23, fire[1])
        # контур снизу и по бокам поленьев
        frames.append(outline(im, RAMPS["OUTLINE"][1]))
    return frames


def glow(size, color, bands=((1.0, 40), (0.68, 70), (0.4, 105))):
    """Свечение: ступенчатые круги (полупрозрачность разрешена). Для смешивания add."""
    im = new(size, size)
    c = size / 2
    for y in range(size):
        for x in range(size):
            d = math.hypot(x + 0.5 - c, y + 0.5 - c) / c
            a = 0
            for r, al in bands:
                if d <= r:
                    a = al
            if a:
                im.putpixel((x, y), rgba(color, a))
    return [im]


def embers():
    """Уголёк/искра от огня: 4 кадра 2×2 по возрасту (яркий -> тёмный)."""
    s = FX["SPARK"]
    f = FX["FIRE"]
    frames = []
    for cols in ([s[3], s[2], s[2], s[1]], [s[2]], [s[1]], [f[1]]):
        im = new(2, 2)
        if len(cols) == 4:
            for i, c in enumerate(cols):
                put(im, i % 2, i // 2, c)
        else:
            put(im, 0, 0, cols[0])
        frames.append(im)
    return frames


# --- дым ----------------------------------------------------------------------

def smoke():
    """Клуб дыма 8×8, 4 фазы: плотный тёмный -> большой светлый -> рваный."""
    s = FX["SMOKE"]
    frames = []
    spec = [(2.2, s[1:5], 0), (3.0, s[1:6], 0), (3.7, s[2:6], 0.12), (3.7, s[3:6], 0.5)]
    for i, (r, rp, cut) in enumerate(spec):
        im = new(8, 8)
        puff(im, 4, 4.2, r, rp, cut, seed=i * 5 + 1)
        if i >= 2:
            puff(im, 5.2, 3.0, r * 0.55, rp, cut, seed=i * 5 + 2)
        frames.append(im)
    return frames


# --- сон, лечение, еда --------------------------------------------------------

Z5 = ["11111", "...1.", "..1..", ".1...", "11111"]
Z7 = ["1111111", ".....1.", "....1..", "...1...", "..1....", ".1.....", "1111111"]
Z9 = ["111111111", "111111111", "......11.", ".....11..", "....11...", "...11....",
      "..11.....", "111111111", "111111111"]


def sleep_z():
    """Буквы «Z» трёх размеров (кадры 0..2 = мал..вел), ячейка 11×11."""
    d = FX["DREAM"]
    frames = []
    for rows in (Z5, Z7, Z9):
        im = new(11, 11)
        h = len(rows)
        off = (11 - h) // 2
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch == "1":
                    c = d[4] if y < h / 3 else (d[3] if y < h * 2 / 3 else d[2])
                    put(im, off + x, off + y, c)
        frames.append(outline(im, d[0]))
    return frames


def heal_bits():
    """Лечение: большой крест, малый крест, точка. Ячейка 7×7."""
    hh = FX["HEAL"]
    frames = []
    im = new(7, 7)
    draw_map(im, [".....", "..5..", ".545.", "..3..", "....."], hh, 1, 1)
    for x, y in [(2, 3), (3, 2), (4, 3), (3, 4), (3, 3)]:
        pass
    im = new(7, 7)
    draw_map(im, ["..5..", "..4..", "55443", "..3..", "..3.."], hh, 1, 1)
    frames.append(outline(im, hh[0]))
    im = new(7, 7)
    draw_map(im, [".5.", "543", ".3."], hh, 2, 2)
    frames.append(outline(im, hh[0]))
    im = new(7, 7)
    draw_map(im, ["54", "43"], hh, 2, 2)
    frames.append(im)
    return frames


def crumbs():
    """Крошки еды: 4 формы в ячейке 3×3."""
    c = FX["CRUMB"]
    frames = []
    for rows in (["45.", "32."], ["54", "21"], ["43"], ["5"], [".4.", "432"]):
        im = new(3, 3)
        draw_map(im, rows, c)
        frames.append(im)
    return frames


# --- вода ---------------------------------------------------------------------

def _drop(im, x, y, w, ramp):
    """Капля: 2×2 (свет сверху слева) или 1 пиксель."""
    x, y = int(round(x)), int(round(y))
    if w >= 2:
        put(im, x, y, ramp[5])
        put(im, x + 1, y, ramp[4])
        put(im, x, y + 1, ramp[3])
        put(im, x + 1, y + 1, ramp[2])
    else:
        put(im, x, y, ramp[4])


def water_splash():
    """Брызги лейки: 6 кадров 16×12, низ — поверхность земли (y=11)."""
    w = FX["WATER"]
    frames = []
    drops = [(-1.9, 4.2), (-1.1, 5.6), (-0.4, 6.6), (0.5, 6.4), (1.2, 5.4), (2.0, 4.0)]
    for f in range(6):
        im = new(16, 12)
        t = (f + 1) * 0.55
        for k, (vx, vy) in enumerate(drops):
            x = 7.5 + vx * t * 1.15
            y = 10.5 - (vy * t - 1.35 * t * t)
            if y > 11.5:
                continue
            _drop(im, x, y, 2 if f < 3 and k % 2 == 0 else 1, w)
        # лужица-всплеск у земли первые кадры
        if f < 3:
            for x in range(5 - f, 11 + f):
                put(im, x, 11, w[3] if (x + f) % 3 else w[4])
            if f < 2:
                for x in range(6, 10):
                    put(im, x, 10, w[2] if f == 0 else w[3])
        frames.append(im)
    return frames


def water_stream():
    """Струя лейки: 6 кадров 16×16 по кругу. Носик в (0, 1), струя дугой вправо-вниз."""
    w = FX["WATER"]
    frames = []
    for f in range(6):
        im = new(16, 16)
        # ровный тонкий стержень струи
        for i in range(40):
            s = i / 39
            x = 0.5 + 9.0 * s
            y = 1.0 + 14.5 * s * s
            put(im, x, y, w[2])
        # бегущие светлые блики вдоль струи — дают движение, цикл без рывка
        for k in range(3):
            s0 = ((f / 6) + k / 3) % 1.0
            for j in range(3):
                s = s0 + j * 0.03
                if s > 1:
                    continue
                x = 0.5 + 9.0 * s
                y = 1.0 + 14.5 * s * s
                put(im, x, y, w[4] if j < 2 else w[3])
        # отрывающиеся капли у конца
        for k in range(2):
            life = (f + k * 3) % 6
            x = 10 + k * 2 + life * 0.6
            y = 11 + life * 1.0
            if y < 16:
                put(im, x, y, w[4] if life < 3 else w[3])
        frames.append(im)
    return frames


# --- листья, портал, прах -----------------------------------------------------

LEAF_SHAPES = [
    ["...45", ".4553", "4553.", "332.."],
    [".45.", "4553", "3542", ".21."],
    ["..455.", "45553.", "2332.."],
    [".5.", "454", "343", ".2."],
]
LEAF_RAMPS = [
    FOLIAGE_OAK[1:6],
    FOLIAGE_OAK[0:5],
    FOLIAGE_APPLE[1:6],
    ["#3a3214", "#6a6a1e", "#a0a62a", "#d0d24a", "#f4ec90"],
]


def leaves():
    """4 вида листьев, у каждого 2 кадра (прямо и зеркально): кадр = вид*2 + поворот. Ячейка 6×6."""
    frames = []
    for shape, rp in zip(LEAF_SHAPES, LEAF_RAMPS):
        for flip in (False, True):
            im = new(6, 6)
            h = len(shape)
            draw_map(im, shape, rp, 0, (6 - h) // 2, flip)
            frames.append(im)
    return frames


def portal_bits():
    """4 вида искр портала, ячейка 5×5."""
    p = FX["PORTAL"]
    c = FX["PORTAL_CYAN"]
    frames = []
    im = new(5, 5)
    _star4(im, 2, 2, 2, p)
    frames.append(im)
    im = new(5, 5)
    _star4(im, 2, 2, 1, c)
    frames.append(im)
    im = new(5, 5)
    draw_map(im, ["45", "34"], p, 1, 1)
    frames.append(im)
    im = new(5, 5)
    put(im, 2, 2, c[3])
    put(im, 2, 3, c[2])
    frames.append(im)
    return frames


def ash_grains():
    """Прах зомби: крупинки 3×3, 2×2, 2×1, 1×1."""
    a = FX["ASH"]
    frames = []
    for rows in (["54.", "432", ".2."], ["54", "32"], ["43"], ["5"]):
        im = new(3, 3)
        draw_map(im, rows, a)
        frames.append(im)
    return frames


def ash_chunks():
    """Куски, падающие при рассыпании: 2 формы 4×4."""
    a = FX["ASH"]
    frames = []
    for rows in ([".54.", "5432", "4321", ".21."], ["54..", "4332", "3221", ".1.."]):
        im = new(4, 4)
        draw_map(im, rows, a)
        frames.append(im)
    return frames


# --- цифры урона --------------------------------------------------------------

GLYPHS = {
    "0": [" ### ", "#   #", "#  ##", "# # #", "##  #", "#   #", " ### "],
    "1": ["  #  ", " ##  ", "  #  ", "  #  ", "  #  ", "  #  ", " ### "],
    "2": [" ### ", "#   #", "    #", "   # ", "  #  ", " #   ", "#####"],
    "3": ["#####", "   # ", "  #  ", "   # ", "    #", "#   #", " ### "],
    "4": ["   # ", "  ## ", " # # ", "#  # ", "#####", "   # ", "   # "],
    "5": ["#####", "#    ", "#### ", "    #", "    #", "#   #", " ### "],
    "6": ["  ## ", " #   ", "#    ", "#### ", "#   #", "#   #", " ### "],
    "7": ["#####", "    #", "   # ", "  #  ", " #   ", " #   ", " #   "],
    "8": [" ### ", "#   #", "#   #", " ### ", "#   #", "#   #", " ### "],
    "9": [" ### ", "#   #", "#   #", " ####", "    #", "   # ", " ##  "],
    "+": ["     ", "  #  ", "  #  ", "#####", "  #  ", "  #  ", "     "],
    "-": ["     ", "     ", "     ", "#####", "     ", "     ", "     "],
    "!": ["  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "     ", "  #  "],
}
GLYPH_ORDER = "0123456789+-!"
NUMBER_KINDS = ["normal", "crit", "heal"]


def number_atlas():
    """Атлас цифр: столбцы = GLYPH_ORDER, строки = NUMBER_KINDS. Ячейка 7×9 (глиф 5×7 + контур)."""
    cw, ch = 7, 9
    atlas = new(cw * len(GLYPH_ORDER), ch * len(NUMBER_KINDS))
    for row, kind in enumerate(NUMBER_KINDS):
        rp = FX["NUM_" + kind.upper()]
        for col, g in enumerate(GLYPH_ORDER):
            cell = new(cw, ch)
            for y, line in enumerate(GLYPHS[g]):
                for x, c in enumerate(line):
                    if c == "#":
                        put(cell, x + 1, y + 1, rp[2] if y < 3 else rp[1])
            outline(cell, rp[0], diagonal=True)
            atlas.alpha_composite(cell, (col * cw, row * ch))
    return atlas
