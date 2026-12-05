"""Герой Worldbound, версия 3: скелет с постоянными костями, фронт и строгий профиль.

1. Скелет. Длины костей — константы ниже. Поза кадра — корень (таз), наклон корпуса
   и углы суставов; точки считаются прямой кинематикой, опорная стопа ставится
   двухзвенным IK (стопа стоит на земле и не скользит). Углы: 0° — кость вниз,
   положительный — вперёд (по направлению взгляда, вправо). Локоть сгибается только
   вперёд (предплечье поворачивается вперёд, локоть смотрит назад), колено — только
   назад (голень поворачивается назад, колено смотрит вперёд).
2. Пиксели по скелету. Голова и торс — карты, нарисованные вручную для фронта и
   профиля; руки и ноги — капсулы заданной толщины вдоль костей с тоном по свету;
   кисть и ботинок — карты. Дальние конечности на ступень темнее и за торсом.
3. Автопроверка каждого кадра: длины костей после округления до пикселя (±1 px),
   углы локтя и колена 0..150° в естественную сторону, опорная стопа на земле,
   кисть с киркой в точке хвата. Нарушение — ошибка сборки.

Вид спереди только у стойки (idle), всё движение — строго в профиль вправо
(влево — отражением в игре). Поворот — один кадр 3/4 между ними (из v2).

Запуск: python3 tools/art/hero_v3.py → assets/sprites/hero/hero_<anim>.png
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hero_v2 as v2  # noqa: E402  палитра, сетка символов, капсулы, контур, кирка
import pickaxe  # noqa: E402  кирка: 16 углов, pivot на конце рукояти
from hero_v2 import (PAL, MAROON, DARKER, Grid, put_map, layer_onto,  # noqa: E402
                     outer_outline, capsule, to_image, pick_image, smear, PICK_N)

# --- скелет: длины костей (px) ---------------------------------------------------
SPINE = 11.0        # таз → основание шеи
SHOULDER_DROP = 1.5  # основание шеи → плечевой сустав (вниз)
UPPER_ARM = 5.0
FOREARM = 4.5       # локоть → запястье
HAND = 1.5          # запястье → центр кисти
THIGH = 5.0
SHIN = 5.0          # колено → щиколотка
SHOULDER_HALF = 9.0  # фронт: половина ширины между центрами плеч
HIP_HALF = 3.5       # фронт: половина расстояния между центрами бёдер
GROUND_ANKLE = 42.5  # y щиколотки опорной ноги: подошва ботинка на y=47
ROOT_Y = 33.5        # y таза в покое (низ ремня)
ROOT_X = 16.0

FLEX_MAX = 150.0

# --- карты: голова спереди (симметрия по x=16) --------------------------------------
# левая половина 10 столбцов, правая — зеркальная; свет слева дописывается патчем
HEAD_FRONT_HALF = [
    ".....c.cc.",
    "...c.ccddc",
    "..ccdhhdcd",
    ".bcdhhhddc",
    "cbbcdddddb",
    ".bbccddcbc",
    "bbbbcccbbc",
    "cbbbbbbbcb",
    "abbbbcbbbb",
    "abbbbbbbbb",
    "abbbcbbSbb",
    "abbbSSbSSS",
    "abbsSaaaSS",
    "abqsSSSSSS",
    "abqsSSEESS",
    ".bqsSSEESS",
    ".absSSEESS",
    "..asSSrSSS",
    "...aqSSSSm",
    "....qssSSS",
    "......qqss",
]


def mirror_half(half):
    return [row + row[::-1] for row in half]


HEAD_FRONT = mirror_half(HEAD_FRONT_HALF)
# блик в глазах с одной стороны у обоих (сверху справа), свет слева на волосах
HEAD_FRONT_PATCH = {(7, 14): "W", (13, 14): "W", (12, 14): "E"}
# правая сторона волос в тени: блики правее середины на тон ниже
for _y, _row in enumerate(HEAD_FRONT):
    for _x, _ch in enumerate(_row):
        if _x >= 12 and _ch == "h":
            HEAD_FRONT_PATCH[(_x, _y)] = "d"
FRONT_EYES = ((6, 7), (12, 13))
FRONT_EYE_ROWS = (14, 15, 16)

# --- голова в профиль (смотрит вправо) ----------------------------------------------
# шея под точкой x=9 карты; глаз у передней части лица, нос выступает на 1 px,
# ухо в середине головы на уровне глаза, объём волос сзади, пряди назад
HEAD_SIDE = [
    "......cc..cc.......",
    "..c.ccddccddcc.c...",
    "..ccdhhdcdhhddccc..",
    ".bbcdhhddcdhhdddcc.",
    "cbbcddddbcdddddhdc.",
    ".bbccddcbbccdddddcc",
    "cbbbccccbbbcccccddc",
    ".abbbbccbbbbbbccdcc",
    "cabbbbbbbbbbbbcbcbS",
    ".abbbbbbbbbbbsbSbSS",
    "cabbbbbbbbbbsSSSSSS",
    ".abbbbbbbbbsSSSaaSS",
    "cabbbbbbsqsSSSSWES.",
    ".abbbbbsqssSSSSEES.",
    ".abbbbbbqsSSSSSEESk",
    ".abbbbbbbsSSSSSSSS.",
    "..abbbbbbsSSSSSrSm.",
    "...abbbbbqSSSSSSS..",
    "....abbbbqsSSSSSs..",
    "......aqqssssss....",
]
SIDE_NECK_X = 9.0
SIDE_EYE = ((15, 16), (12, 13, 14))

# --- торс спереди 14×12 (симметрия), сбоку 10×12 -------------------------------------
TORSO_FRONT = [
    "tTTTTTqqTTTTTt",
    "TYYTTtqqtTTTtt",
    "TYYTTTttTTTTtu",
    "TYTTTTTTTTTttu",
    "TYTTTTTTTTTttu",
    "TTTtTTTTTTtTtu",
    "TTTTtTTTTtTttu",
    "tTTTTTTTTTTttu",
    "ttTTTTTTTTTtuu",
    "uttttttttttuuu",
    "MLLLLLGGLLLMMN",
    "NMMMMMggMMMNNN",
]
TORSO_SIDE = [
    "..ttTTTTTqs.",
    ".tTYYTTTTtqT",
    "tTYYTTTTTTTT",
    "tTYTTTTTTTTt",
    "tTTTTTTtTTTt",
    "tTTTTTTTtTTt",
    "tTTTTTTTTTtt",
    "ttTTTTTTTTtt",
    "utTTTTTTTTtu",
    "uutttttttttu",
    "NMLLLLLLLLGg",
    "NNMMMMMMMMgN",
]
# в падении край футболки задирается: подол светлее и короче
TORSO_SIDE_FALL = TORSO_SIDE[:8] + ["utTTTTTTTTtt", "uttttttttttu"] + TORSO_SIDE[10:]

# --- ботинки, кисти ------------------------------------------------------------------
BOOT_SIDE = [          # щиколотка над столбцом 2
    "LLLLM...",
    "NNNNN...",
    "MLLMMMN.",
    "MLMMMMMN",
    "RRRRRRRR",
]
BOOT_SIDE_TOE = [      # носок вниз (нога в воздухе / толчок)
    "LLLLM.",
    "NNNNN.",
    "MLMMMN",
    "MLMMMMN",
    ".MMMMN.",
    "..RRRR.",
]
BOOT_FRONT = [
    "LLLLLM",
    "NNNNNN",
    "MLLMMN",
    "MLMMMN",
    "RRRRRR",
]
FIST = ["SSs", "SSs", "sqq"]
FIST_FRONT = ["kSs", "SSs", "sqs"]


# --- кинематика ---------------------------------------------------------------------
def dirv(a):
    r = math.radians(a)
    return (math.sin(r), math.cos(r))


def add(p, v, k=1.0):
    return (p[0] + v[0] * k, p[1] + v[1] * k)


def ik2(base, target, l1, l2, joint_forward):
    """Двухзвенный IK. joint_forward=True — средний сустав смотрит вперёд (колено),
    False — назад (локоть). Возвращает (угол первой кости, сгиб)."""
    dx, dy = target[0] - base[0], target[1] - base[1]
    d = math.hypot(dx, dy)
    d = max(abs(l1 - l2) + 1e-3, min(l1 + l2 - 1e-3, d))
    t = math.degrees(math.atan2(dx, dy))
    alpha = math.degrees(math.acos((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)))
    inner = math.degrees(math.acos((l1 * l1 + l2 * l2 - d * d) / (2 * l1 * l2)))
    flex = 180.0 - inner
    return (t + alpha, flex) if joint_forward else (t - alpha, flex)


class Pose:
    """Кадр в профиль: корень, наклон и суставы."""

    def __init__(self, root=(0, 0), lean=0.0, legN=None, legF=None, armN=None, armF=None,
                 hair=0, tool=None, smear=None, blink=False, toeN=False, toeF=False,
                 stance=(), tool_front=False, behind=False, fist=True, pick=None, fx=None):
        self.root = (ROOT_X + root[0], ROOT_Y + root[1])
        self.lean = lean
        self.legN, self.legF, self.armN, self.armF = legN, legF, armN, armF
        self.hair, self.tool, self.smear, self.blink = hair, tool, smear, blink
        self.toeN, self.toeF, self.stance = toeN, toeF, stance
        self.tool_front, self.behind, self.fist = tool_front, behind, fist
        # кирка отдельным спрайтом: (номер угла 0..15, точка pivot в координатах героя)
        self.pick = pick
        # эффекты поверх фона: ("smear", (x0, y0)) — след от точки, ("hit", n) — искры
        # и крошка n-й фазы (1 — вспышка, 2 — крошка, 3 — крошка падает)
        self.fx = fx


def solve(p):
    """Точки скелета позы. Нога: ('ik', x_щиколотки_отн_таза, y_щиколотки) или
    ('fk', угол_бедра, сгиб_колена). Рука: ('ik', dx, dy от плеча) или ('fk', угол, сгиб)."""
    j = {"root": p.root}
    # наклон: плюс — корпус вперёд (+x). Вверх по позвоночнику — dirv(180 − lean).
    neck = add(p.root, dirv(180 - p.lean), SPINE)
    j["neck"] = neck
    sh = add(neck, dirv(-p.lean), SHOULDER_DROP)
    j["shoulder"] = sh
    for side in ("N", "F"):
        hip = (p.root[0] - (0.0 if side == "N" else 1.0), p.root[1])
        leg = p.legN if side == "N" else p.legF
        if leg[0] == "ik":
            h, k = ik2(hip, (p.root[0] + leg[1], leg[2]), THIGH, SHIN, True)
        else:
            h, k = leg[1], leg[2]
        knee = add(hip, dirv(h), THIGH)
        ankle = add(knee, dirv(h - k), SHIN)
        j["hip" + side], j["knee" + side], j["ankle" + side] = hip, knee, ankle
        j["kflex" + side] = k
        j["thigh" + side] = h
        s = (sh[0] - (0.0 if side == "N" else 1.0), sh[1])
        arm = p.armN if side == "N" else p.armF
        if arm[0] == "ik":
            a, e = ik2(s, (s[0] + arm[1], s[1] + arm[2]), UPPER_ARM, FOREARM + HAND, False)
        else:
            a, e = arm[1], arm[2]
        elbow = add(s, dirv(a), UPPER_ARM)
        wrist = add(elbow, dirv(a + e), FOREARM)
        hand = add(wrist, dirv(a + e), HAND)
        j["sh" + side], j["elbow" + side], j["wrist" + side], j["hand" + side] = s, elbow, wrist, hand
        j["eflex" + side] = e
        j["upper" + side] = a
    return j


def check(name, i, p, j):
    """Автопроверка кадра: длины, углы, опора, хват."""
    r = lambda q: (round(q[0] - 0.5), round(q[1] - 0.5))
    errs = []

    def length(a, b, L, what):
        pa, pb = r(j[a]), r(j[b])
        d = math.hypot(pa[0] - pb[0], pa[1] - pb[1])
        if abs(d - L) > 1.0 + 1e-6:
            errs.append(f"{what}: {d:.2f} вместо {L}")
        return d

    log = []
    for s in ("N", "F"):
        log.append(f"плечо{s} {length('sh' + s, 'elbow' + s, UPPER_ARM, 'плечо' + s):.1f}")
        log.append(f"предпл{s} {length('elbow' + s, 'wrist' + s, FOREARM, 'предплечье' + s):.1f}")
        log.append(f"бедро{s} {length('hip' + s, 'knee' + s, THIGH, 'бедро' + s):.1f}")
        log.append(f"голень{s} {length('knee' + s, 'ankle' + s, SHIN, 'голень' + s):.1f}")
        for key, nm in (("eflex", "локоть"), ("kflex", "колено")):
            v = j[key + s]
            if not (-1e-6 <= v <= FLEX_MAX):
                errs.append(f"{nm}{s} {v:.0f}° вне 0..{FLEX_MAX:.0f}°")
    log.append(f"позвоночник {length('root', 'neck', SPINE, 'позвоночник'):.1f}")
    for s in p.stance:
        if abs(j["ankle" + s][1] - GROUND_ANKLE) > 0.6:
            errs.append(f"опорная стопа {s} не на земле: y={j['ankle' + s][1]:.1f}")
    if errs:
        raise SystemExit(f"{name}[{i}]: " + "; ".join(errs))
    return ", ".join(log)


# --- рисование ----------------------------------------------------------------------
def tones(seq, dark):
    out = []
    for ch in seq:
        for _ in range(dark):
            ch = DARKER[ch]
        out.append(ch)
    return out


def draw_leg(g, hip, knee, ankle, dark, toe, clip):
    pants = tones("QPpn", dark)
    capsule(g, hip, knee, 2.45, pants, clip_top=clip)
    capsule(g, knee, ankle, 2.2, pants, clip_top=clip)
    boot = BOOT_SIDE_TOE if toe else BOOT_SIDE
    put_map(g, boot, int(round(ankle[0] - 2.5)), int(round(ankle[1] + 0.5)) - (1 if toe else 0), dark)


def draw_arm(g, sh, elbow, wrist, hand, dark, fist_map=FIST):
    shirt = tones("YTtu", dark)
    skin = tones("kSsq", dark)
    # рукав: первые 3 px плеча в ткани
    v = (elbow[0] - sh[0], elbow[1] - sh[1])
    L = math.hypot(*v) or 1
    sleeve_end = add(sh, v, 3.0 / L)
    capsule(g, sleeve_end, elbow, 1.4, skin)
    capsule(g, elbow, wrist, 1.4, skin)
    capsule(g, sh, sleeve_end, 1.95, shirt)
    put_map(g, fist_map, int(round(hand[0] - 1.5)), int(round(hand[1] - 1.5)), dark)


def draw_tool(g, tool, j):
    orient, grip_hand = tool
    tg, (gx, gy) = pick_image(orient)
    hx, hy = j["hand" + grip_hand]
    part = Grid(g.w, g.h)
    for y in range(PICK_N):
        for x in range(PICK_N):
            ch = tg.get(x, y)
            if ch:
                part.set(int(round(hx - 0.5)) - gx + x, int(round(hy - 0.5)) - gy + y, ch)
    layer_onto(g, part)


def shift(j, ox, oy):
    return {k: ((v[0] + ox, v[1] + oy) if isinstance(v, tuple) else v) for k, v in j.items()}


def render_side(p, size=(32, 48), off=(0, 0)):
    W, H = size
    j = shift(solve(p), *off)
    g = Grid(W, H)
    clip = int(round(j["root"][1] + 0.5))

    def part():
        return Grid(W, H)

    # дальняя рука и нога
    q = part()
    draw_arm(q, j["shF"], j["elbowF"], j["wristF"], j["handF"], 1)
    layer_onto(g, q, inner=False)
    q = part()
    draw_leg(q, j["hipF"], j["kneeF"], j["ankleF"], 1, p.toeF, clip)
    layer_onto(g, q, inner=False)
    if p.smear:
        q = part()
        r0, r1, a0, a1, cx, cy = p.smear
        smear(q, (j["shoulder"][0] + cx, j["shoulder"][1] + cy), r0, r1, a0, a1)
        layer_onto(g, q, inner=False)
    if p.behind:
        if p.tool and not p.tool_front:
            draw_tool(g, p.tool, j)
        q = part()
        draw_arm(q, j["shN"], j["elbowN"], j["wristN"], j["handN"], 0)
        layer_onto(g, q)
    # торс: строки сдвигаются по наклону (заранее заданный сдвиг строк, без поворота пикселей)
    q = part()
    root, neck = j["root"], j["neck"]
    rows = TORSO_SIDE_FALL if p.hair < 0 and not p.stance else TORSO_SIDE
    n = len(rows)
    for i, row in enumerate(rows):
        t = (n - 1 - i) / (n - 1)  # 1 — верх, 0 — низ
        x = root[0] + (neck[0] - root[0]) * t - 6.0
        y = int(round(root[1] - 0.5)) - n + 1 + i
        put_map(q, [row], int(round(x)), y)
    # голова
    hx = int(round(neck[0] - SIDE_NECK_X - 0.5))
    hy = int(round(neck[1] - 0.5)) - len(HEAD_SIDE)
    # волосы осели (hair > 0): верх головы целиком рисуется сдвинутым, базовые строки
    # макушки не рисуем, иначе широкая строка торчит рядом с прядями
    put_map(q, HEAD_SIDE, hx, hy, skip_rows=range(7 if p.hair > 0 else 0))
    if p.hair:
        put_map(q, HEAD_SIDE[:7], hx, hy + p.hair)
    if p.blink:
        (ex0, ex1), erows = SIDE_EYE
        for r_ in erows:
            for c in (ex0, ex1):
                q.set(hx + c, hy + r_, "S")
        q.set(hx + ex0, hy + erows[1], "E")
        q.set(hx + ex1, hy + erows[1], "E")
    head_mask = {(x, y) for (x, y) in q.mask() if y < int(round(neck[1] - 0.5))}
    layer_onto(g, q, inner=False)
    # ближняя нога и рука
    q = part()
    draw_leg(q, j["hipN"], j["kneeN"], j["ankleN"], 0, p.toeN, clip)
    layer_onto(g, q)
    g.head_mask, g.pick_mask = head_mask, set()
    if p.pick:
        idx, (px_, py_) = p.pick
        q = part()
        pg = pickaxe.render(idx)
        ox = int(round(px_ + off[0] - pickaxe.PIVOT[0] - 0.5))
        oy = int(round(py_ + off[1] - pickaxe.PIVOT[1] - 0.5))
        for (x, y) in pg.mask():
            q.set(x + ox, y + oy, pg.get(x, y))
        g.pick_mask = q.mask()
        layer_onto(g, q)
        q = part()
        draw_arm(q, j["shN"], j["elbowN"], j["wristN"], j["handN"], 0)
        g.arm_mask = q.mask()
        layer_onto(g, q)
        outer_outline(g)
        draw_fx(g, p, j, off)
        return g, j
    if not p.behind:
        q = part()
        draw_arm(q, j["shN"], j["elbowN"], j["wristN"], j["handN"], 0)
        layer_onto(g, q)
        if p.tool:
            draw_tool(g, p.tool, j)
            q = part()
            h = j["handN"]
            put_map(q, FIST, int(round(h[0] - 1.5)), int(round(h[1] - 1.5)))
            layer_onto(g, q)
    elif p.tool_front and p.tool:
        draw_tool(g, p.tool, j)
    outer_outline(g)
    return g, j


# --- фронт ----------------------------------------------------------------------------
def render_front(chest=0, head=0, hair=0, blink=0, arm_sway=0.0, look=0, side_head=False):
    """Стойка лицом к игроку. chest — подъём груди и плеч (−1 вверх), head — голова
    с задержкой, hair — волосы ещё позже. side_head — голова уже в профиль (поворот:
    голова ведёт, тело догоняет)."""
    W, H = 32, 48
    g = Grid(W, H)
    # ноги прямо, носки к зрителю
    for side, hx in (("L", 12.5), ("R", 19.5)):
        q = Grid(W, H)
        dark = 0 if side == "L" else 1
        hip, ankle = (hx, ROOT_Y), (hx, GROUND_ANKLE)
        knee = (hx, ROOT_Y + 4.5)
        pants = tones("QPpn", dark)
        capsule(q, hip, knee, 2.45, pants, clip_top=34)
        capsule(q, knee, ankle, 2.45, pants, clip_top=34)
        put_map(q, BOOT_FRONT, int(hx - 3), 43, dark)
        layer_onto(g, q, inner=False)
    # торс
    q = Grid(W, H)
    put_map(q, TORSO_FRONT, 9, 22 + chest)
    layer_onto(g, q, inner=False)
    # руки вдоль тела, локти чуть внутрь
    for side, sx in (("L", 7.0), ("R", 25.0)):
        q = Grid(W, H)
        dark = 0 if side == "L" else 1
        sgn = -1 if side == "L" else 1
        sh = (sx, 24.0 + chest)
        elbow = add(sh, dirv(-sgn * (4 + arm_sway)), UPPER_ARM)   # плечо чуть наружу
        wrist = add(elbow, dirv(sgn * 8), FOREARM)                 # предплечье чуть внутрь
        hand = add(wrist, dirv(sgn * 8), HAND)
        draw_arm(q, sh, elbow, wrist, hand, dark, FIST_FRONT)
        layer_onto(g, q)
    # голова
    q = Grid(W, H)
    if side_head:
        # шея профильной головы (SIDE_NECK_X) над серединой торса, низ головы там же,
        # где у фронтальной
        put_map(q, HEAD_SIDE, int(round(16.0 - SIDE_NECK_X - 0.5)), 22 - len(HEAD_SIDE) + head)
        layer_onto(g, q, inner=False)
        outer_outline(g)
        return g
    hy = 1 + head
    # hair > 0: волосы осели — верхние строки макушки не рисуем, их место займёт сдвиг вниз
    top = 8 if hair > 0 else 0
    put_map(q, HEAD_FRONT, 6, hy, skip_rows=range(top))
    for (x, y), ch in HEAD_FRONT_PATCH.items():
        if y >= top:
            q.set(6 + x, hy + y, ch)
    if hair:
        put_map(q, HEAD_FRONT[:8], 6, hy + hair)
        for (x, y), ch in HEAD_FRONT_PATCH.items():
            if y < 8:
                q.set(6 + x, hy + hair + y, ch)
    if look:
        # взгляд вбок перед поворотом: зрачки на 1 px по направлению
        for c0, c1 in FRONT_EYES:
            for r_ in FRONT_EYE_ROWS:
                row = [q.get(6 + c, hy + r_) for c in (c0, c1)]
                q.set(6 + c0, hy + r_, "S")
                q.set(6 + c1, hy + r_, "S")
                q.set(6 + c0 + look, hy + r_, row[0])
                q.set(6 + c1 + look, hy + r_, row[1])
    if blink:
        # 1 — веко наполовину, 2 — глаз закрыт
        for c0, c1 in FRONT_EYES:
            for c in (c0, c1):
                if blink == 1:
                    q.set(6 + c, hy + FRONT_EYE_ROWS[0], "S")
                    q.set(6 + c, hy + FRONT_EYE_ROWS[1], "E")
                    q.set(6 + c, hy + FRONT_EYE_ROWS[2], "E")
                else:
                    for r_ in FRONT_EYE_ROWS:
                        q.set(6 + c, hy + r_, "S")
                    q.set(6 + c, hy + FRONT_EYE_ROWS[1], "E")
    layer_onto(g, q, inner=False)
    outer_outline(g)
    return g


# --- позы -----------------------------------------------------------------------------
def walk(i):
    # contact, down, passing, up дважды. Опорная стопа уезжает назад на 2 px за кадр.
    # (опора, щиколотка опорной x, нога в воздухе: (угол бедра, сгиб колена), корень y)
    k = i % 4
    stance_x = [4.0, 2.0, 0.0, -2.0][k]
    root_y = [0, 1, 0, -1][k]
    swing = [("ik", -4.0, GROUND_ANKLE, True), ("fk", -18, 40, True), ("fk", 12, 55, False),
             ("fk", 30, 25, False)][k]
    arm_fwd = [-22, -12, 0, 12][k]   # рука против своей ноги
    lead = "N" if i < 4 else "F"
    st = ("ik", stance_x, GROUND_ANKLE)
    sw = (swing[0], swing[1], swing[2])
    legN, legF = (st, sw) if lead == "N" else (sw, st)
    toeN = (lead == "F" and swing[3])
    toeF = (lead == "N" and swing[3])
    stance = (lead,) + (("F" if lead == "N" else "N",) if k == 0 else ())
    aN = arm_fwd if lead == "F" else -arm_fwd
    return Pose(root=(0, root_y), legN=legN, legF=legF,
                armN=("fk", aN, 12 + max(0, aN) * 0.5), armF=("fk", -aN, 12 + max(0, -aN) * 0.5),
                hair=[0, -1, 0, 1][k] if root_y else 0, toeN=toeN, toeF=toeF, stance=stance)


def run(i):
    k = i % 3
    lead = "N" if i < 3 else "F"
    # контакт, толчок, полёт
    if k == 0:
        st, sw, root_y = ("ik", 3.0, GROUND_ANKLE), ("fk", -40, 95), 0
        stance = (lead,)
    elif k == 1:
        st, sw, root_y = ("ik", -1.5, GROUND_ANKLE), ("fk", 10, 110), 1
        stance = (lead,)
    else:
        st, sw, root_y = ("fk", -35, 50), ("fk", 55, 70), -2
        stance = ()
    legN, legF = (st, sw) if lead == "N" else (sw, st)
    a = [-50, -25, 35][k]   # рука ближней стороны (противофаза ноге)
    aN = a if lead == "F" else -a
    return Pose(root=(0, root_y), lean=12, legN=legN, legF=legF,
                armN=("fk", aN, 95), armF=("fk", -aN, 95),
                hair=1 if root_y < 0 else (-1 if root_y > 0 else 0),
                toeN=(lead == "F" and k == 0) or (k == 2 and lead == "N"),
                toeF=(lead == "N" and k == 0) or (k == 2 and lead == "F"),
                stance=stance)


def poses():
    P = {}
    P["walk"] = [walk(i) for i in range(8)]
    P["run"] = [run(i) for i in range(6)]
    P["jump"] = [
        # сжатие перед толчком
        Pose(root=(0, 3), lean=6, legN=("ik", 1.5, GROUND_ANKLE), legF=("ik", 0.5, GROUND_ANKLE),
             armN=("fk", -35, 30), armF=("fk", -40, 30), hair=-1, stance=("N", "F")),
        # вытянулся вверх: ноги прямые, носки вниз, руки вверх
        Pose(root=(0, -1), legN=("fk", 0, 4), legF=("fk", -6, 8), armN=("fk", -45, 15),
             armF=("fk", -35, 20), hair=1, toeN=True, toeF=True),
        # подъём: колени подтянуты
        Pose(root=(0, -1), legN=("fk", 70, 110), legF=("fk", 30, 100), armN=("fk", 75, 15),
             armF=("fk", 55, 30), hair=1, toeF=True),
    ]
    P["fall"] = [
        Pose(root=(0, 0), legN=("fk", 15, 30), legF=("fk", -10, 20), armN=("fk", 80, 25),
             armF=("fk", -120, 0), hair=-1, toeN=True, toeF=True),
        Pose(root=(0, 0), legN=("fk", 18, 35), legF=("fk", -8, 25), armN=("fk", 70, 30),
             armF=("fk", -130, 0), hair=-1, toeN=True, toeF=True),
    ]
    P["land"] = [
        Pose(root=(0, 3), lean=8, legN=("ik", 2.0, GROUND_ANKLE), legF=("ik", -1.0, GROUND_ANKLE),
             armN=("fk", 35, 40), armF=("fk", 25, 40), hair=-1, stance=("N", "F")),
        Pose(root=(0, 1), lean=3, legN=("ik", 1.0, GROUND_ANKLE), legF=("ik", -0.5, GROUND_ANKLE),
             armN=("fk", 10, 25), armF=("fk", 5, 25), stance=("N", "F")),
    ]
    P["build"] = [
        Pose(legN=("ik", 1.0, GROUND_ANKLE), legF=("ik", -1.0, GROUND_ANKLE),
             armN=("fk", 40, 70), armF=("fk", -5, 20), stance=("N", "F")),
        Pose(lean=4, legN=("ik", 2.5, GROUND_ANKLE), legF=("ik", -1.5, GROUND_ANKLE),
             armN=("fk", 85, 8), armF=("fk", -10, 20), stance=("N", "F"), fist=False),
        Pose(root=(0, 1), lean=4, legN=("ik", 2.5, GROUND_ANKLE), legF=("ik", -1.5, GROUND_ANKLE),
             armN=("fk", 80, 10), armF=("fk", -10, 20), stance=("N", "F"), fist=False),
        Pose(legN=("ik", 1.0, GROUND_ANKLE), legF=("ik", -1.0, GROUND_ANKLE),
             armN=("fk", 40, 70), armF=("fk", -5, 20), stance=("N", "F")),
    ]
    return P


KEYS = poses()   # ключевые позы v3 — опорные для промежуточных кадров


# --- промежуточные кадры: интерполяция поз скелета ------------------------------------
def ease(t):
    """Плавный вход и выход (на остановках и разворотах)."""
    return t * t * (3 - 2 * t)


def limb_angles(p, side, kind):
    j = solve(p)
    if kind == "leg":
        return j["thigh" + side], j["kflex" + side]
    return j["upper" + side], j["eflex" + side]


def lerp_limb(p0, p1, side, kind, t):
    a = getattr(p0, kind + side)
    b = getattr(p1, kind + side)
    if a[0] == "ik" and b[0] == "ik":
        if kind == "arm":
            # кисть идёт по дуге вокруг плеча (угол и вынос), а не по хорде через плечо
            a0, a1 = math.atan2(a[1], a[2]), math.atan2(b[1], b[2])
            da = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
            r = math.hypot(a[1], a[2]) + (math.hypot(b[1], b[2]) - math.hypot(a[1], a[2])) * t
            ang = a0 + da * t
            return ("ik", r * math.sin(ang), r * math.cos(ang))
        return ("ik", a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)
    x0, y0 = limb_angles(p0, side, kind)
    x1, y1 = limb_angles(p1, side, kind)
    return ("fk", x0 + (x1 - x0) * t, max(0.0, y0 + (y1 - y0) * t))


def lerp_pose(p0, p1, t):
    """Поза между двумя ключами: корень и наклон — линейно, суставы — по углам,
    опорные стопы — по точке на земле (IK). Дискретное (кирка, моргание) — от ближнего ключа."""
    near = p0 if t < 0.5 else p1
    q = Pose()
    q.root = (p0.root[0] + (p1.root[0] - p0.root[0]) * t, p0.root[1] + (p1.root[1] - p0.root[1]) * t)
    q.lean = p0.lean + (p1.lean - p0.lean) * t
    for side in ("N", "F"):
        setattr(q, "leg" + side, lerp_limb(p0, p1, side, "leg", t))
        setattr(q, "arm" + side, lerp_limb(p0, p1, side, "arm", t))
    q.stance = tuple(x for x in p0.stance if x in p1.stance)
    for k in ("hair", "tool", "smear", "blink", "toeN", "toeF", "tool_front", "behind", "fist"):
        setattr(q, k, getattr(near, k))
    return q


def timeline(keys, marks):
    """marks — позиции на шкале ключей: 2 — ключ 2, 2.5 — середина между 2 и 3 (с easing)."""
    out = []
    for m in marks:
        i = int(math.floor(m))
        t = m - i
        if t < 1e-6:
            out.append(keys[i])
        else:
            out.append(lerp_pose(keys[i], keys[(i + 1) % len(keys)], ease(t)))
    return out


def lag_hair(frames, lag=2, squash=True):
    """Волосы отстают от тела на lag кадров: тело пошло вниз — волосы ещё выше.
    squash=False — только «тянутся» вверх при опускании, без сплющивания при подъёме
    (в коротком цикле шага растяжение → норма → сплющивание мигает контуром)."""
    ys = [f.root[1] for f in frames]
    n = len(frames)
    for i, f in enumerate(frames):
        d = ys[(i - lag) % n] - ys[i]
        f.hair = max(-1, min(1 if squash else 0, int(round(d))))
    return frames


# подпрыгивание корня по шагу: contact, down, down, passing, up, up. Каждый уровень либо
# держится 2 кадра, либо лежит между соседними (монотонно) — иначе голова мигает на 1 px.
# Бег: два уровня (контакт и «вниз» ниже, толчок и полёт выше): при трёх уровнях на 5 кадров
# один кадр неизбежно скачет туда-обратно или на 2 px, и волосы с задержкой мигают.
WALK_BOB = [0, 1, 1, 0, -1, -1]
RUN_BOB = [1, 1, 0, 0, 0]


def gait(n, kind):
    """Цикл ходьбы или бега из n кадров: фаза ноги задаёт точку стопы, опорная стопа
    едет назад равномерно (по земле не скользит), переносимая — по дуге; корень и руки
    — по таблицам ключей contact/down/passing/up, между ключами плавно."""
    frames = []
    for i in range(n):
        phi = i / n
        legs = {}
        stance = []
        for side, off in (("N", 0.0), ("F", 0.5)):
            f = (phi + off) % 1.0
            if kind == "walk":
                if f < 0.5:
                    x, y = 4.0 - 16.0 * f, GROUND_ANKLE
                else:
                    u = (f - 0.5) / 0.5
                    x, y = -4.0 + 8.0 * ease(u), GROUND_ANKLE - 3.0 * math.sin(math.pi * u)
            else:
                if f < 0.4:
                    x, y = 3.0 - 17.5 * f, GROUND_ANKLE
                else:
                    u = (f - 0.4) / 0.6
                    x, y = -4.0 + 7.0 * ease(u), GROUND_ANKLE - 5.0 * math.sin(math.pi * u) ** 0.8
            legs[side] = (x, y)
        # корень: по шагу (полцикла) contact 0, down +1, passing 0, up −1
        v = (phi % 0.5) / 0.5
        if kind == "walk":
            ry = WALK_BOB[int(v * 6 + 1e-6) % 6]
            lean = 0
            amp, flex = 22.0, 12.0
        else:
            ry = RUN_BOB[int(v * 5 + 1e-6) % 5]
            lean = 12
            amp, flex = 50.0, 95.0
        root = (ROOT_X, ROOT_Y + ry)
        hip_y = root[1]
        for side in ("N", "F"):
            x, y = legs[side]
            hipx = root[0] - (0.0 if side == "N" else 1.0)
            d = math.hypot(x + (root[0] - hipx), y - hip_y)
            if abs(y - GROUND_ANKLE) < 1e-6 and d <= THIGH + SHIN - 0.02:
                stance.append(side)
        aN = -amp * math.cos(2 * math.pi * phi)
        if kind == "walk":
            armN = ("fk", aN, flex + max(0.0, aN) * 0.5)
            armF = ("fk", -aN, flex + max(0.0, -aN) * 0.5)
        else:
            armN = ("fk", aN, flex)
            armF = ("fk", -aN, flex)
        p = Pose(root=(0, ry), lean=lean,
                 legN=("ik", legs["N"][0], legs["N"][1]), legF=("ik", legs["F"][0], legs["F"][1]),
                 armN=armN, armF=armF, stance=tuple(stance),
                 toeN="N" not in stance and legs["N"][1] < GROUND_ANKLE - 0.3,
                 toeF="F" not in stance and legs["F"][1] < GROUND_ANKLE - 0.3)
        frames.append(p)
    return lag_hair(frames, 1)


def anim_poses():
    K = KEYS
    A = {}
    A["walk"] = gait(12, "walk")
    A["run"] = gait(10, "run")
    # прыжок: присед (антиципация), глубже, толчок, взлёт, вершина
    A["jump"] = lag_hair([
        lerp_pose(K["land"][1], K["jump"][0], 0.5), K["jump"][0], K["jump"][1],
        lerp_pose(K["jump"][1], K["jump"][2], 0.6), K["jump"][2]], 1)
    for f in A["jump"][2:]:
        f.hair = 1
    # падение: руки и ноги машут по кругу — у каждой конечности своя фаза (сдвиг на
    # четверть цикла), поэтому 4 кадра разные и нет «туда-обратно» одной позой
    f0, f1 = K["fall"]
    A["fall"] = []
    for k in range(4):
        th = k * math.pi / 2
        q = lerp_pose(f0, f1, (1 - math.cos(th)) / 2)
        for side, kind, ph in (("N", "arm", 0.0), ("F", "arm", 0.5), ("N", "leg", 1.0), ("F", "leg", 1.5)):
            t = (1 - math.cos(th - ph * math.pi / 2)) / 2
            setattr(q, kind + side, lerp_limb(f0, f1, side, kind, t))
        q.hair = -1
        A["fall"].append(q)
    # приземление: сразу удар (присед), затем плавно выпрямляется до стойки
    stand = Pose(legN=("ik", 1.0, GROUND_ANKLE), legF=("ik", -1.0, GROUND_ANKLE),
                 armN=("fk", 5, 15), armF=("fk", -5, 15), stance=("N", "F"))
    l0, l1 = K["land"]
    A["land"] = [l0, lerp_pose(l0, l1, 0.5), l1, stand]
    # стройка: рука тянется вперёд, ставит блок, возвращается
    A["build"] = timeline(K["build"], [0, 0.5, 1, 2, 2.5, 3])
    return A



# --- копание v2: кирка отдельным спрайтом, три варианта по цели ---------------------
# крошка породы для эффекта удара
PAL.setdefault("6", "#5e5048")
PAL.setdefault("7", "#9c8a76")

MINE_FPS = 24            # тик анимации; длительность кадра — число тиков
FOOT_N, FOOT_F = 22.0, 11.0   # стопы стоят на месте весь цикл (x щиколотки, коорд. героя)
# клетка цели в координатах героя (герой посередине своей колонки, ноги на y=48):
# соседняя колонка x 24..40; ряды: верх — на уровне головы, вперёд — грудь, вниз — колени
MINE_TARGET = {"up": (24, 0, 40, 16), "fwd": (24, 16, 40, 32), "down": (24, 32, 40, 48)}
MINE_VARIANTS = ("fwd", "up", "down")

# кадр: (имя, корень (dx, dy), наклон, угол кирки 0..15, pivot (x, y), подъём передней
# стопы, тики, эффект). Эффект: "smear" — след от прошлого кадра, "hit1..3" — искры, крошка.
MINE_KEYS = {
    "fwd": [
        ("готов", (0, 1), 4, 1, (23.0, 31.0), 0.0, 3, None),
        ("подъём", (-0.5, 1), -4, 2, (24.0, 26.0), 0.0, 2, None),
        ("замах", (-1, 0), -10, 2, (23.0, 23.5), 1.5, 4, None),
        ("взмах", (0, 1), 4, 1, (26.5, 22.0), 0.0, 1, "smear"),
        ("удар", (1, 2), 12, 0, (28.0, 22.5), 0.0, 2, "hit1"),
        ("удар", (1, 2), 13, 0, (28.0, 23.0), 0.0, 2, "hit2"),
        ("отдача", (0.5, 1), 8, 1, (27.0, 24.0), 0.0, 2, "hit3"),
        ("возврат", (0, 1), 5, 1, (24.5, 28.5), 0.0, 2, None),
    ],
    "down": [
        ("готов", (0, 1), 4, 0, (23.5, 32.0), 0.0, 3, None),
        ("подъём", (-0.5, 1), -4, 2, (24.0, 26.0), 0.0, 2, None),
        ("замах", (-1, 0), -10, 2, (23.0, 23.5), 1.5, 4, None),
        ("взмах", (0.5, 1), 8, 0, (27.0, 25.0), 0.0, 1, "smear"),
        ("удар", (1, 3), 16, 15, (26.0, 31.5), 0.0, 2, "hit1"),
        ("удар", (1, 3), 17, 15, (26.0, 32.0), 0.0, 2, "hit2"),
        ("отдача", (0.5, 2), 12, 0, (26.0, 30.0), 0.0, 2, "hit3"),
        ("возврат", (0, 1), 6, 0, (24.5, 31.0), 0.0, 2, None),
    ],
    # верх: удар снизу вверх (из-за крупной головы рубить сверху по клетке на уровне
    # головы нельзя — кирка прошла бы сквозь голову). Замах вниз-назад с приседом,
    # взмах вверх, бьёт верхний клюв (MINE_LEAD), корпус выпрямляется и отклоняется назад.
    "up": [
        ("готов", (0, 1), 2, 1, (23.0, 30.0), 0.0, 3, None),
        ("подъём", (0, 2), 6, 15, (21.5, 32.0), 0.0, 2, None),
        ("замах", (-0.5, 2), 10, 14, (20.0, 34.0), 0.0, 4, None),
        ("взмах", (0, 1), 0, 0, (24.0, 28.0), 0.0, 1, "smear"),
        ("удар", (0.5, 1), -6, 1, (25.0, 24.0), 1.0, 2, "hit1"),
        ("удар", (0.5, 1), -7, 1, (25.0, 24.5), 1.0, 2, "hit2"),
        ("отдача", (0.5, 1), -3, 0, (24.5, 26.0), 0.0, 2, "hit3"),
        ("возврат", (0, 1), 1, 1, (23.5, 29.0), 0.0, 2, None),
    ],
}


# какой клюв бьёт: 0 — нижний (удар сверху, по часовой), 1 — верхний (снизу вверх)
MINE_LEAD = {"fwd": 0, "down": 0, "up": 1}


def mine_tip(idx, pivot, lead=0):
    t = pickaxe.tips(idx)[lead]
    return (pivot[0] + t[0], pivot[1] + t[1])


def mine_pose(root, lean, idx, pivot, lift, fx):
    """Поза кадра копания: стопы на месте (IK), кисти на рукояти (IK к pivot)."""
    rx = ROOT_X + root[0]
    yN = GROUND_ANKLE - lift
    legs = dict(legN=("ik", FOOT_N - rx, yN), legF=("ik", FOOT_F - rx, GROUND_ANKLE))
    tmp = Pose(root=root, lean=lean, armN=("fk", 0, 0), armF=("fk", 0, 0), **legs)
    j = solve(tmp)
    g2 = pickaxe.grip2(idx)
    hF = pivot                                   # дальняя кисть — на конце рукояти
    hN = (pivot[0] + g2[0], pivot[1] + g2[1])    # ближняя — чуть дальше по рукояти
    armN = ("ik", hN[0] - j["shN"][0], hN[1] - j["shN"][1])
    armF = ("ik", hF[0] - j["shF"][0], hF[1] - j["shF"][1])
    stance = ("F",) if lift > 0 else ("N", "F")
    return Pose(root=root, lean=lean, armN=armN, armF=armF, stance=stance, toeN=lift > 0,
                pick=(idx, pivot), fx=fx, **legs)


def _mine_ok(variant, name, p):
    """Пригодна ли поза: кисти достают до рукояти, опорные стопы на земле, кирка и
    ближняя рука не лежат на голове, у удара кончик в клетке цели."""
    j = solve(p)
    idx, pv = p.pick
    g2 = pickaxe.grip2(idx)
    for hand, want in (("handF", pv), ("handN", (pv[0] + g2[0], pv[1] + g2[1]))):
        if math.hypot(j[hand][0] - want[0], j[hand][1] - want[1]) > 0.9:
            return False
    for s_ in p.stance:
        if abs(j["ankle" + s_][1] - GROUND_ANKLE) > 0.5:
            return False
    if name == "удар":
        tx, ty = mine_tip(idx, pv, MINE_LEAD[variant])
        x0, y0, x1, y1 = MINE_TARGET[variant]
        if not (x0 + 0.5 <= tx < x1 - 0.5 and y0 + 0.5 <= ty < y1 - 0.5):
            return False
    g, _ = render_side(p, (64, 64), (16, 16))
    if g.arm_mask & g.head_mask:
        return False
    if name == "удар":
        px_, py_ = int(math.floor(tx + 16)), int(math.floor(ty + 16))
        if not any((px_ + dx, py_ + dy) in g.pick_mask for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
            return False
    return not (g.pick_mask & g.head_mask)


def _fit(variant, name, root, lean, idx, pivot, lift):
    """Ближайшая к задуманной точка хвата (шаг 0,5 px, до 3 px), при которой поза
    пригодна. Угол кирки не меняется: если точки нет — ошибка сборки."""
    cands = []
    for dx in range(-6, 7):
        for dy in range(-6, 7):
            cands.append((dx * dx + dy * dy, dx * 0.5, dy * 0.5))
    cands.sort()
    for ii in (idx,):
        for _, dx, dy in cands:
            pv = (pivot[0] + dx, pivot[1] + dy)
            p = mine_pose(root, lean, ii, pv, lift, None)
            if _mine_ok(variant, name, p):
                return ii, pv
    raise SystemExit(f"mine_{variant}: кадр «{name}» не подобрать (угол {idx}, pivot {pivot})")


def mine_frames(variant):
    """Позы, тики и имена кадров одного варианта. Точка хвата подбирается рядом с
    задуманной так, чтобы кадр прошёл проверку; эффекты получают точки кончика."""
    keys = MINE_KEYS[variant]
    fitted = []
    for nm, root, lean, idx, pivot, lift, t, fx in keys:
        ii, pv = _fit(variant, nm, root, lean, idx, pivot, lift)
        fitted.append((nm, root, lean, ii, pv, lift, t, fx))
    lead = MINE_LEAD[variant]
    hit = next(k for k in fitted if k[7] == "hit1")
    hit_tip = mine_tip(hit[3], hit[4], lead)
    poses, ticks, names = [], [], []
    for k, (nm, root, lean, idx, pivot, lift, t, fx) in enumerate(fitted):
        data = None
        if fx == "smear":
            prev = fitted[k - 1]
            tmp = mine_pose(root, lean, idx, pivot, lift, None)
            data = ("smear", prev[3], prev[4], idx, pivot, lead)
        elif fx:
            data = (fx, hit_tip)
        poses.append(mine_pose(root, lean, idx, pivot, lift, data))
        ticks.append(t)
        names.append(nm)
    lag_hair(poses, 1)
    return poses, ticks, names


def _empty_set(g, x, y, ch):
    if 0 <= x < g.w and 0 <= y < g.h and not g.get(x, y):
        g.set(x, y, ch)


def draw_fx(g, p, j, off):
    """След удара, искры и крошка — только на пустом месте (за героем и киркой)."""
    if not p.fx:
        return
    ox, oy = off
    kind = p.fx[0]
    if kind == "smear":
        # след — полоса, которую заметает головка (от клюва до внешнего края) между
        # прошлым кадром и этим; у старого края тоньше и прозрачнее
        _, i0, p0, i1, p1, lead = p.fx
        th0, th1 = i0 * pickaxe.STEP, i1 * pickaxe.STEP
        d = (th1 - th0 + 180.0) % 360.0 - 180.0
        tip_l = pickaxe.tips_local()[lead]
        for k in range(41):
            t = 0.1 + 0.85 * k / 40
            th = th0 + d * t
            pv = (p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t)
            a_ = pickaxe.to_screen(th, tip_l)
            b_ = pickaxe.to_screen(th, (pickaxe.HANDLE + 1.0, 0.0))
            for m in range(13):
                u = m / 12
                if u < 0.35 * (1 - t):
                    continue
                x = pv[0] + a_[0] + (b_[0] - a_[0]) * u + ox
                y = pv[1] + a_[1] + (b_[1] - a_[1]) * u + oy
                _empty_set(g, int(math.floor(x)), int(math.floor(y)), "@" if t > 0.55 else "%")
        return
    tx, ty = p.fx[1]
    tx, ty = int(math.floor(tx + ox)), int(math.floor(ty + oy))
    if kind == "hit1":
        for dx, dy, L in ((-1, -1, 3), (1, -1, 2), (-1, 1, 2), (0, -1, 3), (-1, 0, 2), (1, 1, 2)):
            for s_ in range(1, L + 1):
                _empty_set(g, tx + dx * s_, ty + dy * s_, "@" if s_ < L else "%")
    elif kind == "hit2":
        for dx, dy, ch in ((-3, -3, "7"), (-4, -1, "6"), (-2, -5, "6"), (1, -5, "7"), (-5, -4, "7"),
                           (-3, 1, "6"), (-4, -6, "%"), (2, -3, "%")):
            _empty_set(g, tx + dx, ty + dy, ch)
    elif kind == "hit3":
        for dx, dy, ch in ((-4, -1, "7"), (-6, 0, "6"), (-3, 2, "6"), (0, -2, "7"), (-5, 3, "7")):
            _empty_set(g, tx + dx, ty + dy, ch)


def check_mine(variant, i, p, j, g, off, name):
    """Кисти на рукояти, кирка не перекрывает голову, кончик удара в клетке цели."""
    errs = []
    idx, pv = p.pick
    g2 = pickaxe.grip2(idx)
    for hand, want, tol in (("handF", pv, 1.0), ("handN", (pv[0] + g2[0], pv[1] + g2[1]), 1.0)):
        d = math.hypot(j[hand][0] - off[0] - want[0], j[hand][1] - off[1] - want[1])
        if d > tol:
            errs.append(f"{hand} мимо рукояти на {d:.1f} px")
    over = g.pick_mask & g.head_mask
    if over:
        errs.append(f"кирка на голове: {len(over)} px")
    over = g.arm_mask & g.head_mask
    if over:
        errs.append(f"рука на лице: {len(over)} px")
    log = "кисть F на pivot, N на рукояти, кирка/голова 0 px, рука/голова 0 px"
    if name == "удар":
        tx, ty = mine_tip(idx, pv, MINE_LEAD[variant])
        x0, y0, x1, y1 = MINE_TARGET[variant]
        if not (x0 <= tx < x1 and y0 <= ty < y1):
            errs.append(f"кончик ({tx:.1f}, {ty:.1f}) вне клетки цели {MINE_TARGET[variant]}")
        px_, py_ = int(math.floor(tx + off[0])), int(math.floor(ty + off[1]))
        near = any((px_ + dx, py_ + dy) in g.pick_mask for dx in (-1, 0, 1) for dy in (-1, 0, 1))
        if not near:
            errs.append("кончик кирки не нарисован в точке удара")
        log += f", кончик ({tx:.0f},{ty:.0f}) в клетке"
    if errs:
        raise SystemExit(f"mine_{variant}[{i}]: " + "; ".join(errs))
    return log

POSES = anim_poses()

# стойка фронтом: 12 кадров дыхания (грудь и плечи на 1 px), голова отстаёт на кадр,
# волосы ещё на кадр; моргание 2 кадра (полузакрыт, закрыт) раз в цикл
_CHEST = [0, 0, 0, -1, -1, -1, -1, -1, -1, 0, 0, 0]
IDLE = []
for _i in range(12):
    _head = _CHEST[(_i - 1) % 12]
    _hair_top = _CHEST[(_i - 2) % 12]
    IDLE.append(dict(chest=_CHEST[_i], head=_head, hair=_hair_top - _head,
                     blink={7: 1, 8: 2}.get(_i, 0),
                     arm_sway=round(6.0 * math.sin(2 * math.pi * (_i - 1) / 12), 2)))

MINE = {}
for _v in MINE_VARIANTS:
    _p, _t, _n = mine_frames(_v)
    POSES["mine_" + _v] = _p
    MINE[_v] = (_t, _n)

ORDER = ["idle", "turn", "walk", "run", "jump", "fall", "land", "mine_fwd", "mine_up", "mine_down",
         "build"]
# копание: кадр 64×64, герой в середине (кирка помещается и спереди, и над головой)
BIG = {"mine_fwd": ((64, 64), (16, 16)), "mine_up": ((64, 64), (16, 16)),
       "mine_down": ((64, 64), (16, 16)), "build": ((48, 48), (8, 0))}
FPS = {"idle": 8, "turn": 18, "walk": 14, "run": 16, "jump": 12, "fall": 10, "land": 14,
       "mine_fwd": MINE_FPS, "mine_up": MINE_FPS, "mine_down": MINE_FPS, "build": 10}


def durations(name):
    """Длительность кадров в тиках 1/FPS (у копания разная, у остальных по 1)."""
    if name.startswith("mine_"):
        return list(MINE[name[5:]][0])
    return None
LOG = []
JITTER = []


def render_turn_frames():
    """Поворот фронт → профиль: взгляд вбок, голова уже в профиль (тело ещё фронтом),
    всё тело в профиль. Обратный поворот — те же кадры задом наперёд."""
    side = Pose(legN=("ik", 1.0, GROUND_ANKLE), legF=("ik", -1.0, GROUND_ANKLE),
                armN=("fk", 5, 15), armF=("fk", -5, 15), stance=("N", "F"))
    return [render_front(look=1), render_front(side_head=True), render_side(side)[0]]


def outline_mask(img):
    px = img.load()
    keys = {tuple(int(PAL[k].lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)) for k in "12345"}
    return {(x, y) for y in range(img.height) for x in range(img.width)
            if px[x, y][3] and px[x, y][:3] in keys}


LOOP = {"idle", "walk", "run", "fall", "mine_fwd", "mine_up", "mine_down"}
# порог мигания контура: доля пикселей контура кадра, которые за 3 кадра подряд
# есть — нет — есть. Настоящее движение (волосы отстают, рука проходит мимо тела) даёт
# до ~10 %, шум округления — больше. Поворот — смена вида, его не меряем.
FLICK_MAX = 0.15


def jitter(name, frames):
    """Дрожание: сколько пикселей меняется между соседними кадрами и сколько пикселей
    контура мигают (есть — нет — есть) за 3 кадра подряд. Для зацикленных анимаций
    считается и стык конец → начало. Ошибки: два одинаковых кадра подряд (вместо
    промежуточного — копия), мигание выше порога."""
    n = len(frames)
    loop = name in LOOP
    masks = [outline_mask(f) for f in frames]
    changed, flick, errs = [], [], []
    for i in range(n if loop else n - 1):
        a, b = frames[i].load(), frames[(i + 1) % n].load()
        w, h = frames[i].size
        c = sum(1 for y in range(h) for x in range(w) if a[x, y] != b[x, y])
        changed.append(c)
        if c == 0:
            errs.append(f"кадры {i} и {(i + 1) % n} одинаковые")
    for i in range(n if loop else n - 2):
        m0, m1, m2 = masks[i], masks[(i + 1) % n], masks[(i + 2) % n]
        f = len((m0 & m2) - m1)
        flick.append(f)
        if name != "turn" and f > FLICK_MAX * len(m1 | m0):
            errs.append(f"мигание {f} px в кадре {(i + 1) % n}")
    JITTER.append((name, changed, flick, errs))
    return changed, flick


def render_anim(name, pal=PAL):
    if name == "idle":
        out = [to_image(render_front(**f), pal) for f in IDLE]
    elif name == "turn":
        out = [to_image(g, pal) for g in render_turn_frames()]
    else:
        size, off = BIG.get(name, ((32, 48), (0, 0)))
        out = []
        for i, p in enumerate(POSES[name]):
            j0 = solve(p)
            line = check(name, i, p, j0)
            g, j1 = render_side(p, size, off)
            if name.startswith("mine_"):
                v = name[5:]
                line += "; " + check_mine(v, i, p, j1, g, off, MINE[v][1][i])
            LOG.append(f"{name}[{i}]: " + line)
            out.append(to_image(g, pal))
    if pal is PAL:
        jitter(name, out)
    return out


def write_gd_table(path):
    """Таблица анимаций для игры: размер кадра, к/с, цикл, длительности кадров в тиках.
    Генерируется вместе с полосами, чтобы числа в игре и в картинках не разошлись."""
    lines = ["## Сгенерировано tools/art/hero_v3.py — не править руками.",
             "## имя: [ширина кадра, высота, кадров в секунду, по кругу, тики каждого кадра]",
             "const ANIMS := {"]
    for name in ORDER:
        size = BIG.get(name, ((32, 48), (0, 0)))[0]
        if name == "idle":
            n = len(IDLE)
        elif name == "turn":
            n = 3
        else:
            n = len(POSES[name])
        ticks = durations(name) or [1] * n
        loop = "true" if name in LOOP else "false"
        lines.append(f'\t"{name}": [{size[0]}, {size[1]}, {float(FPS[name])}, {loop}, '
                     f'{[int(t) for t in ticks]}],')
    lines += ["}",
              "## Номер кадра удара в копании (контакт кирки с блоком).",
              "const MINE_HIT := %d" % MINE["fwd"][1].index("удар"), ""]
    with open(path, "w") as f:
        f.write("\n".join(lines))


def strip(frames):
    w, h = frames[0].size
    s = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        s.alpha_composite(f, (i * w, 0))
    return s


def main():
    out_dir = "assets/sprites/hero"
    os.makedirs(out_dir, exist_ok=True)
    for name in sys.argv[1:] or ORDER:
        strip(render_anim(name)).save(f"{out_dir}/hero_{name}.png")
    write_gd_table("scripts/view/hero_anims.gd")
    os.makedirs("/tmp/hero_v3", exist_ok=True)
    with open("/tmp/hero_v3/check.log", "w") as f:
        f.write("\n".join(LOG) + "\n")
    with open("/tmp/hero_v3/jitter.log", "w") as f:
        for name, changed, flick, errs in JITTER:
            f.write(f"{name}: смена px {changed}; мигание контура {flick}; "
                    f"{'; '.join(errs) or 'ok'}\n")
    bad = [f"{n}: {'; '.join(e)}" for n, _, _, e in JITTER if e]
    if bad:
        sys.exit("дрожание: " + " | ".join(bad))
    print("ok, кадров проверено:", len(LOG))


if __name__ == "__main__":
    main()
