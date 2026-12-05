"""Герой Worldbound: лист кадров 44×56, нарисованный по картам пикселей.

Каждая часть тела задана картой символов (палитра ниже), контур рисуется
вручную в картах головы и торса, у рук и ног — обводкой слоя. Порядок слоёв:
задняя рука, задняя нога, торс, голова, передняя нога, передняя рука, кирка.
Смотрит вправо, свет сверху слева.

Запуск: python3 tools/art/hero.py  → assets/sprites/hero.png (+ превью в /tmp)
"""
from PIL import Image

W, H = 44, 56
## Сверху запас 8 px под поднятую кирку.
DY = 8
## Персонаж стоит по центру кадра; запас по бокам для кирки.
OUT = "#1b1420"
PAL = {
    "O": OUT,
    # волосы
    "a": "#2a160c", "b": "#5e3219", "c": "#8a4e26", "d": "#b8763c", "h": "#d89a58",
    # кожа
    "k": "#ffe0c4", "S": "#f2c19a", "s": "#d4926c", "q": "#a8664c", "r": "#e8907c",
    # глаза, рот, брови
    "E": "#1f1830", "W": "#ffffff", "i": "#3a6ac0", "m": "#9a4a3c", "e": "#3a2012",
    # футболка: блик, свет, основа, тень, глубокая тень
    "Y": "#9cd0ff", "y": "#64a6ee", "T": "#3a78d0", "t": "#28569c", "u": "#1c3c70",
    # ремень и пряжка
    "L": "#5a3418", "l": "#3a200e", "G": "#f2c24a",
    # штаны
    "Q": "#7484b4", "P": "#4a5890", "p": "#323c6a", "n": "#222848",
    # ботинки
    "C": "#c08850", "B": "#7e4a28", "b2": "#5a321a", "o": "#2c160a", "w": "#e8b878",
    # кирка
    "x": "#eef2fa", "X": "#b4bccf", "z": "#7a8298", "Z": "#4e546a", "w": "#d29a5a", "W": "#a86e38", "v": "#7a4a22", "V": "#4e2c12",
}

# Голова 20×17, контур нарисован вручную. Лохматые волосы прядями, простые
# тёмные глаза с бликом, как на референсе. Вид 3/4, смотрит вправо.
HEAD = [
    "....OO..OOO.......",
    "..OOccOOcdcO.OO...",
    ".OccdcbccdhdcOdcO.",
    "ObcdhdcbcdhdcbcdO.",
    "ObccddcbbccdcbbccO",
    "ObbbbbbabbbbbbabbO",
    "ObbcbbaSkbbaSkbabO",
    "ObbbaSkSSaSkSSSabO",
    "ObbqsSeeeSSSeeeSO.",
    "ObbqsSEWSSSSEWSSO.",
    "ObbqsSEESSsSEESSO.",
    ".ObbqSSrSSSSSrSsO.",
    ".ObOqsSSSSmmSSssO.",
    "..O.OqsssssssqOO..",
]
HEAD_X, HEAD_Y = 13, 0
# Торс 14×14 (строки 14..27): тень от головы на шее, воротник, футболка
# в трёх тонах со складками, кромка, ремень, верх штанов.
TORSO = [
    ".....OqqqO....",
    "..OOOyuqtTOOO.",
    ".OyYyyyTTTTttO",
    ".OyYyyTTtTTttO",
    ".OyyyTTTTtTttO",
    ".OyyTTTTTTtttO",
    ".OyTTtTTTTTttO",
    ".OyTTTtTTTTttO",
    ".OyTTTTTTTtttO",
    ".OtTTTTTTttuuO",
    ".OlLLLLGGLLLlO",
    ".OQQPPPPPPPppO",
    ".OQPPPPPPPPppO",
    ".OQPPPPnPPPppO",
]
TORSO_X, TORSO_Y = 14, 14

# Нога 5 px: бедро 7 строк, голень 6, ботинок 5 строк с бликом, шнуровкой и подошвой.
LEG_THIGH = ["QPPpn", "QPPpn", "QPPPp", "QPPPp", "QPPPp", "QPPpp", "QPPpp"]
LEG_SHIN = ["QPPpp", "QPPpp", "PPPpn", "PPPpn", "pPPpn", "pPPpn"]
BOOT = ["CCBBb2", "CwBBBb2", "CBBBBBb2", "BBBBBBb2", "ooooooo"]
# Рука: рукав 4 строки с тёмной кромкой, предплечье 4, кисть 3 с большим пальцем.
SLEEVE = ["yyTt", "yTTt", "yTTt", "uuuu"]
FOREARM = ["kSSs", "SSSs", "SSSs", "SSss"]
HAND = ["kSSsq", "SSSsq", "qssq."]
# Кирка лежит вдоль x: рукоять от кисти вправо, головка-полумесяц на конце.
PICK = [
    "...........zz.",
    "..........zXxz",
    "..........Xx..",
    "wwwwwwwwwvXx..",
    "vvvvvvvvvvXx..",
    "..........Xx..",
    "..........zXxz",
    "...........zz.",
]

def put_map(img, rows, x0, y0, dark=0.0):
    y0 += DY
    px = img.load()
    for y, row in enumerate(rows):
        x = 0
        i = 0
        while i < len(row):
            ch = row[i]
            if ch == "b" and row[i + 1:i + 2] == "2":
                ch = "b2"
                i += 1
            if ch != ".":
                c = color(ch, dark)
                xx, yy = x0 + x, y0 + y
                if 0 <= xx < W and 0 <= yy < H:
                    px[xx, yy] = c
            x += 1
            i += 1


def color(ch, dark=0.0):
    h = PAL[ch].lstrip("#")
    r, g, b = int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)
    if dark:
        # задние части темнее и холоднее
        r, g, b = int(r * (1 - dark)), int(g * (1 - dark * 0.95)), int(b * (1 - dark * 0.85))
    return (r, g, b, 255)


def layer():
    return Image.new("RGBA", (W, H), (0, 0, 0, 0))


def outline(part):
    """Обвести непрозрачные пиксели слоя контуром в 1 px (по 4 соседям)."""
    src = part.load()
    out = part.copy()
    o = out.load()
    oc = color("O")
    for y in range(H):
        for x in range(W):
            if src[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                qx, qy = x + dx, y + dy
                if 0 <= qx < W and 0 <= qy < H and src[qx, qy][3] and src[qx, qy][:3] != oc[:3]:
                    o[x, y] = oc
                    break
    return out


def paste(base, part, with_outline=True):
    if with_outline:
        part = outline(part)
    base.alpha_composite(part)


def leg(part, hip_x, step, lift, dark):
    """Нога от бедра (строка 31). step — сдвиг стопы вперёд(+)/назад(-), lift — подъём стопы."""
    y = 28
    for k, row in enumerate(LEG_THIGH):
        dx = round(step * k / 13)
        put_map(part, [row], hip_x + dx, y + k - (lift // 2 if k > 2 else 0), dark)
    for k, row in enumerate(LEG_SHIN):
        dx = round(step * (7 + k) / 13)
        put_map(part, [row], hip_x + dx, y + 7 + k - lift, dark)
    put_map(part, BOOT, hip_x + step - 1, y + 13 - lift, dark)


def arm(part, sh_x, swing, raise_=0, dark=0.0):
    """Рука от плеча (строка 16). swing — вынос кисти вперёд(+)/назад(-).
    raise_ > 3 — рука поднята: рукав у плеча, предплечье вверх, кисть над плечом."""
    y = 16
    if raise_ > 3:
        put_map(part, SLEEVE[:3], sh_x, y - 1, dark)
        for k in range(4):
            dx = round(swing * (k + 1) / 4)
            put_map(part, [FOREARM[k]], sh_x + dx, y - 2 - k, dark)
        put_map(part, HAND, sh_x + swing, y - 8, dark)
        return (sh_x + swing + 1, y - 7)
    y -= raise_
    put_map(part, SLEEVE, sh_x, y, dark)
    for k, row in enumerate(FOREARM):
        dx = round(swing * (k + 1) / 4)
        put_map(part, [row], sh_x + dx, y + 4 + k, dark)
    put_map(part, HAND, sh_x + swing, y + 8, dark)
    return (sh_x + swing + 1, y + 9)


# Кирка в полный размер, как на значке (tools/art/icons.py): рукоять из левого
# нижнего угла, головка справа вверху. Хват — пиксель (2, 12).
PICK16 = [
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


def pick(part, hx, hy, mode):
    """Кирка в кисти (hx, hy): 0 — замах за голову, 1 — над головой вперёд, 2 — удар вниз-вперёд."""
    tool = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = tool.load()
    for y, row in enumerate(PICK16):
        for x, ch in enumerate(row):
            if ch != ".":
                px[x, y] = color(ch)
    if mode == 0:
        t = tool.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        part.alpha_composite(t, (hx - 13, hy - 12 + DY))
    elif mode == 1:
        part.alpha_composite(tool, (hx - 2, hy - 12 + DY))
    else:
        t = tool.transpose(Image.Transpose.ROTATE_270)
        part.alpha_composite(t, (hx - 3, hy - 2 + DY))


# Кадры: (назв, нога_зад(step, lift), нога_перед(step, lift), рука_зад (swing, raise),
#         рука_перед (swing, raise), bob, кирка)
POSES = [
    ("idle0", (0, 0), (0, 0), (-1, 0), (1, 0), 0, None),
    ("idle1", (0, 0), (0, 0), (-1, 0), (1, 0), 1, None),
    ("walk0", (-4, 0), (4, 0), (3, 0), (-3, 0), 1, None),
    ("walk1", (-2, 2), (2, 0), (2, 0), (-2, 0), 0, None),
    ("walk2", (0, 3), (0, 0), (0, 0), (0, 0), 0, None),
    ("walk3", (4, 0), (-4, 0), (-3, 0), (3, 0), 1, None),
    ("walk4", (2, 0), (-2, 2), (-2, 0), (2, 0), 0, None),
    ("walk5", (0, 0), (0, 3), (0, 0), (0, 0), 0, None),
    ("jump", (-3, 2), (3, 5), (-3, 0), (2, 5), 0, None),
    ("fall", (-3, 0), (3, 1), (-2, 5), (2, 5), 0, None),
    ("dig0", (-3, 0), (3, 0), (-1, 0), (-6, 5), 0, 0),
    ("dig1", (-3, 0), (3, 0), (-1, 0), (1, 5), 0, 1),
    ("dig2", (-3, 0), (3, 0), (-1, 0), (4, 0), 1, 2),
]
FRAMES = [p[0] for p in POSES]


def frame(pose):
    name, back_leg, front_leg, back_arm, front_arm, bob, tool = pose
    img = layer()
    p = layer()
    arm(p, 12, back_arm[0], back_arm[1] - bob, 0.2)
    paste(img, p)
    p = layer()
    leg(p, 16, back_leg[0], back_leg[1], 0.25)
    paste(img, p)
    behind = tool == 0  # замах: рука с киркой за головой
    if behind:
        p = layer()
        hx, hy = arm(p, 27, front_arm[0], front_arm[1] - bob, 0.0)
        pick(p, hx, hy, tool)
        paste(img, p)
    p = layer()
    put_map(p, TORSO, TORSO_X, TORSO_Y + bob)
    put_map(p, HEAD, HEAD_X, HEAD_Y + bob)
    paste(img, p, with_outline=False)
    p = layer()
    leg(p, 21, front_leg[0], front_leg[1], 0.0)
    paste(img, p)
    if not behind:
        p = layer()
        hx, hy = arm(p, 27, front_arm[0], front_arm[1] - bob, 0.0)
        if tool is not None:
            pick(p, hx, hy, tool)
        paste(img, p)
    # сплошной тёмный контур силуэта
    return outline(img)


def main():
    sheet = Image.new("RGBA", (W * len(POSES), H), (0, 0, 0, 0))
    for i, pose in enumerate(POSES):
        sheet.alpha_composite(frame(pose), (i * W, 0))
    sheet.save("assets/sprites/hero.png")
    prev = Image.new("RGBA", sheet.size, (110, 168, 224, 255))
    prev.alpha_composite(sheet)
    prev.resize((sheet.width * 5, sheet.height * 5), Image.NEAREST).save("/tmp/hero_preview.png")
    print("frames:", ", ".join(FRAMES))


if __name__ == "__main__":
    main()
