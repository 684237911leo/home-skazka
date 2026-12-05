"""Блок «доски» для стройки (этап 1.2): тайл 16×16, три варианта, бесшовный.

Четыре доски по 4 px: светлая кромка сверху, тело с волокнами, тёмный шов снизу.
Стыки досок вразбежку, у стыков шляпки гвоздей.
"""
from PIL import Image
from pix import draw, sheet, preview

PAL = {
    "l": "#e8b070",  # светлая кромка
    "m": "#c88850",  # тело доски
    "g": "#ad6e3c",  # волокно
    "d": "#8a5228",  # тень у шва
    "s": "#5a3018",  # шов
    "n": "#3a2014",  # гвоздь
    "h": "#f4cc94",  # блик на гвозде
}

V0 = [
    "lllllsllllllllll",
    "mnmmmsmnmmmgggmm",
    "mmgggsmmmmmmmmmm",
    "ssssssssssssssss",
    "llllllllllllsllll"[:16],
    "mmmggggmmmnmsmnm",
    "mgmmmmmmmmmmsmmm",
    "ssssssssssssssss",
    "llslllllllllllll",
    "mmsmnmmggggmmmmm",
    "mmsmmmmmmmmmmgmm",
    "ssssssssssssssss",
    "lllllllllsllllll",
    "mggmmmmnmsmnmmmm",
    "mmmmmgggmsmmmmmm",
    "ssssssssssssssss",
]


def shift_grain(rows, k):
    out = []
    for r in rows:
        # сдвигаем только волокна, швы и гвозди остаются на местах
        g = [i for i, ch in enumerate(r) if ch == "g"]
        row = ["m" if ch == "g" else ch for ch in r]
        for i in g:
            j = (i + k) % 16
            if row[j] == "m":
                row[j] = "g"
        out.append("".join(row))
    return out


def shade(rows):
    """Под светлой кромкой нет тени; над швом — полоса d (объём доски)."""
    out = [list(r) for r in rows]
    for y in range(16):
        if rows[(y + 1) % 16].startswith("ssss") and not rows[y].startswith("ssss"):
            for x in range(16):
                if out[y][x] in "mg":
                    out[y][x] = "d"
    return ["".join(r) for r in out]


def main():
    imgs = []
    for k in (0, 5, 11):
        im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        draw(im, shade(shift_grain(V0, k)), PAL)
        imgs.append(im)
    s = sheet(imgs, (16, 16))
    s.save("assets/sprites/planks.png")
    # плитка 4×3 для проверки бесшовности
    tile = Image.new("RGBA", (64, 48))
    for y in range(3):
        for x in range(4):
            tile.paste(imgs[(x + y) % 3], (x * 16, y * 16))
    preview(tile, "/tmp/planks.png", 8, "#2a2640")


if __name__ == "__main__":
    main()
