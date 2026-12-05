"""Общие помощники для рисования спрайтов по картам символов."""
from PIL import Image

OUTLINE = "#1b1420"


def rgba(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def draw(img, rows, pal, x0=0, y0=0):
    """Нарисовать карту: каждый символ — ключ палитры, '.' и ' ' — пусто."""
    px = img.load()
    w, h = img.size
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in ". ":
                continue
            xx, yy = x0 + x, y0 + y
            if 0 <= xx < w and 0 <= yy < h:
                px[xx, yy] = rgba(pal[ch])


def outline(img, color=OUTLINE, diagonal=False):
    """Контур в 1 px вокруг непрозрачного (на месте прозрачных соседей)."""
    src = img.copy().load()
    px = img.load()
    w, h = img.size
    c = rgba(color)
    dirs = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    if diagonal:
        dirs += [(1, 1), (-1, -1), (1, -1), (-1, 1)]
    for y in range(h):
        for x in range(w):
            if src[x, y][3]:
                continue
            for dx, dy in dirs:
                qx, qy = x + dx, y + dy
                if 0 <= qx < w and 0 <= qy < h and src[qx, qy][3]:
                    px[x, y] = c
                    break
    return img


def sheet(images, cell):
    s = Image.new("RGBA", (cell[0] * len(images), cell[1]), (0, 0, 0, 0))
    for i, im in enumerate(images):
        s.alpha_composite(im, (i * cell[0], 0))
    return s


def preview(img, path, scale=6, bg="#6ea8e0"):
    p = Image.new("RGBA", img.size, rgba(bg))
    p.alpha_composite(img)
    p.resize((img.width * scale, img.height * scale), Image.NEAREST).save(path)
