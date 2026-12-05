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
                 stance=(), tool_front=False, behind=False, fist=True):
        self.root = (ROOT_X + root[0], ROOT_Y + root[1])
        self.lean = lean
        self.legN, self.legF, self.armN, self.armF = legN, legF, armN, armF
        self.hair, self.tool, self.smear, self.blink = hair, tool, smear, blink
        self.toeN, self.toeF, self.stance = toeN, toeF, stance
        self.tool_front, self.behind, self.fist = tool_front, behind, fist


def solve(p):
    """Точки скелета позы. Нога: ('ik', x_щиколотки_отн_таза, y_щиколотки) или
    ('fk', угол_бедра, сгиб_колена). Рука: ('ik', dx, dy от плеча) или ('fk', угол, сгиб)."""
    j = {"root": p.root}
    neck = add(p.root, dirv(180 + p.lean), SPINE)
    j["neck"] = neck
    sh = add(neck, dirv(p.lean), SHOULDER_DROP)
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
    put_map(q, HEAD_SIDE, hx, hy)
    if p.hair:
        put_map(q, HEAD_SIDE[:7], hx, hy + p.hair)
    if p.blink:
        (ex0, ex1), erows = SIDE_EYE
        for r_ in erows:
            for c in (ex0, ex1):
                q.set(hx + c, hy + r_, "S")
        q.set(hx + ex0, hy + erows[1], "E")
        q.set(hx + ex1, hy + erows[1], "E")
    layer_onto(g, q, inner=False)
    # ближняя нога и рука
    q = part()
    draw_leg(q, j["hipN"], j["kneeN"], j["ankleN"], 0, p.toeN, clip)
    layer_onto(g, q)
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
def render_front(chest=0, head=0, hair=0, blink=False, arm_sway=0.0):
    """Стойка лицом к игроку. chest — подъём груди и плеч (−1 вверх), head — голова
    с задержкой, hair — волосы ещё позже."""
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
    hy = 1 + head
    put_map(q, HEAD_FRONT, 6, hy)
    for (x, y), ch in HEAD_FRONT_PATCH.items():
        q.set(6 + x, hy + y, ch)
    if hair:
        put_map(q, HEAD_FRONT[:8], 6, hy + hair)
        for (x, y), ch in HEAD_FRONT_PATCH.items():
            if y < 8:
                q.set(6 + x, hy + hair + y, ch)
    if blink:
        for c0, c1 in FRONT_EYES:
            for r_ in FRONT_EYE_ROWS:
                q.set(6 + c0, hy + r_, "S")
                q.set(6 + c1, hy + r_, "S")
            q.set(6 + c0, hy + FRONT_EYE_ROWS[1], "E")
            q.set(6 + c1, hy + FRONT_EYE_ROWS[1], "E")
    layer_onto(g, q, inner=False)
    outer_outline(g)
    return g


def render_turn():
    """Поворот: один кадр 3/4 (голова и торс из v2, ноги фронтом)."""
    pose = {"bob": 0, "legN": ((1, 41.5),), "legF": ((0, 41.5),),
            "armN": (None, (0.0, 7.5)), "armF": (None, (0.0, 7.5))}
    return v2.frame(pose)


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
    # копание: обе кисти на рукояти (дальняя на 2 px ниже по рукояти)
    P["mine"] = [
        # готов: кирка внизу перед собой
        Pose(legN=("ik", 3.0, GROUND_ANKLE), legF=("ik", -2.5, GROUND_ANKLE),
             armN=("ik", 5.5, 6.5), armF=("ik", 4.0, 7.5), tool=("flat_fwd", "N"), stance=("N", "F")),
        # замах за голову
        Pose(root=(0, -1), lean=-6, legN=("ik", 3.0, GROUND_ANKLE), legF=("ik", -2.5, GROUND_ANKLE),
             armN=("ik", -2.0, -8.0), armF=("ik", -3.0, -6.5), tool=("up_back", "N"), hair=1,
             behind=True, stance=("N", "F")),
        # взмах над головой вперёд, след удара
        Pose(legN=("ik", 3.5, GROUND_ANKLE), legF=("ik", -2.5, GROUND_ANKLE),
             armN=("ik", 5.5, -6.5), armF=("ik", 4.0, -5.0), tool=("up_fwd", "N"),
             smear=(13, 16, -175, -40, 2, -4), behind=True, tool_front=True, stance=("N", "F")),
        # удар вниз-вперёд
        Pose(root=(0, 2), lean=14, legN=("ik", 4.5, GROUND_ANKLE), legF=("ik", -3.5, GROUND_ANKLE),
             armN=("ik", 7.5, 4.0), armF=("ik", 6.0, 5.5), tool=("down_fwd", "N"), hair=-1,
             stance=("N", "F")),
        # задержка на ударе, отдача на 1 px
        Pose(root=(0, 2), lean=12, legN=("ik", 4.5, GROUND_ANKLE), legF=("ik", -3.5, GROUND_ANKLE),
             armN=("ik", 7.0, 3.0), armF=("ik", 5.5, 4.5), tool=("down_fwd", "N"), stance=("N", "F")),
        # возврат
        Pose(root=(0, 1), lean=5, legN=("ik", 3.5, GROUND_ANKLE), legF=("ik", -2.5, GROUND_ANKLE),
             armN=("ik", 6.0, 4.5), armF=("ik", 4.5, 6.0), tool=("flat_fwd", "N"), stance=("N", "F")),
    ]
    return P


POSES = poses()
# стойка фронтом: 8 кадров дыхания, голова с задержкой в кадр, волосы ещё позже, одно моргание
IDLE = [
    dict(chest=0, head=0, hair=0),
    dict(chest=0, head=0, hair=0),
    dict(chest=-1, head=0, hair=0),
    dict(chest=-1, head=-1, hair=1),
    dict(chest=-1, head=-1, hair=0, blink=True),
    dict(chest=-1, head=-1, hair=0),
    dict(chest=0, head=-1, hair=0),
    dict(chest=0, head=0, hair=-1),
]
ORDER = ["idle", "turn", "walk", "run", "jump", "fall", "land", "mine", "build"]
BIG = {"mine": ((48, 56), (8, 8)), "build": ((48, 48), (8, 0))}
FPS = {"idle": 6, "turn": 16, "walk": 11, "run": 13, "jump": 12, "fall": 8, "land": 14,
       "mine": 15, "build": 12}
LOG = []


def render_anim(name, pal=PAL):
    if name == "idle":
        return [to_image(render_front(**f), pal) for f in IDLE]
    if name == "turn":
        return [to_image(render_turn(), pal)]
    size, off = BIG.get(name, ((32, 48), (0, 0)))
    out = []
    for i, p in enumerate(POSES[name]):
        j0 = solve(p)
        LOG.append(f"{name}[{i}]: " + check(name, i, p, j0))
        g, _ = render_side(p, size, off)
        out.append(to_image(g, pal))
    return out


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
    os.makedirs("/tmp/hero_v3", exist_ok=True)
    with open("/tmp/hero_v3/check.log", "w") as f:
        f.write("\n".join(LOG) + "\n")
    print("ok, кадров проверено:", len(LOG))


if __name__ == "__main__":
    main()
