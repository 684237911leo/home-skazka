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

# Края ствола в клетке 16 px: (левый столбец контура, правый) снизу и сверху тайла.
# Ствол сужается кверху на 2 px и чуть изгибается (сначала вправо, потом назад).
# Порядок тайлов снизу вверх: base → trunk_1 → trunk_2/branch_* (повторяемые) → top.
EDGES = {
    "oak": {"base": ((2, 13), (2, 13)), "trunk_1": ((2, 13), (3, 13)), "trunk_2": ((3, 13), (3, 13)),
            "top": ((3, 13), (3, 12))},
    "apple": {"base": ((3, 12), (3, 12)), "trunk_1": ((3, 12), (4, 12)), "top": ((4, 12), (4, 11))},
    "pine": {"base": ((4, 11), (4, 11)), "trunk_1": ((4, 11), (4, 11)), "top": ((4, 11), (5, 10))},
}


def trunk_tile(bot, top, seed, ramp="BARK", shade=0):
    """Тайл ствола 16×16 между краями bot (низ) и top (верх). Кора вертикальная:
    светлая полоса слева, средний тон, тёмная правая треть против солнца;
    длинные борозды на долях ширины (идут вдоль сужения), гребень слева от борозды.
    shade — затемнение (тень кроны на верхнем тайле)."""
    rng = random.Random(seed)
    cv = Canvas(T, T)
    grooves = []
    for k, u in enumerate((0.3, 0.52, 0.76)):
        y0 = rng.randint(0, T - 1)
        ln = rng.randint(7, 12)
        grooves.append((u, {(y0 + i) % T for i in range(ln)}))
    sheen = {(rng.randint(0, T - 1) + i) % T for i in range(rng.randint(3, 5))}
    for y in range(T):
        f = (T - 1 - y) / (T - 1)
        L = int(round(bot[0] + (top[0] - bot[0]) * f))
        R = int(round(bot[1] + (top[1] - bot[1]) * f))
        w = R - L
        for x in range(L, R + 1):
            if x in (L, R):
                cv.set(x, y, ramp, 0)
                continue
            u = (x - L) / w
            t = 4 if u <= 0.22 else 3 if u <= 0.5 else 2 if u <= 0.78 else 1
            if x == L + 1 and y in sheen:
                t = 5
            cv.set(x, y, ramp, t)
        for u, rows in grooves:
            if y not in rows:
                continue
            gx = L + int(round(u * w))
            if L + 1 < gx < R - 1:
                base = cv.get(gx, y)[1]
                cv.set(gx, y, ramp, max(1, base - 1))
                if base >= 3 and cv.get(gx - 1, y)[1] < 5:
                    cv.set(gx - 1, y, ramp, min(5, cv.get(gx - 1, y)[1] + 1))
    if shade:
        for (x, y), (r, t) in list(cv.px.items()):
            if t:
                cv.px[(x, y)] = (r, max(1, t - shade))
    return cv


def trunk_segment(kind, part, seed, ramp=None, shade=0):
    ramp = ramp or ("BARK_PINE" if kind == "pine" else "BARK")
    bot, top = EDGES[kind][part]
    return trunk_tile(bot, top, seed, ramp, shade)


def _limb(cv, pts, side, ramp, th0, th1, fill_below=0):
    """Сук/корень полосой по точкам: верх освещён (слева светлее), низ в тени."""
    n = len(pts)
    for i, (x, y) in enumerate(pts):
        th = max(2, int(round(th0 + (th1 - th0) * i / max(1, n - 1))))
        for j in range(th):
            if j == 0:
                t = 4 if side < 0 else 3
            elif j == 1:
                t = 3 if side < 0 else 2
            else:
                t = 2 if side < 0 else 1
            cv.set(x, y + j, ramp, t)
        if i < fill_below:
            for yy in range(y + th, T):
                cv.set(x, yy, ramp, 2 if side < 0 else 1)


# Корни: (сторона, строка выхода из ствола, длина, толщина у ствола).
# Разной длины и несимметричные: слева крутой короткий спереди и низкий длинный сзади,
# справа средний и бугорок.
ROOTS_BIG = [(-1, 12, 11, 3), (-1, 8, 5, 4), (1, 10, 7, 3), (1, 13, 3, 2)]
ROOTS_SMALL = [(-1, 12, 8, 3), (-1, 9, 4, 3), (1, 11, 5, 3)]


def trunk_base(kind, seed, roots=ROOTS_BIG, ramp=None):
    """Основание 48×16: ствол в средней клетке (x 16..31), прикорневое
    расширение и 3–4 корня разной длины, уходящие под дёрн (нижняя строка без
    контура — корень продолжается в земле)."""
    ramp = ramp or ("BARK_PINE" if kind == "pine" else "BARK")
    (L, R), _ = EDGES[kind]["base"]
    L += T
    R += T
    rc = Canvas(T * 3, T)
    # Длинные корни — сзади, короткие рисуются поверх со своим контуром:
    # тёмная щель отделяет корни друг от друга.
    for side, y0, ln, th in sorted(roots, key=lambda r: -r[2]):
        edge = L if side < 0 else R
        pts = []
        for i in range(ln + 1):
            f = i / ln
            pts.append((edge + side * i, int(round(y0 + (T - 1 - y0) * (1 - (1 - f) ** 2)))))
        one = Canvas(T * 3, T)
        _limb(one, pts, side, ramp, th, 2, fill_below=2)
        one.outline(skip=lambda q: L <= q[0] <= R or q[1] >= T - 1)
        rc.paste(one, 0, 0)
    # прикорневое расширение по 1 px
    for y in range(T - 4, T):
        rc.set(L - 1, y, ramp, 3)
        rc.set(R + 1, y, ramp, 1)
    tile = trunk_segment(kind, "base", seed, ramp)
    top_root = {s: min(y0 for sd, y0, _l, _t in roots if sd == s) for s in (-1, 1)}
    for (x, y), v in tile.px.items():
        X = x + T
        if v[1] == 0 and ((X == L and y > top_root[-1]) or (X == R and y > top_root[1])):
            rc.set(X, y, ramp, 3 if X == L else 1)      # ствол переходит в корень без шва
            continue
        rc.px[(X, y)] = v
    return rc


def trunk_top(kind, seed, ramp=None):
    """Верх ствола 48×16 (клетка — x 16..31): ствол расходится на два сука,
    они уходят под крону. Весь тайл в тени кроны (на тон темнее)."""
    ramp = ramp or ("BARK_PINE" if kind == "pine" else "BARK")
    (L, R), (Lt, Rt) = EDGES[kind]["top"]
    L += T
    R += T
    limbs = Canvas(T * 3, T)
    for side, ln, sy in ((-1, 10, 9), (1, 8, 7)):
        edge = L + 1 if side < 0 else R - 1
        pts = [(edge + side * (i + 1), int(round(sy - i * (0.7 + 0.04 * i)))) for i in range(ln)]
        _limb(limbs, pts, side, ramp, 4, 2)
    limbs.outline()
    seg = trunk_segment(kind, "top", seed, ramp)
    for (x, y), v in seg.px.items():
        if v[1] == 0 and limbs.get(x + T, y) and limbs.get(x + T, y)[1] != 0:
            continue
        limbs.px[(x + T, y)] = v
    for (x, y), (r, t) in list(limbs.px.items()):
        if t:
            limbs.px[(x, y)] = (r, max(1, t - (2 if y < 6 else 1)))
    return limbs


def branch_segment(kind, seed, side, leaf_ramp, length=11):
    """Сегмент 48×16 с тонким сучком (2 px), который изгибается вверх и уходит
    в пучок листвы. На стволе под сучком — тень в месте соединения."""
    ramp = "BARK"
    cv = Canvas(T * 3, T)
    seg = trunk_segment(kind, "trunk_2", seed, ramp)
    cv.paste(seg, T, 0)
    (L, R), _ = EDGES[kind]["trunk_2"]
    L += T
    R += T
    edge = L if side < 0 else R
    pts = []
    for i in range(1, length + 1):
        f = i / length
        pts.append((edge + side * i, int(round(12 - 7 * f ** 1.6))))
    br = Canvas(cv.w, cv.h)
    _limb(br, pts, side, ramp, 2, 2)
    br.outline(skip=lambda q: L <= q[0] <= R)
    for p, v in br.px.items():
        cv.px[p] = v
    # тень соединения на стволе: под сучком 3 px темнее
    for dy in range(1, 4):
        x = edge - side
        p = cv.get(x, 12 + dy)
        if p and p[1] > 1:
            cv.set(x, 12 + dy, ramp, 1)
        p = cv.get(x - side, 12 + dy)
        if p and p[1] > 1 and dy < 3:
            cv.set(x - side, 12 + dy, ramp, max(1, p[1] - 1))
    # пучок листвы закрывает конец сучка (3 облачка), низ пучка тёмный;
    # по пути — пара листиков, чтобы сучок не выглядел приклеенной палкой
    ex, ey = pts[-1]
    leaf = Canvas(cv.w, cv.h)
    caps = [(ex - 3 * side, ey + 3, 4.5, 3.5, 0.4), (ex + 2 * side, ey + 3, 4, 3.5, 0.5),
            (ex, ey + 1, 5, 4, 1.0)]
    crown(leaf, caps, leaf_ramp, seed, puff=2.4, speckle=0.3)
    mx, my = pts[len(pts) // 2 - 1]
    for dx, dy, t in ((0, -1, 4), (side, -1, 4), (side, -2, 5), (2 * side, -2, 4)):
        leaf.set(mx + dx, my + dy, leaf_ramp, t)
    leaf.clean_orphans()
    dark_bottom(leaf)
    leaf.outline()
    cv.paste(leaf, 0, 0)
    return cv


def dark_bottom(cv, deep=1, band=3):
    """Тёмная полоса снизу у каждой массы листвы: точка, под которой до пустоты
    1 px, — тон 1; до band px — не светлее 2."""
    for (x, y), (r, t) in list(cv.px.items()):
        if not r.startswith("FOLIAGE") or t == 0:
            continue
        k = 0
        while k <= band and cv.get(x, y + k + 1) and cv.get(x, y + k + 1)[1] != 0:
            k += 1
        if k < deep:
            cv.px[(x, y)] = (r, 1)
        elif k < band:
            cv.px[(x, y)] = (r, min(t, 2))


# ---------------------------------------------------------------- кроны

# Крона — 3–4 явных «облака» листвы (плюс общая подложка-заливка), размеры
# и силуэт прежние. (cx, cy, rx, ry, z): z 0 — задняя, 1 — передняя.
OAK_CROWNS = [
    ((68, 58), [(18, 32, 15, 13, 0.3), (50, 31, 15, 13, 0.35), (33, 18, 18, 14, 0.6),
                (34, 39, 15, 11, 1.0)], 11),
    ((62, 54), [(16, 30, 14, 12, 0.3), (46, 28, 14, 12, 0.35), (30, 16, 16, 13, 0.6),
                (31, 36, 14, 10, 1.0)], 23),
    ((72, 60), [(19, 33, 16, 13, 0.3), (54, 33, 15, 13, 0.35), (36, 18, 19, 14, 0.6),
                (36, 41, 16, 11, 1.0)], 37),
]

APPLE_CROWNS = [
    ((54, 44), [(14, 24, 12, 10, 0.3), (40, 23, 12, 10, 0.35), (27, 13, 14, 10, 0.6),
                (27, 29, 12, 8, 1.0)], 51),
    ((50, 42), [(13, 23, 11, 9, 0.3), (37, 22, 11, 9, 0.35), (25, 12, 13, 9, 0.6),
                (25, 27, 11, 8, 1.0)], 67),
]


def render_crown(size, caps, ramp, seed, dark=0.0, puff=3.0):
    """Крона: облака листвы со светом сверху слева, тёмной нижней полосой
    у каждого облака и тёмно-зелёным контуром (тон 0 рампы листвы)."""
    cv = Canvas(*size)
    xs = [c[0] for c in caps]
    ys = [c[1] for c in caps]
    fill = ((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2,
            (max(xs) - min(xs)) / 2, (max(ys) - min(ys)) / 2, 0.0)
    crown(cv, [fill] + list(caps), ramp, seed, puff=puff, spacing=1.12, dark=dark, speckle=0.55)
    cv.clean_orphans()
    dark_bottom(cv)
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
    tier_h = [int(round(12 + 6 * k / max(1, tiers - 1))) + (rng.randint(-1, 1) if k else 0) for k in range(tiers)]
    # Неровность ярусов: сдвиг центра, ширина и провисание кончиков у каждого свои.
    jit = [(0, 0.0, 2.5, 2.5)] + [(rng.choice((-1, 0, 0, 1)), rng.uniform(-1.5, 1.5),
                                   rng.uniform(1.5, 3.5), rng.uniform(1.5, 3.5)) for _ in range(tiers - 1)]
    tcx = {}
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
        half = 3.5 + (width / 2 - 3.5) * ((k + 1) / tiers) ** 0.9 + jit[k][1]
        cxk = cx + jit[k][0]
        tcx[k] = cxk
        nfest = max(2, int(round(half * 2 / 7)))
        fw = half * 2 / nfest
        phase = rng.uniform(0, 0.3)
        for y in range(y0, y0 + h + 3):
            for x in range(int(cxk - half - 2), int(cxk + half + 3)):
                dx = x + 0.5 - cxk
                rel = abs(dx) / half
                if rel > 1:
                    continue
                # Боковая граница: вогнутая кривая от верхушки яруса к кончикам.
                if y - y0 < (h - 2) * (rel ** 1.35):
                    continue
                # Низ: фестоны + провисание кончиков.
                fx = ((dx + half) / fw + phase) % 1.0
                fest = 2.2 * math.sin(math.pi * fx)
                bottom = y0 + h - 3 + fest + (jit[k][2] if dx < 0 else jit[k][3]) * rel ** 2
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
            sx = cxk + rng.uniform(-half * 0.85, half * 0.85)
            sy = y0 + rng.uniform(h * 0.35, h * 0.8)
            side = -1 if sx < cxk else 1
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
        # Светлые кончики лап: верхние точки крайних столбцов яруса.
        for (x, y), kk in list(owner.items()):
            if kk != k or owner.get((x, y - 1)) == k:
                continue
            rel = abs(x + 0.5 - cxk) / half
            if rel > 0.78:
                cv.set(x, y, ramp, 5 if x < cxk else 4)
                if owner.get((x, y + 1)) == k:
                    cv.set(x, y + 1, ramp, 4 if x < cxk else 3)
    # Тень от верхнего яруса на нижний; в тени по оси едва виден ствол.
    bark = set()
    for (x, y), k in list(owner.items()):
        up = owner.get((x, y - 1))
        if up is not None and up < k:
            cv.set(x, y, ramp, 1)
            if owner.get((x, y + 1)) == k and x > cx - 2:
                cv.set(x, y + 1, ramp, min(cv.get(x, y + 1)[1], 2))
            ax = round(tcx[k] - 0.5)
            if ax - 1 <= x <= ax and k > 0:
                for dy in (0, 1):
                    if owner.get((x, y + dy)) == k:
                        bark.add((x, y + dy))
    cv.clean_orphans()
    for x, y in bark:
        cv.set(x, y, "BARK_PINE", 2 if x < cx else 1)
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
    oak = {"base": save(trunk_base("oak", 3), "oak_base"),
           "segments": [save(trunk_segment("oak", "trunk_1", 4), "oak_trunk_1"),
                        save(trunk_segment("oak", "trunk_2", 5), "oak_trunk_2")],
           "branch_left": save(branch_segment("oak", 6, -1, "FOLIAGE_OAK"), "oak_branch_left"),
           "branch_right": save(branch_segment("oak", 8, 1, "FOLIAGE_OAK"), "oak_branch_right"),
           "top": save(trunk_top("oak", 9), "oak_top"),
           "order": "base, trunk_1, (trunk_2 | branch_left | branch_right)×N, top",
           "crowns": [], "full": []}
    for i, (size, caps, seed) in enumerate(OAK_CROWNS):
        c = render_crown(size, caps, "FOLIAGE_OAK", seed, dark=0.17)
        anchor = (size[0] // 2, size[1] - 12)
        oak["crowns"].append({"file": save(c, f"oak_crown_{i + 1}"), "anchor": anchor})
        segs = [trunk_segment("oak", "trunk_1", 4), branch_segment("oak", 6 + i, -1 if i % 2 else 1, "FOLIAGE_OAK")]
        full, root = compose(trunk_base("oak", 3), segs, trunk_top("oak", 9), c, anchor)
        oak["full"].append({"file": save(full, f"oak_full_{i + 1}"), "root": root})
    meta["trees"]["oak"] = oak

    # --- яблоня (светлее, ниже, ствол тоньше)
    apple = {"base": save(trunk_base("apple", 13, ROOTS_SMALL), "apple_base"),
             "segments": [save(trunk_segment("apple", "trunk_1", 14), "apple_trunk_1")],
             "top": save(trunk_top("apple", 15), "apple_top"),
             "order": "base, trunk_1, top", "crowns": [], "full": []}
    for i, (size, caps, seed) in enumerate(APPLE_CROWNS):
        for fruit in (False, True):
            c = render_crown(size, caps, "FOLIAGE_APPLE", seed, puff=2.8, dark=0.04)
            if fruit:
                add_apples(c, seed, count=9 if i == 0 else 8)
            anchor = (size[0] // 2, size[1] - 12)
            tag = "fruit" if fruit else "plain"
            apple["crowns"].append({"file": save(c, f"apple_crown_{i + 1}_{tag}"), "anchor": anchor, "fruit": fruit})
            full, root = compose(trunk_base("apple", 13, ROOTS_SMALL), [trunk_segment("apple", "trunk_1", 14)],
                                 trunk_top("apple", 15), c, anchor)
            apple["full"].append({"file": save(full, f"apple_full_{i + 1}_{tag}"), "root": root, "fruit": fruit})
    meta["trees"]["apple"] = apple

    # --- сосна (ствол 8 px, ярусы)
    pine = {"base": save(trunk_base("pine", 21, ROOTS_SMALL), "pine_base"),
            "segments": [save(trunk_segment("pine", "trunk_1", 22), "pine_trunk_1")],
            "top": save(trunk_segment("pine", "top", 23, shade=1), "pine_top"),
            "order": "base, trunk_1×N, top", "crowns": [], "full": []}
    for i, (tiers, width, seed) in enumerate(((5, 46, 31), (6, 54, 41))):
        c = pine_crown(tiers, width, seed)
        anchor = (c.w // 2, c.h - 12)
        pine["crowns"].append({"file": save(c, f"pine_crown_{i + 1}"), "anchor": anchor})
        segs = [trunk_segment("pine", "trunk_1", 22)] * 2
        full, root = compose(trunk_base("pine", 21, ROOTS_SMALL), segs, trunk_segment("pine", "top", 23, shade=1), c, anchor)
        pine["full"].append({"file": save(full, f"pine_full_{i + 1}"), "root": root})
    meta["trees"]["pine"] = pine

    with open(f"{OUT}/trees.json", "w") as f:
        json.dump(meta, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
