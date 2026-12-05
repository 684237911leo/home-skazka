"""Герой Worldbound, версия 2: чиби в виде 3/4 вправо, рост 48 px (3 блока).

Рисуем не цветами, а символами палитры в «сетке символов»: так каждая точка
остаётся одним из цветов палитры, а тени дальних рук и ног и внутренние линии
берутся из той же палитры (сдвиг тона, а не затемнение).

Части:
- голова (карта 20×20, волосы прядями, лицо 3/4) и торс (карта 14×12) — нарисованы
  вручную картами символов;
- руки и ноги — «капсулы» от плеча к локтю и кисти, от бедра к колену и щиколотке,
  с тоном по стороне к свету (свет сверху слева); кисть и ботинок — карты.
Порядок слоёв: дальняя рука, дальняя нога, торс, голова, ближняя нога, ближняя рука,
кирка. Снаружи — цветной контур по материалу, внутри — линия тоном тени.

Кадр 32×48, ноги на y=47, центр x=16. Копание — кадр 48×56 (место под кирку).
Запуск: python3 tools/art/hero_v2.py → assets/sprites/hero/hero_<anim>.png
(+ превью и проверочные картинки в /tmp/hero_v2/).
"""
import math
import os
import sys

from PIL import Image

# --- палитра ------------------------------------------------------------------
# Тени сдвинуты к красно-фиолетовому и синему, блики к тёплому жёлтому.
PAL = {
    # кожа: блик, основа, тень, глубокая тень
    "k": "#ffd8b0", "S": "#f2ab80", "s": "#c87262", "q": "#94445a",
    # волосы, каштан: блик, свет, основа, тень, глубокая тень
    "h": "#d0904c", "d": "#a05e2e", "c": "#723a22", "b": "#4c2224", "a": "#2e1226",
    # глаза, рот, румянец
    "E": "#2a1636", "W": "#ffffff", "m": "#a8384a", "r": "#f48a7c",
    # футболка: блик, основа, тень, глубокая тень (синяя)
    "Y": "#6aaee8", "T": "#3a72c8", "t": "#284a98", "u": "#1e2462",
    # штаны тёмно-синие
    "Q": "#505c98", "P": "#38407a", "p": "#282a58", "n": "#1a183c",
    # кожа ремня и ботинок
    "L": "#d4955a", "M": "#a2613a", "N": "#6e3a2a", "R": "#44202a",
    # пряжка
    "G": "#ffe07a", "g": "#c88a2c",
    # контур снаружи по материалу (тёмный, цветной, не чёрный)
    "1": "#4a1a2c", "2": "#26101e", "3": "#1a1a48", "4": "#16143a", "5": "#2a1218",
    # кирка: металл и дерево
    "x": "#eef2fa", "X": "#b4bccf", "z": "#7a8298", "Z": "#4e546a",
    "w": "#d29a5a", "v": "#a86e38", "V": "#6a3c1e",
    # след удара
    "@": "#fff6dc", "%": "#ffd98a",
}
# Бордовый вариант футболки (для показа), тона в тех же ролях.
MAROON = {"Y": "#d8665e", "T": "#a83440", "t": "#76203e", "u": "#481632"}

MATERIAL = {}
for ch in "kSsqEWmr":
    MATERIAL[ch] = "skin"
for ch in "hdcba":
    MATERIAL[ch] = "hair"
for ch in "YTtu":
    MATERIAL[ch] = "shirt"
for ch in "QPpn":
    MATERIAL[ch] = "pants"
for ch in "LMNRGg":
    MATERIAL[ch] = "leather"
for ch in "xXzZwvV@%":
    MATERIAL[ch] = "tool"
OUTER = {"skin": "1", "hair": "2", "shirt": "3", "pants": "4", "leather": "5", "tool": "2"}
# Тон темнее в том же материале: для дальних рук и ног и внутренних линий.
DARKER = {
    "k": "S", "S": "s", "s": "q", "q": "q",
    "h": "d", "d": "c", "c": "b", "b": "a", "a": "a",
    "Y": "T", "T": "t", "t": "u", "u": "u",
    "Q": "P", "P": "p", "p": "n", "n": "n",
    "L": "M", "M": "N", "N": "R", "R": "R", "G": "g", "g": "N",
}

# --- голова 20×20: волосы прядями, лицо в 3/4 вправо ------------------------------
HEAD = [
    "......cc..ccc.......",
    "....ccdcccdddcc.cc..",
    "...cdhdccdhhdcdcdc..",
    "..bcdhhdcdhhddcdhdc.",
    ".bbcdhddbcdhddcdhdcc",
    "bbbcdddcbcdddcbcddc.",
    "bbacccdbbccdcbbcdcbc",
    ".abbcccbabcccbabccb.",
    ".abbbcbbabbcbbabcbb.",
    "babccbbbbbsbbbsbbsb.",
    "babcdcbbbSsbbSsbSSb.",
    ".abcdcbbaaaSbaaaSSa.",
    ".abbccsqSSSSSSSSSSS.",
    ".abbcsSqSEESSSSEESS.",
    ".abbbsqsSEWSSSSEWSk.",
    "..abcbqsSEESSSSEES..",
    "...abbbSSrSSSSSSrS..",
    "....abqsSSSSSmmSS...",
    ".....aqssSSSSSSs....",
    ".......qqssssss.....",
]
HEAD_W = 20
# строки глаз в карте головы и их столбцы
EYE_ROWS = (13, 14, 15)
EYE_COLS = ((9, 10), (15, 16))
# сколько верхних строк считать «шапкой волос» (для запаздывания волос)
HAIR_TOP = 7

# --- торс 14×12: футболка с вырезом и складками, ремень с пряжкой ------------------
TORSO = [
    "TTTTTTTqssqTTt",
    "TYYTTTTtqqtTTt",
    "TYYYTTTTttTTtu",
    "TYYTTTTTTTTttu",
    "TYTTTtTTTTTttu",
    "TTTTTTtTTTTttu",
    "tTTTTTTtTTtttu",
    "tTTTTTTTTTtttu",
    "ttTTTTTTTttuuu",
    "uutttttttttuuu",
    "MLLLLLLLLGGLMN",
    "NMMMMMMMMggMNN",
]
TORSO_W = 14

# ботинок 7×4: отворот, шов, носок с бликом, подошва; носок вправо
BOOT = [
    "LLLLLLM.",
    "MMMMMMN.",
    "NNNNNNN.",
    "MLLMMMMN",
    "MLMMMMMN",
    "RRRRRRRR",
]
# кисть 3×3
HAND = ["kSSs", "SSSs", "sSsq"]
HAND_FIST = ["SSSs", "SSss", "sqq."]

# кирка 18×18 (рукоять 14 px, головка 17 px): рукоять снизу слева, головка вверху; хват (1, 13)
PICK16 = [
    "..................",
    "....XXXXXXXX......",
    "..xxxxxxxXXXXz....",
    ".xxXXzzzzzwXXzz...",
    "xXXz.....wvzZZZZ..",
    "xXz.....wv....ZZZ.",
    "Xz.....wv......ZZ.",
    "z.....wv........Z.",
    "......wv..........",
    ".....wv...........",
    "....wv............",
    "...wv.............",
    "..wv..............",
    ".wv...............",
    "VV................",
    "V.................",
    "..................",
    "..................",
]
PICK_GRIP = (1, 13)
PICK_N = 18


# --- сетка символов ----------------------------------------------------------
class Grid:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.c = [[None] * w for _ in range(h)]

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.c[y][x]
        return None

    def set(self, x, y, ch):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.c[y][x] = ch

    def mask(self):
        return {(x, y) for y in range(self.h) for x in range(self.w) if self.c[y][x]}


def put_map(g, rows, x0, y0, dark=0, skip_rows=()):
    for y, row in enumerate(rows):
        if y in skip_rows:
            continue
        for x, ch in enumerate(row):
            if ch != ".":
                for _ in range(dark):
                    ch = DARKER.get(ch, ch)
                g.set(x0 + x, y0 + y, ch)


def layer_onto(base, part, inner=True):
    """Положить слой поверх; там, где край слоя лежит на уже нарисованном, —
    внутренняя линия тоном тени того, что под ним (селективный контур)."""
    pm = part.mask()
    if inner:
        for (x, y) in pm:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + dx, y + dy)
                if q in pm:
                    continue
                under = base.get(*q)
                if under and under not in "12345":
                    d = DARKER.get(under, under)
                    base.set(q[0], q[1], DARKER.get(d, d) if d == under else d)
    for (x, y) in pm:
        base.set(x, y, part.get(x, y))


def outer_outline(g):
    m = g.mask()
    adds = []
    for y in range(g.h):
        for x in range(g.w):
            if (x, y) in m:
                continue
            best = None
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ch = g.get(x + dx, y + dy)
                if ch and ch not in "12345":
                    mat = MATERIAL.get(ch, "skin")
                    # приоритет: волосы и кожа рисуют контур лица и головы
                    if best is None or mat in ("hair", "skin"):
                        best = mat
            if best:
                adds.append((x, y, OUTER[best]))
    for x, y, ch in adds:
        g.set(x, y, ch)


# --- капсулы рук и ног ----------------------------------------------------------
LIGHT_DIR = (-0.6, -0.8)


def capsule(g, a, b, r, tones, clip_top=None):
    """Отрезок a→b толщиной 2r. tones = (свет, основа, тень, глубокая тень)."""
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    ln = math.hypot(dx, dy) or 1e-6
    ux, uy = dx / ln, dy / ln
    nx, ny = -uy, ux
    if nx * LIGHT_DIR[0] + ny * LIGHT_DIR[1] < 0:
        nx, ny = -nx, -ny
    x0, x1 = int(min(ax, bx) - r - 1), int(max(ax, bx) + r + 2)
    y0, y1 = int(min(ay, by) - r - 1), int(max(ay, by) + r + 2)
    for y in range(y0, y1):
        if clip_top is not None and y < clip_top:
            continue
        for x in range(x0, x1):
            px, py = x + 0.5, y + 0.5
            t = ((px - ax) * ux + (py - ay) * uy) / ln
            t = max(0.0, min(1.0, t))
            cx, cy = ax + dx * t, ay + dy * t
            ox, oy = px - cx, py - cy
            if ox * ox + oy * oy > r * r:
                continue
            o = ox * nx + oy * ny
            if o > r * 0.45:
                ch = tones[0]
            elif o < -r * 0.7:
                ch = tones[3]
            elif o < -r * 0.15:
                ch = tones[2]
            else:
                ch = tones[1]
            g.set(x, y, ch)


def bend(a, c, length, forward):
    """Колено или локоть между a и c при длине звена length; изгиб в сторону forward."""
    mx, my = (a[0] + c[0]) / 2, (a[1] + c[1]) / 2
    dx, dy = c[0] - a[0], c[1] - a[1]
    d = math.hypot(dx, dy)
    h = math.sqrt(max(0.0, length * length - (d / 2) ** 2))
    nx, ny = -dy / (d or 1), dx / (d or 1)
    if nx * forward[0] + ny * forward[1] < 0:
        nx, ny = -nx, -ny
    return (mx + nx * h, my + ny * h)


def tones_dark(tones, dark):
    out = []
    for ch in tones:
        for _ in range(dark):
            ch = DARKER[ch]
        out.append(ch)
    return out


def leg(g, hip, ankle, dark, knee=None, toe_down=False):
    knee = knee or bend(hip, ankle, 4.4, (1, 0))
    pants = tones_dark("QPpn", dark)
    top = int(hip[1])  # выше бедра нога уходит под ремень
    capsule(g, hip, knee, 2.95, pants, clip_top=top)
    capsule(g, knee, ankle, 2.75, pants, clip_top=top)
    # складка на колене
    kx, ky = int(knee[0]), int(knee[1])
    if g.get(kx - 1, ky):
        g.set(kx - 1, ky, pants[2])
    boot = BOOT
    if toe_down:
        boot = ["LLLLLM", "MMMMMN", "NNNNNN", "MLMMMN", "MMMMMN", ".RRRR."]
    put_map(g, boot, int(ankle[0] - 3.5), int(ankle[1] + 0.5), dark)


def arm(g, shoulder, hand, dark, elbow=None, fist=False, forward=(0.3, 1)):
    elbow = elbow or bend(shoulder, hand, 4.6, forward)
    shirt = tones_dark("YTtu", dark)
    skin = tones_dark("kSsq", dark)
    # плечо и рукав: верхние 4 px руки в ткани
    sx, sy = shoulder
    ex, ey = elbow
    seg = math.hypot(ex - sx, ey - sy) or 1
    k = min(1.0, 3.2 / seg)
    sleeve_end = (sx + (ex - sx) * k, sy + (ey - sy) * k)
    capsule(g, sleeve_end, elbow, 1.45, skin)
    capsule(g, elbow, hand, 1.45, skin)
    capsule(g, shoulder, sleeve_end, 1.95, shirt)
    hand_map = HAND_FIST if fist else HAND
    put_map(g, hand_map, int(hand[0] - 2), int(hand[1] - 1), dark)
    return hand


# --- кирка ------------------------------------------------------------------
def pick_image(orient):
    """orient: 'up_fwd' — головкой вверх-вперёд; 'up_back' — за голову;
    'down_fwd' — удар вниз-вперёд; 'flat_fwd' — вперёд почти горизонтально."""
    n = PICK_N
    g = Grid(n, n)
    put_map(g, PICK16, 0, 0)
    gx, gy = PICK_GRIP
    if orient == "up_fwd":
        return g, (gx, gy)
    out = Grid(n, n)
    m = n - 1
    for y in range(n):
        for x in range(n):
            ch = g.get(x, y)
            if not ch:
                continue
            if orient == "up_back":
                out.set(m - x, y, ch)
            elif orient == "down_fwd":  # поворот на 90° по часовой
                out.set(m - y, x, ch)
            elif orient == "flat_fwd":  # отражение по вертикали
                out.set(x, m - y, ch)
    if orient == "up_back":
        return out, (m - gx, gy)
    if orient == "down_fwd":
        return out, (m - gy, gx)
    return out, (gx, m - gy)


def smear(g, center, r0, r1, a0, a1):
    """След удара: дуга от угла a0 до a1 (градусы, 0 — вправо, 90 — вниз)."""
    cx, cy = center
    for y in range(g.h):
        for x in range(g.w):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            d = math.hypot(dx, dy)
            if not (r0 <= d <= r1):
                continue
            a = math.degrees(math.atan2(dy, dx))
            if a0 <= a <= a1:
                t = (a - a0) / (a1 - a0)
                # тоньше к началу дуги
                if d < r1 - (r1 - r0) * (0.3 + 0.7 * t):
                    continue
                g.set(x, y, "@" if d > r1 - 1.2 else "%")


# --- сборка кадра ---------------------------------------------------------------
def frame(p, size=(32, 48), ox=0, oy=0, shirt=None):
    """p — словарь позы. ox, oy — сдвиг героя в кадре (для кадров копания)."""
    W, H = size
    g = Grid(W, H)
    bob = p.get("bob", 0)
    lean = p.get("lean", 0)
    X = lambda x: x + ox
    Y = lambda y: y + oy

    def pt(v, base):
        return (X(base[0] + v[0]), Y(base[1] + v[1]))

    hipN = (13.0 + lean * 0.5, 33.0 + bob)
    hipF = (21.0 + lean * 0.5, 33.0 + bob)
    # turn — корпус развёрнут к профилю: ближнее плечо смещается вперёд
    turn = p.get("turn", 0)
    shN = (8.5 + lean + turn, 23.5 + bob)
    shF = (23.5 + lean, 23.5 + bob)

    def ankle(v, hip_x):
        return (X(hip_x + v[0]), Y(v[1]))

    # дальняя рука
    part = Grid(W, H)
    fa = p["armF"]
    arm(part, (X(shF[0]), Y(shF[1])), pt(fa[1], shF), 1,
        elbow=pt(fa[0], shF) if fa[0] else None, fist=fa[2] if len(fa) > 2 else False)
    layer_onto(g, part, inner=False)
    # дальняя нога
    part = Grid(W, H)
    la = p["legF"]
    leg(part, (X(hipF[0]), Y(hipF[1])), ankle(la[0], 21.0), 1,
        knee=pt(la[1], hipF) if len(la) > 1 and la[1] else None, toe_down=len(la) > 2 and la[2])
    layer_onto(g, part, inner=False)
    tool = p.get("tool")
    behind = p.get("behind", False)
    if p.get("smear"):
        part = Grid(W, H)
        sm = p["smear"]
        smear(part, (X(shN[0] + sm[4]), Y(shN[1] + sm[5])), sm[0], sm[1], sm[2], sm[3])
        layer_onto(g, part, inner=False)
    if behind:
        # руки подняты за большую голову: рисуем их и кирку до головы
        near_arm_and_tool(g, p, pt, shN, X, Y, with_tool=not p.get("tool_front"))
    # торс и голова
    part = Grid(W, H)
    put_map(part, TORSO, X(9 + lean), Y(21 + bob))
    hd = p.get("hair", 0)
    put_map(part, HEAD, X(6 + lean), Y(1 + bob))
    if hd:
        # волосы отстают: верхние строки шапки сдвинуты по вертикали
        put_map(part, HEAD[:HAIR_TOP], X(6 + lean), Y(1 + bob + hd))
    if p.get("blink"):
        for c0, c1 in EYE_COLS:
            for i, r in enumerate(EYE_ROWS):
                for c in (c0, c1):
                    part.set(X(6 + lean + c), Y(1 + bob + r), "s" if i == 1 else "S")
            part.set(X(6 + lean + c0), Y(1 + bob + EYE_ROWS[1]), "E")
            part.set(X(6 + lean + c1), Y(1 + bob + EYE_ROWS[1]), "E")
    layer_onto(g, part, inner=False)
    # ближняя нога
    part = Grid(W, H)
    la = p["legN"]
    leg(part, (X(hipN[0]), Y(hipN[1])), ankle(la[0], 13.0), 0,
        knee=pt(la[1], hipN) if len(la) > 1 and la[1] else None, toe_down=len(la) > 2 and la[2])
    layer_onto(g, part)
    if not behind:
        near_arm_and_tool(g, p, pt, shN, X, Y)
    elif p.get("tool_front"):
        # кирка над головой проходит перед волосами
        draw_tool(g, tool, pt, shN)
    outer_outline(g)
    return g


def near_arm_and_tool(g, p, pt, shN, X, Y, with_tool=True):
    tool = p.get("tool") if with_tool else None
    part = Grid(g.w, g.h)
    na = p["armN"]
    arm(part, (X(shN[0]), Y(shN[1])), pt(na[1], shN), 0,
        elbow=pt(na[0], shN) if na[0] else None, fist=na[2] if len(na) > 2 else False)
    layer_onto(g, part)
    if tool:
        draw_tool(g, tool, pt, shN)
        # кисть поверх рукояти
        part = Grid(g.w, g.h)
        hx, hy = pt(na[1], shN)
        put_map(part, HAND_FIST, int(hx - 2), int(hy - 1))
        layer_onto(g, part)


def draw_tool(g, tool, pt, shN):
    orient, hand = tool
    tg, (gx, gy) = pick_image(orient)
    hx, hy = pt(hand, shN)
    part = Grid(g.w, g.h)
    for y in range(PICK_N):
        for x in range(PICK_N):
            ch = tg.get(x, y)
            if ch:
                part.set(int(hx) - gx + x, int(hy) - gy + y, ch)
    layer_onto(g, part)


def to_image(g, pal=PAL):
    img = Image.new("RGBA", (g.w, g.h), (0, 0, 0, 0))
    px = img.load()
    for y in range(g.h):
        for x in range(g.w):
            ch = g.get(x, y)
            if ch:
                hx = pal.get(ch, PAL[ch]).lstrip("#")
                px[x, y] = (int(hx[0:2], 16), int(hx[2:4], 16), int(hx[4:6], 16), 255)
    return img


# --- позы ---------------------------------------------------------------------
# Нога: (щиколотка (dx от бедра, y абсолютный), колено (dx, dy от бедра) или None, носок вниз).
# Рука: (локоть (dx, dy от плеча) или None, кисть (dx, dy от плеча), кулак).
STAND_N = ((0, 41.5),)
STAND_F = ((0, 41.5),)
ARM_DOWN_N = (None, (0.0, 7.5))
ARM_DOWN_F = (None, (0.0, 7.5))


def walk_pose(i):
    # contact, down, passing, up — дважды; корпус ниже в down, выше в up
    feetN = [(5, 41.5), (3, 41.5), (0, 41.5), (-3, 41.5), (-5, 41.5), (-4, 41.5), (0, 39.5), (3, 40.5)]
    feetF = [(-5, 41.5), (-4, 41.5), (0, 39.5), (3, 40.5), (5, 41.5), (3, 41.5), (0, 41.5), (-3, 41.5)]
    bob = [0, 1, 0, -1, 0, 1, 0, -1][i]
    swing = [-3, -2, 0, 2, 3, 2, 0, -2][i]  # ближняя рука против ближней ноги
    return {
        "bob": bob,
        "hair": [0, -1, 0, 1, 0, -1, 0, 1][i] if bob else 0,
        "legN": (feetN[i],), "legF": (feetF[i],),
        "armN": (None, (0.5 + swing, 8.3)),
        "armF": (None, (-0.5 - swing, 8.3)),
    }


def run_pose(i):
    feetN = [(6, 41.5), (2, 41.5), (-4, 41.0), (-6, 38.0), (-2, 37.5), (5, 39.5)]
    feetF = [(-6, 38.0), (-2, 37.5), (5, 39.5), (6, 41.5), (2, 41.5), (-4, 41.0)]
    bob = [0, 1, -1, 0, 1, -1][i]
    fwd_arm = ((2.5, 4), (5.5, 2.5), True)     # согнута вперёд
    back_arm = ((-3, 3.5), (-3.5, 7.5), True)  # согнута назад
    mid_arm = ((-0.5, 4.5), (1.5, 7.5), True)
    n_arm = [back_arm, back_arm, mid_arm, fwd_arm, fwd_arm, mid_arm][i]
    f_arm = [fwd_arm, fwd_arm, mid_arm, back_arm, back_arm, mid_arm][i]
    return {
        "bob": bob, "lean": 1, "hair": 1 if bob < 0 else (-1 if bob > 0 else 0),
        "legN": (feetN[i],), "legF": (feetF[i],),
        "armN": n_arm, "armF": f_arm,
    }


POSES = {
    "idle": [
        {"bob": 0, "legN": STAND_N, "legF": STAND_F, "armN": ARM_DOWN_N, "armF": ARM_DOWN_F},
        {"bob": 0, "hair": 0, "legN": STAND_N, "legF": STAND_F,
         "armN": (None, (0.5, 8.5)), "armF": ARM_DOWN_F},
        {"bob": 1, "hair": -1, "legN": STAND_N, "legF": STAND_F,
         "armN": (None, (0.5, 8.0)), "armF": (None, (-0.5, 8.0))},
        {"bob": 1, "blink": True, "legN": STAND_N, "legF": STAND_F,
         "armN": (None, (0.5, 8.0)), "armF": (None, (-0.5, 8.0))},
    ],
    "walk": [walk_pose(i) for i in range(8)],
    "run": [run_pose(i) for i in range(6)],
    "jump": [
        # сжатие перед толчком
        {"bob": 3, "hair": -1, "legN": ((1, 41.5), (3.5, 3)), "legF": ((1, 41.5), (3.5, 3)),
         "armN": (None, (-2.5, 7)), "armF": (None, (-3.5, 7))},
        # вытянулся: руки вверх, носки вниз
        {"bob": -1, "hair": 1, "legN": ((-1, 42.0), None, True), "legF": ((1, 41.5), None, True),
         "armN": ((1, -4), (2.5, -8.5)), "armF": ((0, -4), (1.5, -8.5))},
        # подъём: колени подтянуты
        {"bob": -1, "hair": 1, "legN": ((1, 39.5), (4, 4)), "legF": ((-1, 40.5), (3, 4.5), True),
         "armN": ((2, -2), (4.5, -5.5)), "armF": ((1, 2), (4, 3))},
    ],
    "fall": [
        {"bob": 0, "hair": -1, "legN": ((-2, 42.0), None, True), "legF": ((2, 41.0), (3, 4.5), True),
         "armN": ((-3.5, -1.5), (-6, -5.5)), "armF": ((3, -2.5), (5.5, -6))},
        {"bob": 0, "hair": -1, "legN": ((-1.5, 41.5), None, True), "legF": ((2.5, 41.5), (3, 4.5), True),
         "armN": ((-3.5, -2.5), (-6, -6.5)), "armF": ((3, -3.5), (5.5, -7))},
    ],
    "land": [
        {"bob": 3, "hair": -1, "legN": ((1, 41.5), (3.5, 3)), "legF": ((1, 41.5), (3.5, 3)),
         "armN": ((1, 3.5), (3.5, 6.5), True), "armF": ((0, 3.5), (2.5, 6.5), True)},
        {"bob": 1, "hair": 0, "legN": STAND_N, "legF": STAND_F,
         "armN": (None, (1.5, 8)), "armF": (None, (0.5, 8))},
    ],
    "build": [
        # рука тянется вперёд и ставит блок
        {"bob": 0, "turn": 3, "legN": STAND_N, "legF": STAND_F,
         "armN": ((3, 3.5), (7, 4), True), "armF": ARM_DOWN_F},
        {"bob": 0, "turn": 8, "legN": ((2, 41.5),), "legF": ((-1, 41.5),),
         "armN": ((5, 0.5), (11, 0)), "armF": (None, (-1.5, 7))},
        {"bob": 1, "turn": 8, "legN": ((2, 41.5),), "legF": ((-1, 41.5),),
         "armN": ((5, 1), (11, 1.5)), "armF": (None, (-1.5, 7))},
        {"bob": 0, "turn": 3, "legN": STAND_N, "legF": STAND_F,
         "armN": ((3, 3.5), (7, 4), True), "armF": ARM_DOWN_F},
    ],
    "mine": [
        # готов: кирка в руках внизу перед собой
        {"bob": 0, "turn": 6, "legN": ((3, 41.5),), "legF": ((-2, 41.5),),
         "armN": ((3, 4), (7, 5), True), "armF": ((1, 4), (2, 6), True), "tool": ("flat_fwd", (7, 5))},
        # замах за голову
        {"bob": -1, "turn": 4, "hair": 1, "behind": True, "legN": ((3, 41.5),), "legF": ((-2, 41.5),),
         "armN": ((-1, -4), (-2, -9), True), "armF": ((1, -3), (0, -8), True),
         "tool": ("up_back", (-2, -9))},
        # взмах: руки у лица спереди, кирка над головой вперёд, след удара сзади через верх
        {"bob": 0, "turn": 7, "legN": ((4, 41.5),), "legF": ((-2, 41.5),),
         "armN": ((4, -3), (9, -6), True), "armF": ((3, -2), (7, -5), True),
         "tool": ("up_fwd", (9, -6)), "smear": (13, 16, -170, -40, 4, -8)},
        # удар вниз-вперёд
        {"bob": 2, "lean": 1, "turn": 7, "hair": -1, "legN": ((5, 41.5), (4, 3)), "legF": ((-3, 41.5),),
         "armN": ((4, 2), (9, 4), True), "armF": ((3, 2), (7, 5), True),
         "tool": ("down_fwd", (9, 4))},
        # отдача: задержка на ударе
        {"bob": 2, "lean": 1, "turn": 7, "legN": ((5, 41.5), (4, 3)), "legF": ((-3, 41.5),),
         "armN": ((4, 2), (8, 3), True), "armF": ((3, 2), (6, 4), True),
         "tool": ("down_fwd", (8, 3))},
        # возврат
        {"bob": 1, "turn": 6, "legN": ((4, 41.5),), "legF": ((-2, 41.5),),
         "armN": ((3, 3), (7, 4), True), "armF": ((2, 3), (5, 5), True), "tool": ("flat_fwd", (7, 4))},
    ],
}
ORDER = ["idle", "walk", "run", "jump", "fall", "land", "mine", "build"]
# Кадры копания крупнее: 48×56, герой сдвинут на (8, 8), ноги на y=55; стройка 48×48.
BIG = {"mine": ((48, 56), 8, 8), "build": ((48, 48), 8, 0)}
FPS = {"idle": 6, "walk": 11, "run": 13, "jump": 12, "fall": 8, "land": 14, "mine": 15, "build": 10}


def render_anim(name, pal=PAL):
    size, ox, oy = BIG.get(name, ((32, 48), 0, 0))
    return [to_image(frame(p, size, ox, oy), pal) for p in POSES[name]]


def strip(frames):
    w, h = frames[0].size
    s = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        s.alpha_composite(f, (i * w, 0))
    return s


def main():
    out_dir = "assets/sprites/hero"
    os.makedirs(out_dir, exist_ok=True)
    os.makedirs("/tmp/hero_v2", exist_ok=True)
    only = sys.argv[1:] or ORDER
    for name in only:
        frames = render_anim(name)
        strip(frames).save(f"{out_dir}/hero_{name}.png")
        pal = dict(PAL, **MAROON)
        strip(render_anim(name, pal)).save(f"/tmp/hero_v2/maroon_{name}.png")
    print("ok:", ", ".join(only))


if __name__ == "__main__":
    main()
