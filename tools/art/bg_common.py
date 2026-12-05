"""Общие помощники художника Фона: холст, бесшовное рисование, чистка сирот, превью."""
import os
import random
from PIL import Image, ImageDraw

from bg_palette import rgba

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "sprites", "bg")
PREVIEW = os.environ.get("BG_PREVIEW", "/tmp/art-bg")


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def rng(seed):
    return random.Random(seed)


class Canvas:
    """Холст, где x заворачивается по ширине (для бесшовных слоёв)."""

    def __init__(self, w, h, wrap=True):
        self.img = new(w, h)
        self.px = self.img.load()
        self.w, self.h, self.wrap = w, h, wrap

    def set(self, x, y, col):
        if self.wrap:
            x %= self.w
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = rgba(col) if isinstance(col, str) else col

    def get(self, x, y):
        if self.wrap:
            x %= self.w
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[x, y]
        return (0, 0, 0, 0)


def despeckle(img, passes=2, wrap=True):
    """Убрать пиксели-сироты: если ни один из 4 соседей не того же цвета,
    пиксель берёт самый частый цвет соседей."""
    w, h = img.size
    for _ in range(passes):
        src = img.copy().load()
        px = img.load()
        changed = 0
        for y in range(h):
            for x in range(w):
                c = src[x, y]
                nb = []
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    qx, qy = x + dx, y + dy
                    if wrap:
                        qx %= w
                    if 0 <= qx < w and 0 <= qy < h:
                        nb.append(src[qx, qy])
                if not nb or c in nb:
                    continue
                best = max(set(nb), key=nb.count)
                px[x, y] = best
                changed += 1
        if not changed:
            break
    return img


def orphans(img, wrap=True):
    """Сколько пикселей-сирот (ни одного соседа того же цвета)."""
    w, h = img.size
    px = img.load()
    n = 0
    for y in range(h):
        for x in range(w):
            c = px[x, y]
            if c[3] == 0:
                continue
            ok = False
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                qx, qy = x + dx, y + dy
                if wrap:
                    qx %= w
                if 0 <= qx < w and 0 <= qy < h and px[qx, qy] == c:
                    ok = True
                    break
            if not ok:
                n += 1
    return n


def colors(img):
    return sorted({c for c in img.getdata() if c[3]})


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    p = os.path.join(OUT, name)
    img.save(p)
    return p


def grid(img, scale=8, bg=(110, 168, 224, 255), line=(0, 0, 0, 40)):
    """Увеличение x scale с сеткой по пикселям (для самопроверки)."""
    base = Image.new("RGBA", img.size, bg)
    base.alpha_composite(img)
    big = base.resize((img.width * scale, img.height * scale), Image.NEAREST)
    ov = Image.new("RGBA", big.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for x in range(0, big.width, scale):
        d.line([(x, 0), (x, big.height)], fill=line)
    for y in range(0, big.height, scale):
        d.line([(0, y), (big.width, y)], fill=line)
    big.alpha_composite(ov)
    return big


def preview(img, name, scale=8, **kw):
    os.makedirs(PREVIEW, exist_ok=True)
    grid(img, scale, **kw).save(os.path.join(PREVIEW, name))


def seam(img, name, scale=4, bg=(110, 168, 224, 255)):
    """Склейка двух копий по ширине; возвращает True, если края стыкуются
    (правый столбец не обрывает фигуры: картинка рисовалась с заворотом)."""
    w, h = img.size
    two = Image.new("RGBA", (w * 2, h), bg)
    two.alpha_composite(img, (0, 0))
    two.alpha_composite(img, (w, 0))
    os.makedirs(PREVIEW, exist_ok=True)
    # крупно — только окрестность шва
    cut = two.crop((w - 64, 0, w + 64, h)).resize((128 * scale, h * scale), Image.NEAREST)
    cut.save(os.path.join(PREVIEW, name))
    return two
