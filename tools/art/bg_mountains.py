"""Горные хребты для параллакса: дальний (голубой, светлый, со снегом) и ближний (темнее, 4 тона).

Каждая вершина — гранёная пирамида: склоны из отрезков с уклонами 1:2, 1:1, 2:1
(ровные лесенки), главный гребень делит свет (слева) и тень (справа),
отроги дают дополнительные грани. Снег в 2 тона с языками вдоль гребней.
Внизу — туман ступенями с волнистым краем. Слой тайлится по ширине без шва.

python3 tools/art/bg_mountains.py → assets/sprites/bg/mountains_far.png, mountains_near.png
"""
import math
from bg_palette import MOUNTAIN_FAR, MOUNTAIN_NEAR, SNOW, FOG, SKY, FOREST_FAR, mix, rgba
from bg_common import Canvas, despeckle, save, preview, seam, rng

# Уклоны в пикселях высоты на 1 px ширины: 2 (крутой 1:2), 1 (1:1), 0.5 (пологий 2:1).
SLOPES = (2, 1, 0.5)


def _profile(d, segs):
    """Глубина склона на расстоянии d от вершины. segs: [(длина, уклон), ...]."""
    y = 0
    for length, s in segs:
        step = min(d, length)
        if s == 0.5:
            y += step // 2
        else:
            y += step * s
        d -= step
        if d <= 0:
            return y
    return y + d // 2  # дальше — пологий хвост


def _wrapdx(x, cx, w):
    d = (x - cx) % w
    return d - w if d > w / 2 else d


def _side(r, n=12):
    """Склон из отрезков: у вершины круче, ниже — 1:1 с короткими уступами и обрывами."""
    segs = [(r.randint(2, 5), r.choice((2, 1)))]
    for _ in range(n):
        s = r.choice((1, 1, 1, 2, 0.5))
        segs.append((r.randint(3, 6) if s != 1 else r.randint(5, 14), s))
    return segs


class Peak:
    def __init__(self, x, top, r, depth, snow):
        self.x, self.top, self.depth, self.snow = x, top, depth, snow
        self.left = _side(r)
        self.right = _side(r)
        # главный гребень — зигзаг: (длина по вертикали, сдвиг по x на 1 px вниз)
        self.zig = []
        for _ in range(10):
            self.zig.append((r.randint(4, 9), r.choice((1, 1, 0, -1))))  # чаще уходит вправо
        # ложбины на светлой грани: от гребня вниз-влево клином тени
        self.gullies = [(r.randint(8, 16) + i * r.randint(10, 18), r.choice((1, 2)), r.choice((3, 4)), r.randint(10, 24)) for i in range(r.randint(1, 3))]
        # освещённые отроги на теневой грани: от гребня вниз-вправо клином полутона
        self.spurs = [(r.randint(6, 14) + i * r.randint(9, 16), r.choice((1, 2)), r.choice((3, 4)), r.randint(8, 20)) for i in range(r.randint(1, 3))]
        self.snow_depth = r.randint(10, 16)
        self.r = r

    def surface(self, x, w):
        dx = _wrapdx(x, self.x, w)
        return self.top + (_profile(-dx, self.left) if dx < 0 else _profile(dx, self.right))

    def ridge(self, y):
        k = y - self.top
        x = self.x
        for length, s in self.zig:
            step = min(k, length)
            x += (step // 2) * s if s else 0
            k -= step
            if k <= 0:
                break
        return x

    def tone(self, x, y, w):
        """Номер тона рампы 0..3 и флаг «свет/тень»."""
        k = y - self.top
        dx = _wrapdx(x, self.ridge(y), w)
        if dx < 0:
            for d, step, wk, ln in self.gullies:
                if not d < k < d + ln:
                    continue
                sx = self.ridge(self.top + d) - (k - d) // step
                ddx = _wrapdx(x, sx, w)
                wd = min(k - d, d + ln - k) * 2 // wk
                if wd >= 2 and 0 <= ddx < wd:
                    return 2, True
            return 3, True
        for d, step, wk, ln in self.spurs:
            if not d < k < d + ln:
                continue
            sx = self.ridge(self.top + d) + (k - d) // step
            ddx = _wrapdx(x, sx, w)
            wd = min(k - d, d + ln - k) * 2 // wk
            if wd >= 2 and -wd <= ddx < 0:
                return 2, False
        # самая глубокая тень — у подножия гребня справа
        if 0 <= dx < 3 + k // 6 and k > 6:
            return 0, False
        return 1, False

    def is_snow(self, x, y, w):
        if not self.snow:
            return False
        k = y - self.top
        dx = _wrapdx(x, self.x, w)
        # нижний край — языки-клинья (лесенка 1:1) разной длины, на светлой стороне длиннее
        period = 10
        tri = abs((dx + 200) % period - period // 2)  # 0..5
        tongue = (6, 3, 8, 4, 2, 7)[((dx + 200) // period) % 6]
        depth = self.snow_depth + max(0, tongue - tri)
        if dx < 0:
            depth += 2
        return k < depth


def make_range(w, h, peaks, ramp, fog_cols, fog_from, seed, treeline=None):
    c = Canvas(w, h)
    order = sorted(peaks, key=lambda p: (p.depth, p.top))  # сзади — дальние и высокие
    for p in order:
        for x in range(w):
            top = p.surface(x, w)
            if top >= h:
                continue
            for y in range(max(0, top), h):
                tone, lit = p.tone(x, y, w)
                if p.is_snow(x, y, w):
                    col = SNOW[1] if lit else SNOW[0]
                else:
                    col = ramp[tone]
                # передняя вершина поверх задней: край в 1 px темнее, если тон совпал
                if y == top and c.get(x, y) == rgba(col):
                    col = ramp[max(0, tone - 1)] if col in ramp else SNOW[0]
                c.set(x, y, col)
    # страховка: под силуэтом не остаётся дыр до низа слоя
    for x in range(w):
        seen = False
        for y in range(h):
            if c.px[x, y][3]:
                seen = True
            elif seen:
                c.px[x, y] = rgba(ramp[1])
    if treeline:
        _treeline(c, treeline, rng(seed + 5))
    img = despeckle(c.img)
    # туман: 3 ступени снизу, край волной (период делит ширину — без шва)
    px = img.load()
    r = rng(seed)
    ph = [r.uniform(0, math.tau) for _ in range(3)]
    for x in range(w):
        wave = round(math.sin(x / w * math.tau * 8 + ph[0]) * 1.5 + math.sin(x / w * math.tau * 21 + ph[1]) * 1.0)
        for lvl, (yy, t) in enumerate(fog_from):
            y0 = int(yy + wave)
            for y in range(max(0, y0), h):
                cur = px[x, y]
                if not cur[3]:
                    continue
                hexc = "#%02x%02x%02x" % cur[:3]
                px[x, y] = rgba(mix(hexc, fog_cols[lvl], t)) if t < 1 else rgba(fog_cols[lvl])
    return despeckle(img)


def _treeline(c, spec, r):
    """Хвойный лес на подножии: ряд мелких елей по волнистой линии, под ними сплошная масса."""
    from bg_forest import pine
    base, body, lit, dark = spec
    w, h = c.w, c.h
    ph = r.uniform(0, math.tau)
    line = [int(round(base + 3 * math.sin(x / w * math.tau * 5 + ph) + 2 * math.sin(x / w * math.tau * 13 + ph * 2))) for x in range(w)]
    x = 0
    while x < w:
        pine(c, x, line[x], r.randint(7, 13), body, lit, dark)
        x += r.randint(4, 7)
    for x in range(w):
        for y in range(line[x], h):
            c.set(x, y, body)


def _peaks(w, h, r, n, top_range, snow_from):
    """n вершин неравномерно по ширине, у части — плечи (меньшие вершины рядом),
    перед ними пологие холмы, чтобы низ слоя был сплошным."""
    peaks = []
    gaps = [r.uniform(0.7, 1.3) for _ in range(n)]
    scale = w / sum(gaps)
    x = r.uniform(0, 40)
    for i in range(n):
        lo, hi = top_range
        top = lo + int((hi - lo) * r.random() ** 0.6) if i % 4 else lo + r.randint(0, 6)  # каждая 4-я — главная
        peaks.append(Peak(int(x) % w, top, r, 0, snow=top <= snow_from))
        for _ in range(r.choice((0, 1, 1, 2))):
            side = r.choice((-1, 1))
            st = top + r.randint(10, 24)
            peaks.append(Peak(int(x + side * r.randint(16, 34)) % w, st, r, 1, snow=st <= snow_from))
        x += gaps[i] * scale
    # холмы у подножия
    hx = r.uniform(0, 30)
    while hx < w:
        p = Peak(int(hx) % w, h - r.randint(28, 42), r, 2, snow=False)
        p.left = [(r.randint(2, 4), 1), (r.randint(4, 10), 0.5), (r.randint(3, 8), 1), (999, 0.5)]
        p.right = [(r.randint(2, 4), 1), (r.randint(4, 10), 0.5), (r.randint(3, 8), 1), (999, 0.5)]
        peaks.append(p)
        hx += r.uniform(40, 70)
    return peaks


FAR_W, FAR_H = 1024, 112
NEAR_W, NEAR_H = 1024, 88


def make_far(seed=11):
    r = rng(seed)
    peaks = _peaks(FAR_W, FAR_H, r, 10, (2, 48), snow_from=32)
    air = [mix(FOG[2], SKY[5], 0.3), FOG[1], FOG[0]]
    return make_range(FAR_W, FAR_H, peaks, MOUNTAIN_FAR, air, [(78, 0.3), (90, 0.55), (100, 0.8)], seed)


def make_near(seed=23):
    r = rng(seed)
    peaks = _peaks(NEAR_W, NEAR_H, r, 9, (2, 30), snow_from=12)
    air = [FOG[2], FOG[2], FOG[1]]
    trees = (NEAR_H - 34, mix(FOREST_FAR[0], MOUNTAIN_NEAR[1], 0.35), mix(FOREST_FAR[1], MOUNTAIN_NEAR[2], 0.35), mix(FOREST_FAR[0], MOUNTAIN_NEAR[0], 0.5))
    return make_range(NEAR_W, NEAR_H, peaks, MOUNTAIN_NEAR, air, [(66, 0.2), (75, 0.4), (83, 0.6)], seed, treeline=trees)


def main():
    far = make_far()
    save(far, "mountains_far.png")
    seam(far, "mountains_far_seam_x4.png")
    near = make_near()
    save(near, "mountains_near.png")
    seam(near, "mountains_near_seam_x4.png")
    preview(far.crop((0, 0, 256, FAR_H)), "mountains_far_x4.png", 4, bg=rgba(SKY[4]))
    preview(near.crop((0, 0, 256, NEAR_H)), "mountains_near_x4.png", 4, bg=rgba(SKY[4]))
    return far, near


if __name__ == "__main__":
    main()
