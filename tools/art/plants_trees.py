"""Деревья: дуб, сосна, яблоня; пни и саженцы.

Дерево собирается из частей, чтобы его можно было рубить по блокам:
  * ствол тайлами 16 px в ширину клетки: основание с корнями (48×16, клетка
    ствола — средние 16 px), сегменты 16×16 (бесшовно стыкуются по вертикали),
    сегменты с веткой влево/вправо (48×16), верх 16×16 (развилка под крону);
  * крона отдельной картинкой с точкой привязки anchor: точка кроны, которая
    совпадает с серединой верхнего края тайла «верх».
Для удобства сохраняются и целые деревья (оба вида есть в plants.json).

Запуск: python3 tools/art/plants_trees.py  (из корня репозитория)
"""
import json
import math
import os
import random

from plants_lib import Canvas, crown, quant, sphere_light

OUT = "assets/sprites/plants/trees"
T = 16

# Профиль ствола по столбцам слева направо (тоны BARK), свет слева.
TRUNK_COLS = {
    10: [0, 4, 4, 3, 3, 3, 2, 2, 1, 0],
    12: [0, 4, 4, 4, 3, 3, 3, 3, 2, 2, 1, 0],
    8: [0, 4, 3, 3, 3, 2, 1, 0],
}


def bark_pattern(w, seed, rows=T):
    """Рисунок коры для ствола ширины w: {(x, y): тон}, бесшовно по y (mod rows)."""
    rng = random.Random(seed)
    cols = TRUNK_COLS[w]
    tone = {}
    for y in range(rows):
        for x in range(w):
            tone[(x, y)] = cols[x]
    # Борозды: тёмные вертикальные черты 1 px с освещённым гребнем слева.
    n = 3 if w >= 10 else 2
    used = set()
    for k in range(n):
        for _ in range(20):
            c = rng.randint(2, w - 3)
            if all(abs(c - u) > 1 for u in used):
                break
        used.add(c)
        y0 = rng.randint(0, rows - 1) + k * 5
        ln = rng.randint(5, 8)
        for i in range(ln):
            y = (y0 + i) % rows
            base = cols[c]
            tone[(c, y)] = max(1, base - 1)
            if 0 < i < ln - 1 and c - 1 >= 1 and cols[c - 1] >= 3:
                tone[(c - 1, y)] = min(5, cols[c - 1] + 1)
        # Короткая «чешуйка» коры: горизонтальный штрих в 2 px.
        yb = (y0 + ln + 2) % rows
        if c + 1 < w - 1:
            tone[(c, yb)] = max(1, cols[c] - 1)
            tone[(c + 1, yb)] = max(1, cols[c + 1] - 1)
    return tone


def trunk_segment(w, seed, ramp="BARK"):
    cv = Canvas(T, T)
    left = (T - w) // 2
    for (x, y), t in bark_pattern(w, seed).items():
        cv.set(left + x, y, ramp, t)
    return cv


def _limb(cv, pts, side, ramp, th0, th1):
    """Толстый сук/корень по ломаной: верх освещён, низ в тени (слева светлее)."""
    n = len(pts)
    for i, (x, y) in enumerate(pts):
        th = int(round(th0 + (th1 - th0) * i / max(1, n - 1)))
        for j in range(th):
            if j == 0:
                t = 4 if side < 0 else 3
            elif j == th - 1 and th > 2:
                t = 2 if side < 0 else 1
            else:
                t = 3 if side < 0 else 2
            cv.set(x, y + j, ramp, t)


# Верхняя кромка корней: строка y для i = 1, 2, ... пикселей от края ствола.
ROOTS_BIG = {"A": [5, 6, 7, 8, 9, 9, 10, 10, 11, 12, 13, 14, 15],
             "B": [10, 11, 11, 12, 13, 14, 15]}
ROOTS_SMALL = {"A": [6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
               "B": [11, 12, 13, 14, 15]}


def trunk_base(w, seed, ramp="BARK", roots=ROOTS_BIG):
    """Основание 48×16: ствол в средней клетке и по два корня с каждой стороны.
    Корень — купол от ствола к земле: кромка контуром, под ней светлая полоса;
    передний короткий корень отделён от заднего тёмной щелью. Правые корни
    в тени и на 2 px короче."""
    cv = Canvas(T * 3, T)
    left = T + (T - w) // 2
    right = left + w - 1
    for side in (-1, 1):
        edge = left if side < 0 else right
        sh = 0 if side < 0 else 1
        for k in ("A", "B"):
            prof = roots[k] if side < 0 else roots[k][:-2] + [15]
            for i, yt in enumerate(prof, start=1):
                x = edge + side * i
                for y in range(yt, T):
                    d = y - yt
                    if d == 0:
                        t = 0
                    elif d == 1 or (d == 2 and i <= 3):
                        t = 4
                    elif k == "A" and d <= 4:
                        t = 3
                    else:
                        t = 2 if k == "A" else 3 - (d > 2)
                    cv.set(x, y, ramp, max(1 if t else 0, t - sh) if t else 0)
            # кончик корня
            cv.set(edge + side * (len(prof) + 1), T - 1, ramp, 0)
    seg = trunk_segment(w, seed, ramp)
    for (x, y), v in seg.px.items():
        X = x + T
        if v[1] == 0 and X in (left, right):
            first = (roots["A"][0] if X == left else roots["A"][0])
            if y > first:
                cv.set(X, y, ramp, 3 if X == left else 1)   # шов ствол—корень
                continue
        cv.px[(X, y)] = v
    cv.clean_orphans(keep=frozenset(p for p in cv.px if left < p[0] < right))
    return cv


def trunk_top(w, seed, ramp="BARK"):
    """Верх ствола 48×16 (клетка ствола — средние 16 px): ствол расходится
    на два толстых сука вверх-в-стороны, они уходят под крону."""
    cv = Canvas(T * 3, T)
    left = T + (T - w) // 2
    right = left + w - 1
    seg = trunk_segment(w, seed, ramp)
    limbs = Canvas(T * 3, T)
    for side, ln, sy in ((-1, 11, 9), (1, 9, 7)):
        edge = left if side < 0 else right
        pts = [(edge + side * (i + 1) - side, int(round(sy - i * 0.95))) for i in range(ln)]
        _limb(limbs, pts, side, ramp, 5, 3)
    limbs.outline()
    for (x, y), v in seg.px.items():
        if v[1] == 0 and limbs.get(x + T, y) and limbs.get(x + T, y)[1] != 0:
            continue
        limbs.px[(x + T, y)] = v
    cv.px = limbs.px
    return cv


def branch_segment(w, seed, side, ramp, leaf_ramp, length=12):
    """Сегмент 48×16 с веткой вверх-в-сторону и пучком листвы на конце."""
    cv = Canvas(T * 3, T)
    seg = trunk_segment(w, seed, ramp)
    cv.paste(seg, T, 0)
    left = T + (T - w) // 2
    right = left + w - 1
    rng = random.Random(seed)
    # Ветка: из ствола на высоте y0 вверх под ~35°, толщина 3 → 2.
    y0 = 13
    pts = []
    for i in range(length):
        x = (left - 1 - i) if side < 0 else (right + 1 + i)
        y = y0 - int(i * 0.4)
        thick = 3 if i < length * 0.6 else 2
        pts.append((x, y, thick))
    for x, y, th in pts:
        for j in range(th):
            t = 4 if j == 0 else (3 if j == 1 else 2)
            cv.set(x, y + j, ramp, t)
    # Крепление: утолщение у ствола.
    for j in range(-1, 4):
        x = (left - 1) if side < 0 else (right + 1)
        cv.set(x, y0 + j, ramp, 3)
    # Контур ветки (по пустым соседям), ствол уже со своим контуром.
    br = Canvas(cv.w, cv.h)
    br.px = {p: v for p, v in cv.px.items() if not (left <= p[0] <= right)}
    br.outline(skip=lambda q: left <= q[0] <= right)
    for p, v in br.px.items():
        if v[1] == 0 and p not in cv.px:
            cv.px[p] = v
    # Пучок листвы на конце ветки.
    ex, ey, _ = pts[-1]
    leaf = Canvas(cv.w, cv.h)
    cx = ex + (-2 if side < 0 else 2)
    crown(leaf, [(cx - 3 * side, ey + 1, 4.5, 3.5, 0.6), (cx + side, ey - 1, 5, 4, 1.0)], leaf_ramp, seed, puff=2.4, speckle=0.3)
    leaf.clean_orphans()
    leaf.outline()
    cv.paste(leaf, 0, 0)
    return cv


def outline_trunk(cv):
    """Ствол уже несёт контур в профиле; здесь ничего не нужно."""
    return cv


# ---------------------------------------------------------------- кроны

OAK_CROWNS = [
    # (размер, шапки (cx, cy, rx, ry, z), сид)
    ((68, 58), [(18, 25, 13, 11, 0.0), (49, 23, 13, 11, 0.0), (33, 14, 14, 11, 0.3),
                (15, 39, 11, 10, 0.55), (53, 38, 11, 10, 0.5), (33, 43, 15, 11, 1.0), (32, 28, 13, 11, 0.8)], 11),
    ((62, 54), [(16, 22, 12, 11, 0.0), (44, 18, 13, 11, 0.1), (28, 13, 12, 10, 0.3),
                (14, 36, 11, 10, 0.6), (47, 35, 12, 10, 0.55), (30, 39, 14, 11, 1.0)], 23),
    ((72, 60), [(20, 18, 13, 11, 0.0), (52, 22, 13, 11, 0.05), (36, 12, 13, 10, 0.25),
                (12, 34, 10, 10, 0.5), (59, 39, 10, 9, 0.45), (25, 42, 14, 11, 0.9),
                (47, 43, 13, 10, 0.85), (36, 28, 14, 12, 0.7)], 37),
]

APPLE_CROWNS = [
    ((54, 44), [(15, 19, 11, 10, 0.0), (39, 18, 11, 10, 0.05), (27, 12, 12, 9, 0.35),
                (13, 30, 10, 9, 0.6), (41, 30, 10, 9, 0.6), (27, 31, 13, 10, 1.0)], 51),
    ((50, 42), [(14, 17, 10, 9, 0.0), (35, 15, 11, 9, 0.1), (24, 11, 11, 9, 0.3),
                (12, 28, 9, 9, 0.6), (38, 28, 10, 9, 0.6), (25, 30, 12, 9, 1.0)], 67),
]


def render_crown(size, caps, ramp, seed, dark=0.0, puff=3.0):
    cv = Canvas(*size)
    xs = [c[0] for c in caps]
    ys = [c[1] for c in caps]
    fill = ((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2,
            (max(xs) - min(xs)) / 2, (max(ys) - min(ys)) / 2, 0.2)
    crown(cv, [fill] + list(caps), ramp, seed, puff=puff, spacing=1.12, dark=dark, speckle=0.55)
    cv.clean_orphans()
    cv.outline()
    return cv


def add_apples(cv, seed, count=10, ramp="FRUIT_RED"):
    """Яблоки 2×2 с бликом на освещённой листве, не ближе 5 px друг к другу."""
    rng = random.Random(seed)
    cand = [(x, y) for (x, y), (r, t) in cv.px.items()
            if r.startswith("FOLIAGE") and t >= 2 and all(
                cv.get(x + dx, y + dy) and cv.get(x + dx, y + dy)[1] >= 1
                for dx in (-1, 0, 1, 2) for dy in (-1, 0, 1, 2))]
    rng.shuffle(cand)
    placed = []
    for x, y in cand:
        if len(placed) >= count:
            break
        if y < 6 or any(abs(x - a) < 6 and abs(y - b) < 6 for a, b in placed):
            continue
        placed.append((x, y))
        cv.set(x, y, ramp, 5)       # блик
        cv.set(x + 1, y, ramp, 3)
        cv.set(x, y + 1, ramp, 3)
        cv.set(x + 1, y + 1, ramp, 2)
        # тёмная обводка снизу-справа, чтобы яблоко отделялось от листвы
        for dx, dy in ((2, 1), (1, 2), (0, 2), (2, 0)):
            p = cv.get(x + dx, y + dy)
            if p and p[0].startswith("FOLIAGE"):
                cv.set(x + dx, y + dy, ramp, 1)
    return placed


# ---------------------------------------------------------------- сосна

def pine_crown(tiers, width, seed, ramp="FOLIAGE_PINE"):
    """Сосна ярусами. Ярус — широкий треугольник лап: низ из провисающих
    округлых «фестонов», кончики лап по краям опущены ниже середины. Свет слева,
    тёмный низ фестонов, верхний ярус бросает тень на нижний. Хвоя — короткие
    штрихи вниз-наружу (светлые слева, тёмные справа)."""
    rng = random.Random(seed)
    W = width + 4
    cx = W / 2
    tier_h = [int(round(12 + 6 * k / max(1, tiers - 1))) for k in range(tiers)]
    step = [int(round(h * 0.6)) for h in tier_h]
    tops, y = [], 2
    for k in range(tiers):
        tops.append(y)
        y += step[k]
    H = tops[-1] + tier_h[-1] + 4
    cv = Canvas(W, H)
    owner = {}
    for k in reversed(range(tiers)):
        h = tier_h[k]
        y0 = tops[k]
        half = 3.5 + (width / 2 - 3.5) * ((k + 1) / tiers) ** 0.9
        nfest = max(2, int(round(half * 2 / 7)))
        fw = half * 2 / nfest
        phase = rng.uniform(0, 0.3)
        for y in range(y0, y0 + h + 3):
            for x in range(int(cx - half - 2), int(cx + half + 3)):
                dx = x + 0.5 - cx
                rel = abs(dx) / half
                if rel > 1:
                    continue
                # Боковая граница: вогнутая кривая от верхушки яруса к кончикам.
                if y - y0 < (h - 2) * (rel ** 1.35):
                    continue
                # Низ: фестоны + провисание кончиков.
                fx = ((dx + half) / fw + phase) % 1.0
                fest = 2.2 * math.sin(math.pi * fx)
                bottom = y0 + h - 3 + fest + 2.5 * rel ** 2
                if y > bottom:
                    continue
                u = dx / half
                v = 0.6 - 0.36 * u - 0.12 * (k / tiers)
                if y > bottom - 1.6:
                    v -= 0.3          # тёмный низ фестона
                elif y - y0 < (h - 2) * (rel ** 1.35) + 1.2 and u < 0:
                    v += 0.18         # светлая верхняя кромка лапы слева
                cv.set(x, y, ramp, max(1, min(4, quant(v, (0.18, 0.4, 0.6, 0.78)))))
                owner[(x, y)] = k
        # Хвоя: штрихи вниз-наружу по ярусу.
        for i in range(int(half * 2.2)):
            sx = cx + rng.uniform(-half * 0.85, half * 0.85)
            sy = y0 + rng.uniform(h * 0.35, h * 0.8)
            side = -1 if sx < cx else 1
            x0, y0s = int(sx), int(sy)
            pts = [(x0 + side * j, y0s + j) for j in range(3)]
            if not all(owner.get(p) == k for p in pts):
                continue
            base_t = cv.get(*pts[0])[1]
            nt = base_t + 1 if side < 0 else base_t - 1
            nt = max(1, min(5, nt))
            for p in pts:
                if cv.get(*p)[1] == base_t:
                    cv.set(p[0], p[1], ramp, nt)
                    # толщина 2 px, чтобы не было одиночных точек
                    cv.set(p[0] + side, p[1], ramp, nt) if owner.get((p[0] + side, p[1])) == k else None
    # Тень от верхнего яруса: первая-вторая строка нижнего яруса под ним темнее.
    for (x, y), k in list(owner.items()):
        up = owner.get((x, y - 1))
        if up is not None and up < k:
            cv.set(x, y, ramp, 1)
            if owner.get((x, y + 1)) == k and x > cx - 2:
                cv.set(x, y + 1, ramp, min(cv.get(x, y + 1)[1], 2))
    # Верхушка-шпиль 2 px светлее.
    cv.clean_orphans()
    cv.outline()
    return cv


# ---------------------------------------------------------------- сборка

def compose(base, segs, top, crown_cv, anchor):
    """Целое дерево: основание + сегменты снизу вверх + верх + крона."""
    n = len(segs)
    trunk_h = T * (n + 2)
    cw = crown_cv.w
    W = max(T * 3, cw)
    ax, ay = anchor
    top_y = ay  # верх ствола в координатах кроны
    H = top_y + trunk_h
    ox = W // 2 - T // 2   # x клетки ствола
    cv = Canvas(W, H)
    y = H - T
    cv.paste(base, ox - T, y)
    for s in segs:
        y -= T
        cv.paste(s, ox - (T if s.w == 3 * T else 0), y)
    y -= T
    cv.paste(top, ox - (T if top.w == 3 * T else 0), y)
    cv.paste(crown_cv, ox + T // 2 - ax, y - ay)
    return cv, (ox, H)


def main():
    os.makedirs(OUT, exist_ok=True)
    meta = {"note": "anchor кроны — точка кроны над серединой верхнего края тайла top; "
                    "у основания (48×16) клетка ствола — x 16..31; full — дерево целиком, "
                    "root — точка (левый край клетки ствола, низ) в картинке full",
            "trees": {}}

    def save(cv, name):
        cv.image().save(f"{OUT}/{name}.png")
        return f"{name}.png"

    # --- дуб
    oak = {"base": save(trunk_base(12, 3), "oak_base"),
           "segments": [save(trunk_segment(12, s), f"oak_trunk_{i + 1}") for i, s in enumerate((4, 5))],
           "branch_left": save(branch_segment(12, 6, -1, "BARK", "FOLIAGE_OAK"), "oak_branch_left"),
           "branch_right": save(branch_segment(12, 8, 1, "BARK", "FOLIAGE_OAK"), "oak_branch_right"),
           "top": save(trunk_top(12, 9), "oak_top"), "crowns": [], "full": []}
    for i, (size, caps, seed) in enumerate(OAK_CROWNS):
        c = render_crown(size, caps, "FOLIAGE_OAK", seed, dark=0.06)
        anchor = (size[0] // 2, size[1] - 12)
        oak["crowns"].append({"file": save(c, f"oak_crown_{i + 1}"), "anchor": anchor})
        segs = [trunk_segment(12, 4), branch_segment(12, 6 + i, -1 if i % 2 else 1, "BARK", "FOLIAGE_OAK")]
        full, root = compose(trunk_base(12, 3), segs, trunk_top(12, 9), c, anchor)
        oak["full"].append({"file": save(full, f"oak_full_{i + 1}"), "root": root})
    meta["trees"]["oak"] = oak

    # --- яблоня (светлее, ниже, ствол тоньше)
    apple = {"base": save(trunk_base(10, 13, roots=ROOTS_SMALL), "apple_base"),
             "segments": [save(trunk_segment(10, 14), "apple_trunk_1")],
             "top": save(trunk_top(10, 15), "apple_top"), "crowns": [], "full": []}
    for i, (size, caps, seed) in enumerate(APPLE_CROWNS):
        for fruit in (False, True):
            c = render_crown(size, caps, "FOLIAGE_APPLE", seed, puff=2.8)
            if fruit:
                add_apples(c, seed, count=9 if i == 0 else 8)
            anchor = (size[0] // 2, size[1] - 12)
            tag = "fruit" if fruit else "plain"
            apple["crowns"].append({"file": save(c, f"apple_crown_{i + 1}_{tag}"), "anchor": anchor, "fruit": fruit})
            full, root = compose(trunk_base(10, 13, roots=ROOTS_SMALL), [trunk_segment(10, 14)], trunk_top(10, 15), c, anchor)
            apple["full"].append({"file": save(full, f"apple_full_{i + 1}_{tag}"), "root": root, "fruit": fruit})
    meta["trees"]["apple"] = apple

    # --- сосна (ствол 8 px, ярусы)
    pine = {"base": save(trunk_base(8, 21, "BARK_PINE", roots=ROOTS_SMALL), "pine_base"),
            "segments": [save(trunk_segment(8, 22, "BARK_PINE"), "pine_trunk_1")],
            "top": save(trunk_segment(8, 23, "BARK_PINE"), "pine_top"), "crowns": [], "full": []}
    for i, (tiers, width, seed) in enumerate(((5, 46, 31), (6, 54, 41))):
        c = pine_crown(tiers, width, seed)
        anchor = (c.w // 2, c.h - 12)
        pine["crowns"].append({"file": save(c, f"pine_crown_{i + 1}"), "anchor": anchor})
        segs = [trunk_segment(8, 22, "BARK_PINE")] * 2
        full, root = compose(trunk_base(8, 21, "BARK_PINE", roots=ROOTS_SMALL), segs, trunk_segment(8, 23, "BARK_PINE"), c, anchor)
        pine["full"].append({"file": save(full, f"pine_full_{i + 1}"), "root": root})
    meta["trees"]["pine"] = pine

    with open(f"{OUT}/trees.json", "w") as f:
        json.dump(meta, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
