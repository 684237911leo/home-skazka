"""Кирка отдельным спрайтом: 16 заранее нарисованных углов через 22,5°.

Одна геометрия на все углы (рукоять и полумесяц головки), поэтому форма и размер
кирки не меняются от кадра к кадру, головка не зеркалится. Головка симметричная:
оба клюва загнуты к рукам, так что «клюв то вперёд, то назад» не бывает.

Точка вращения (pivot) — конец рукояти, за который держит дальняя рука (она ближе
к телу). Ближняя рука держит на GRIP2 px дальше по рукояти.

Угол: 0° — рукоять смотрит вперёд (+x), 90° — вверх, 180° — назад, 270° — вниз
(против часовой стрелки на экране). «Передний» клюв (leading) — тот, что идёт
первым при ударе сверху вниз-вперёд (по часовой).

Запуск: python3 tools/art/pickaxe.py — пишет assets/sprites/hero/pickaxe.png
(16 кадров 40×40, pivot в центре кадра (20, 20)).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hero_v2 import Grid, PAL, outer_outline, to_image  # noqa: E402

N_ANGLES = 16
STEP = 360.0 / N_ANGLES
CELL = 40
PIVOT = (20, 20)

HANDLE = 14.0        # от конца рукояти до середины головки
HANDLE_R = 0.95      # полутолщина рукояти
WRAP = 2.5           # обмотка у конца рукояти
GRIP2 = 2.5          # где ближняя рука на рукояти
ARC_C = HANDLE - 7.0  # центр дуги полумесяца (на рукояти, ближе к рукам)
R_OUT = 8.2           # внешний радиус
R_IN0 = 5.9           # внутренний радиус посередине (толщина ~2,3 px)
ARC_SPAN = 68.0       # полуразмах дуги, градусы
LIGHT = (-0.6, -0.8)  # свет сверху-слева


def local_shape(u, v):
    """Материал точки в координатах кирки (u вдоль рукояти от pivot, v поперёк)."""
    # головка: полумесяц, вогнутый к рукам; к концам тоньше
    du, dv = u - ARC_C, v
    r = math.hypot(du, dv)
    phi = math.degrees(math.atan2(dv, du))
    if abs(phi) <= ARC_SPAN:
        k = abs(phi) / ARC_SPAN
        r_in = R_IN0 + (R_OUT - 0.6 - R_IN0) * k ** 1.6
        if r_in <= r <= R_OUT:
            return "steel", (du / r, dv / r), (r - r_in) / max(0.01, R_OUT - r_in), k
    if 0.0 <= u <= HANDLE - 0.5 and abs(v) <= HANDLE_R:
        return ("wrap" if u <= WRAP else "wood"), (0.0, 1.0 if v > 0 else -1.0), 0.0, 0.0
    return None


def tips_local():
    """Два кончика полумесяца (u, v): [0] — передний (v > 0), [1] — задний."""
    a = math.radians(ARC_SPAN - 4.0)   # последний закрашенный пиксель кончика
    r = R_OUT - 0.9
    return [(ARC_C + r * math.cos(a), r * math.sin(a)), (ARC_C + r * math.cos(a), -r * math.sin(a))]


def axes(theta):
    t = math.radians(theta)
    u = (math.cos(t), -math.sin(t))          # вдоль рукояти, на экране (y вниз)
    v = (math.sin(t), math.cos(t))           # поперёк: по часовой от u
    return u, v


def to_screen(theta, uv):
    u, v = axes(theta)
    return (uv[0] * u[0] + uv[1] * v[0], uv[0] * u[1] + uv[1] * v[1])


def to_local(theta, xy):
    u, v = axes(theta)
    return (xy[0] * u[0] + xy[1] * u[1], xy[0] * v[0] + xy[1] * v[1])


def render(index):
    """Сетка CELL×CELL с киркой под углом index*STEP, pivot в PIVOT (центр пикселя
    PIVOT — это точка (20.5, 20.5) — конец рукояти)."""
    theta = index * STEP
    g = Grid(CELL, CELL)
    S = 4
    px, py = PIVOT[0] + 0.5, PIVOT[1] + 0.5
    for y in range(CELL):
        for x in range(CELL):
            votes = {}
            info = {}
            for sy in range(S):
                for sx in range(S):
                    X = x + (sx + 0.5) / S - px
                    Y = y + (sy + 0.5) / S - py
                    res = local_shape(*to_local(theta, (X, Y)))
                    if res:
                        votes[res[0]] = votes.get(res[0], 0) + 1
                        info.setdefault(res[0], []).append(res)
            if not votes:
                continue
            mat, cnt = max(votes.items(), key=lambda kv: kv[1])
            total = sum(votes.values())
            if total < S * S * 0.45:
                continue
            rs = info[mat]
            n_loc = (sum(r[1][0] for r in rs) / len(rs), sum(r[1][1] for r in rs) / len(rs))
            depth = sum(r[2] for r in rs) / len(rs)
            k = sum(r[3] for r in rs) / len(rs)
            n = to_screen(theta, n_loc)
            lit = n[0] * LIGHT[0] + n[1] * LIGHT[1]
            if mat == "steel":
                if k > 0.85:
                    ch = "z"                      # кончики темнее
                elif depth > 0.6:                 # внешний край
                    ch = "x" if lit > 0.25 else ("X" if lit > -0.35 else "z")
                else:                             # внутренний край
                    ch = "X" if lit > 0.25 else ("z" if lit > -0.35 else "Z")
            elif mat == "wood":
                ch = "w" if lit > 0.0 else "v"
            else:
                ch = "V"
            g.set(x, y, ch)
    return g


def tips(index):
    """Экранные смещения кончиков от pivot: [передний, задний]."""
    return [to_screen(index * STEP, t) for t in tips_local()]


def grip2(index):
    return to_screen(index * STEP, (GRIP2, 0.0))


def head_center(index):
    return to_screen(index * STEP, (HANDLE, 0.0))


def main():
    from PIL import Image
    out_dir = "assets/sprites/hero"
    os.makedirs(out_dir, exist_ok=True)
    sheet = Image.new("RGBA", (CELL * N_ANGLES, CELL), (0, 0, 0, 0))
    for i in range(N_ANGLES):
        g = render(i)
        outer_outline(g)
        sheet.alpha_composite(to_image(g, PAL), (i * CELL, 0))
    sheet.save(f"{out_dir}/pickaxe.png")
    print("ok, углов:", N_ANGLES)


if __name__ == "__main__":
    main()
