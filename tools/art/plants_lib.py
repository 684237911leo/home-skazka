"""Общие помощники художника Растений.

Спрайт собирается на холсте Canvas, где каждая точка — пара (рампа, тон).
Тон 0 любой рампы — её тёмный тон контура. Так чистка «сирот» и контур
работают с тонами, а не с цветами, и любой спрайт можно перекрасить,
подменив рампу. Свет всегда сверху слева.
"""
import math
import random

from PIL import Image, ImageDraw

import plants_palette as P

LIGHT = (-0.55, -0.72, 0.42)
_ll = math.sqrt(sum(c * c for c in LIGHT))
LIGHT = tuple(c / _ll for c in LIGHT)
DIRS4 = ((1, 0), (-1, 0), (0, 1), (0, -1))
SHADOW_ALPHA = 110


def rgba(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = {}

    def inside(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h

    def set(self, x, y, ramp, t):
        if self.inside(x, y):
            n = len(P.RAMPS[ramp])
            self.px[(x, y)] = (ramp, max(0, min(int(t), n - 1)))

    def get(self, x, y):
        return self.px.get((x, y))

    def erase(self, x, y):
        self.px.pop((x, y), None)

    def rect(self, x0, y0, w, h, ramp, t):
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                self.set(x, y, ramp, t)

    def paste(self, other, ox, oy):
        for (x, y), v in other.px.items():
            if self.inside(x + ox, y + oy):
                self.px[(x + ox, y + oy)] = v

    def map(self, rows, legend, ox=0, oy=0):
        """Карта символов: legend[ch] = (рампа, тон); '.' и ' ' — пусто."""
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch in ". ":
                    continue
                r, t = legend[ch]
                self.set(ox + x, oy + y, r, t)

    def outline(self, ramp=None, diagonal=False, skip=None):
        """Контур 1 px тоном 0 рампы соседа (или заданной рампы)."""
        src = dict(self.px)
        dirs = list(DIRS4) + ([(1, 1), (-1, -1), (1, -1), (-1, 1)] if diagonal else [])
        add = {}
        for (x, y), (r, _t) in src.items():
            for dx, dy in dirs:
                q = (x + dx, y + dy)
                if q in src or not self.inside(*q):
                    continue
                if skip and skip(q):
                    continue
                add.setdefault(q, ramp or r)
        for q, r in add.items():
            self.px[q] = (r, 0)

    def clean_orphans(self, passes=3, keep=frozenset()):
        """Точка, у которой ни один из 4 соседей не совпадает по тону, получает
        тон большинства соседей той же рампы (контур 0 не трогаем)."""
        for _ in range(passes):
            changed = 0
            src = dict(self.px)
            for (x, y), (r, t) in src.items():
                if t == 0 or (x, y) in keep:
                    continue
                nb = [src.get((x + dx, y + dy)) for dx, dy in DIRS4]
                same = [n for n in nb if n and n[0] == r]
                if not same or any(n[1] == t for n in same):
                    continue
                tones = [n[1] for n in same if n[1] != 0]
                if not tones:
                    continue
                best = max(set(tones), key=lambda v: (tones.count(v), -abs(v - t)))
                self.px[(x, y)] = (r, best)
                changed += 1
            if not changed:
                break

    def image(self):
        im = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        p = im.load()
        for (x, y), (r, t) in self.px.items():
            p[x, y] = rgba(P.RAMPS[r][t], SHADOW_ALPHA if r == "SHADOW" else 255)
        return im

    def flip(self):
        c = Canvas(self.w, self.h)
        c.px = {(self.w - 1 - x, y): v for (x, y), v in self.px.items()}
        return c


def quant(v, levels=(0.16, 0.38, 0.6, 0.8)):
    """Яркость 0..1 → тон 1..5."""
    t = 1
    for lv in levels:
        if v >= lv:
            t += 1
    return t


def sphere_light(nx, ny):
    d = nx * nx + ny * ny
    if d > 1:
        k = 1 / math.sqrt(d)
        nx, ny, d = nx * k, ny * k, 1
    nz = math.sqrt(max(0.0, 1 - d))
    return nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]


def crown(cv, caps, ramp, seed, puff=3.2, ox=0, oy=0, dark=0.0, mix=0.6,
          levels=(0.2, 0.4, 0.6, 0.8), spacing=1.0, shadow=True, speckle=0.45):
    """Крона из шапок. caps: [(cx, cy, rx, ry, z)] от задних к передним,
    z 0..1 (0 — задняя, темнее). Шапка — горсть «пучков» листвы (круги ~puff px),
    рисуемых сверху вниз: светлый верх каждого пучка ложится на тёмный низ
    верхнего, так получаются чешуйки листвы. Передняя шапка бросает тень
    вниз-вправо на задние. Возвращает {(x, y): номер шапки}."""
    rng = random.Random(seed)
    owner = {}
    allpts = []
    for (cx, cy, rx, ry, z) in caps:
        allpts += [cy + oy - ry, cy + oy + ry]
    top, bot = min(allpts), max(allpts)

    def cap_value(x, y, cap):
        cx, cy, rx, ry, z = cap
        v = sphere_light((x - cx - ox) / rx, (y - cy - oy) / ry)
        v = 0.47 + 0.62 * v
        v -= (1 - z) * 0.16
        v -= 0.34 * ((y - top) / max(1, bot - top)) - 0.14
        return v - dark

    for i, cap in enumerate(caps):
        cx, cy, rx, ry, z = cap
        cx += ox
        cy += oy
        puffs = []
        step = puff * 1.55 * spacing
        yy = cy - ry
        row = 0
        while yy <= cy + ry + 0.01:
            xx = cx - rx + (step / 2 if row % 2 else 0)
            while xx <= cx + rx + 0.01:
                px_ = xx + rng.uniform(-0.8, 0.8)
                py_ = yy + rng.uniform(-0.6, 0.6)
                e = ((px_ - cx) / max(1, rx - puff * 0.8)) ** 2 + ((py_ - cy) / max(1, ry - puff * 0.8)) ** 2
                if e <= 1.0:
                    puffs.append((px_, py_, puff * rng.uniform(0.85, 1.15)))
                xx += step
            yy += step * 0.8
            row += 1
        mask = set()
        for px_, py_, pr in puffs:
            for y in range(int(py_ - pr - 1), int(py_ + pr + 2)):
                for x in range(int(px_ - pr - 1), int(px_ + pr + 2)):
                    if (x + 0.5 - px_) ** 2 + (y + 0.5 - py_) ** 2 <= pr * pr and cv.inside(x, y):
                        mask.add((x, y))
        if shadow:
            for p in list(owner):
                if p in mask:
                    continue
                x, y = p
                for dx, dy, tt in ((0, 1, 1), (1, 1, 1), (1, 0, 1), (1, 2, 2), (2, 2, 2), (0, 2, 2)):
                    if (x - dx, y - dy) in mask:
                        r_, t_ = cv.get(x, y)
                        cv.set(x, y, ramp, min(t_, tt))
                        break
        jit = {k: rng.uniform(-0.04, 0.04) for k in range(len(puffs))}
        for k, (px_, py_, pr) in sorted(enumerate(puffs), key=lambda e: (e[1][1], e[1][0])):
            inside = lambda x, y: (x + 0.5 - px_) ** 2 + (y + 0.5 - py_) ** 2 <= pr * pr
            cvv = cap_value(px_, py_, cap) + jit[k]
            body = min(4, quant(cvv, levels))
            lit_puff = cvv > levels[1] + 0.06
            for y in range(int(py_ - pr - 1), int(py_ + pr + 2)):
                for x in range(int(px_ - pr - 1), int(px_ + pr + 2)):
                    if not inside(x, y) or not cv.inside(x, y):
                        continue
                    t = body
                    u = (x + 0.5 - px_) / pr
                    w = (y + 0.5 - py_) / pr
                    if not inside(x, y + 1) or (not inside(x + 1, y + 1) and w > 0):
                        t = body - 1                      # тёмный низ пучка
                    elif not inside(x, y - 1) and u < 0.35 and body >= 3:
                        t = body + 1                      # светлая кромка сверху
                    elif u + w < -0.45 and 2 <= body <= 3 and lit_puff:
                        t = body + 1                      # освещённая сторона пучка
                    cv.set(x, y, ramp, max(1, min(5, t)))
                    owner[(x, y)] = i
    if speckle:
        _speckle(cv, owner, ramp, rng, speckle)
    return owner


SPECK = [((0, 0), (1, 0)), ((0, 0), (1, 0), (0, 1)), ((0, 0), (1, 0), (1, 1)),
         ((1, 0), (0, 1), (1, 1)), ((0, 0), (1, 0), (0, 1), (1, 1)), ((0, 0), (1, 0), (2, 0), (1, 1))]


def _speckle(cv, owner, ramp, rng, density, step=3):
    """Россыпь мелких кластеров листвы 2–4 px: светлые на освещённой листве,
    тёмные в тени. Кластер ложится только на точки того же тона и шапки."""
    xs = [p[0] for p in owner]
    ys = [p[1] for p in owner]
    for gy in range(min(ys), max(ys) + 1, step):
        for gx in range(min(xs) + (gy // step) % 2, max(xs) + 1, step):
            x, y = gx + rng.randint(-1, 1), gy + rng.randint(-1, 1)
            cur = cv.get(x, y)
            if (x, y) not in owner or not cur or cur[0] != ramp:
                continue
            t = cur[1]
            if t >= 3 and rng.random() < density:
                nt = t + 1
            elif t == 2 and rng.random() < density * 0.6:
                nt = 3          # листья в тени ловят отсвет — фактура как у референса
            else:
                continue
            if nt > 5:
                continue
            shape = rng.choice(SPECK)
            pts = [(x + dx, y + dy) for dx, dy in shape]
            if all(cv.get(*p) == cur and owner.get(p) == owner[(x, y)] for p in pts):
                for p in pts:
                    cv.set(p[0], p[1], ramp, nt)


def scale_grid(img, k=8, grid="#00000040", grid16="#ff00ff80", bg="#6ea8e0"):
    """Спрайт ×k на фоне с сеткой пикселей и линиями блока 16 px."""
    base = Image.new("RGBA", img.size, rgba(bg))
    base.alpha_composite(img)
    big = base.resize((img.width * k, img.height * k), Image.NEAREST)
    d = ImageDraw.Draw(big)
    g, g16 = rgba(grid[:7], int(grid[7:], 16)), rgba(grid16[:7], int(grid16[7:], 16))
    for x in range(0, img.width + 1):
        d.line([(x * k, 0), (x * k, big.height)], fill=g16 if x % 16 == 0 else g)
    for y in range(0, img.height + 1):
        d.line([(0, y * k), (big.width, y * k)], fill=g16 if y % 16 == 0 else g)
    return big


def save(cv_or_img, path):
    im = cv_or_img.image() if isinstance(cv_or_img, Canvas) else cv_or_img
    im.save(path)
    return im


def strip(images, gap=0):
    w = sum(i.width for i in images) + gap * (len(images) - 1)
    h = max(i.height for i in images)
    s = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    x = 0
    for im in images:
        s.alpha_composite(im, (x, h - im.height))
        x += im.width + gap
    return s
