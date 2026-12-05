"""Значки интерфейса 16×16: кирка, стройка, прыжок и блоки для слотов.
Нарисованы картами, контур вручную.

Запуск: python3 tools/art/icons.py → assets/sprites/icons.png
Порядок: pick, build, up, dirt, stone, wood
"""
from PIL import Image
from pix import rgba, draw, outline, sheet, preview

PAL = {
    "O": "#1b1420",
    # металл
    "x": "#eef2fa", "X": "#b4bccf", "z": "#7a8298", "Z": "#4e546a",
    # дерево рукояти и брёвен
    "w": "#d29a5a", "W": "#a86e38", "v": "#7a4a22", "V": "#4e2c12", "r": "#e8bf86",
    # кирпич
    "b": "#c86a52", "B": "#9a4636", "n": "#5e2a22", "m": "#d8c8b0",
    # стрелка
    "a": "#ffffff", "A": "#d8e4f4", "s": "#8ea4c4",
    # земля и трава
    "d": "#9a7048", "D": "#765030", "e": "#5a3a24", "E": "#3e2618", "g": "#c2d24a", "G": "#72aa34", "h": "#4c8c2c", "H": "#33702a",
    # камень
    "k": "#b4bad0", "K": "#8a90aa", "l": "#686e8a", "L": "#4a4d64",
}
PICK = [
    "................",
    "...OOOOOO.......",
    "..OxxxXXXOO.....",
    ".OxXXXXXXzzO....",
    ".OXOOOOOWXzZO...",
    ".OO...OwWOOzZO..",
    "......OwWO.OzZO.",
    ".....OwWO...OZO.",
    "....OwWO.....OO.",
    "...OwWO.........",
    "..OwWO..........",
    ".OwWO...........",
    "OwWO............",
    "OVVO............",
    ".OO.............",
    "................",
]
BUILD = [
    "................",
    "................",
    ".OOOOOOOOOOOOOO.",
    ".ObbbbbbmbbbbbO.",
    ".OBBBBBBmBBBBBO.",
    ".OnnnnnnmnnnnnO.",
    ".OmmmmmmmmmmmmO.",
    ".ObbbmbbbbbbmbO.",
    ".OBBBmBBBBBBmBO.",
    ".OnnnmnnnnnnmnO.",
    ".OmmmmmmmmmmmmO.",
    ".ObbbbbbmbbbbbO.",
    ".OBBBBBBmBBBBBO.",
    ".OnnnnnnmnnnnnO.",
    ".OOOOOOOOOOOOOO.",
    "................",
]
UP = [
    "................",
    ".......OO.......",
    "......OaaO......",
    ".....OaaaAO.....",
    "....OaaaaAAO....",
    "...OaaaaaAAAO...",
    "..OaaaaaaAAAAO..",
    ".OOOOOaaAAOOOOO.",
    ".....OaaAsO.....",
    ".....OaaAsO.....",
    ".....OaaAsO.....",
    ".....OaaAsO.....",
    ".....OaAAsO.....",
    ".....OOOOOO.....",
    "................",
    "................",
]
DIRT = [
    "................",
    ".OOOOOOOOOOOOOO.",
    ".OggGgggGggGggO.",
    ".OGGhGGhGGGhGGO.",
    ".OhHhhHGhhHhHhO.",
    ".OdHDdHddDHdddO.",
    ".OddDddeddDdedO.",
    ".ODdeDdddeDddDO.",
    ".OddddKdDdddedO.",
    ".OeDdLKdddDdddO.",
    ".OddddeDdddeDdO.",
    ".ODdedddDedddeO.",
    ".OdddDdddddDddO.",
    ".OeeEeeeEeeeEeO.",
    ".OOOOOOOOOOOOOO.",
    "................",
]
STONE = [
    "................",
    ".OOOOOOOOOOOOOO.",
    ".OkkkkLKkkkkKLO.",
    ".OkKKKLKKKKLLlO.",
    ".OKKKlLKKKlLKKO.",
    ".OLLLLLlLLLLKKO.",
    ".OKkkkkLKKkkLlO.",
    ".OKKKKlLKKKKLlO.",
    ".OKKKlLLlKKlLLO.",
    ".OLLLLKkkLLLkkO.",
    ".OkkKKKKKLKKKKO.",
    ".OKKKKKKlLKKKlO.",
    ".OlKKKllLLlllLO.",
    ".OLLLLLLLLLLLLO.",
    ".OOOOOOOOOOOOOO.",
    "................",
]
WOOD = [
    "................",
    "................",
    "................",
    ".....OOOOOOOOO..",
    "...OOrOWWvWWWWO.",
    "..OrwwrOWvWWWWWO",
    ".OrwvvwrOWWWvWWO",
    ".OrwvrvwOWvWWWWO",
    ".OrwvrvwOWvWWWVO",
    ".OrwvvwrOWWWWvVO",
    "..OrwwrOvWWvWVVO",
    "...OOrOVVVVVVVO.",
    ".....OOOOOOOOO..",
    "................",
    "................",
    "................",
]
ORDER = ["pick", "build", "up", "dirt", "stone", "wood", "planks"]


def planks_icon():
    """Значок досок: кусок тайла planks.png 12×12 в тёмной кайме, как у земли и камня."""
    tile = Image.open("assets/sprites/planks.png").convert("RGBA").crop((0, 0, 12, 12))
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    im.paste(tile, (2, 2))
    px = im.load()
    o = rgba(PAL["O"])
    for i in range(1, 15):
        for x, y in ((i, 1), (i, 14), (1, i), (14, i)):
            px[x, y] = o
    return im


def main():
    imgs = []
    for rows in (PICK, BUILD, UP, DIRT, STONE, WOOD):
        im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        draw(im, rows, PAL)
        imgs.append(im)
    imgs.append(planks_icon())
    s = sheet(imgs, (16, 16))
    s.save("assets/sprites/icons.png")
    preview(s, "/tmp/icons.png", 10, "#2a2640")


if __name__ == "__main__":
    main()
