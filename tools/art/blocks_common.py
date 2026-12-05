"""Общая часть генераторов блоков: тайл как сетка тонов, автотайл 47-blob, сборка краёв.

Тайл — сетка 16×16, в клетке None (прозрачно) или пара (рампа, индекс тона).
Так одна форма перекрашивается в другую рампу (камень → стена пещеры).

Автотайл 47-blob. Биты соседей (1 = сосед «свой», то есть твёрдый блок, грани нет):
    NW=128  N=1   NE=2
    W=64    [ ]   E=4
    SW=32   S=16  SE=8
Угловой бит учитывается, только если оба соседних ребра заняты (иначе он сбрасывается).
Остаётся 47 разных масок; BLOB47 — их список по возрастанию, индекс в нём = столбец атласа.
LOOKUP[m] (m = 0..255, сырая маска) → столбец атласа.
"""
import json
import random

from PIL import Image

from palette import RAMPS, rgba

T = 16
N, NE, E, SE, S, SW, W, NW = 1, 2, 4, 8, 16, 32, 64, 128


def reduce_mask(m):
    if not (m & N and m & E):
        m &= ~NE
    if not (m & S and m & E):
        m &= ~SE
    if not (m & S and m & W):
        m &= ~SW
    if not (m & N and m & W):
        m &= ~NW
    return m


BLOB47 = sorted({reduce_mask(m) for m in range(256)})
assert len(BLOB47) == 47
LOOKUP = [BLOB47.index(reduce_mask(m)) for m in range(256)]


def blob_json():
    return {
        "tile": T,
        "bits": {"N": N, "NE": NE, "E": E, "SE": SE, "S": S, "SW": SW, "W": W, "NW": NW},
        "rule": "бит = сосед твёрдый; угловой бит только если оба соседних ребра заняты",
        "order": BLOB47,
        "lookup": LOOKUP,
    }


def save_blob_json(path):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(blob_json(), f, ensure_ascii=False, indent=1)


# --- сетка ------------------------------------------------------------------

def grid(fill=None):
    return [[fill for _ in range(T)] for _ in range(T)]


def copy(g):
    return [row[:] for row in g]


def inb(x, y):
    return 0 <= x < T and 0 <= y < T


def render(g, size=T):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cache = {}
    for y in range(T):
        for x in range(T):
            c = g[y][x]
            if c is None:
                continue
            if c not in cache:
                name, i = c
                cache[c] = rgba(RAMPS[name][i])
            px[x, y] = cache[c]
    return img


def stamp(g, shape, x0, y0, val):
    """shape — список строк, '#' ставит val."""
    for dy, row in enumerate(shape):
        for dx, ch in enumerate(row):
            if ch == "#" and inb(x0 + dx, y0 + dy):
                g[y0 + dy][x0 + dx] = val


def cells_of(shape, x0, y0):
    out = []
    for dy, row in enumerate(shape):
        for dx, ch in enumerate(row):
            if ch == "#":
                out.append((x0 + dx, y0 + dy))
    return out


N8 = ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1))


def clean_orphans(g, keep=()):
    """Пиксель-сирота (ни одного из 8 соседей того же цвета) заменяется самым частым
    цветом 4-соседей. keep — значения, которые не трогаем (намеренные блики в 1 px)."""
    changed = True
    passes = 0
    while changed and passes < 4:
        changed = False
        passes += 1
        src = copy(g)
        for y in range(T):
            for x in range(T):
                v = src[y][x]
                if v is None or v in keep:
                    continue
                nb8 = [src[y + dy][x + dx] for dx, dy in N8 if inb(x + dx, y + dy)]
                if v in nb8:
                    continue
                nb = [src[y + dy][x + dx] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                      if inb(x + dx, y + dy)]
                cnt = {}
                for n in nb:
                    if n is not None:
                        cnt[n] = cnt.get(n, 0) + 1
                if cnt:
                    g[y][x] = max(cnt.items(), key=lambda kv: (kv[1], str(kv[0])))[0]
                    changed = True
    return g


def count_orphans(g, keep=()):
    n = 0
    for y in range(T):
        for x in range(T):
            v = g[y][x]
            if v is None or v in keep:
                continue
            nb = [g[y + dy][x + dx] for dx, dy in N8 if inb(x + dx, y + dy)]
            if v not in nb:
                n += 1
    return n


# --- края -------------------------------------------------------------------

def _open_out(mask, x, y):
    """Пиксель вне тайла: открыт ли (воздух) соседний тайл, в который он попадает."""
    dx = -1 if x < 0 else (1 if x >= T else 0)
    dy = -1 if y < 0 else (1 if y >= T else 0)
    bit = {(0, -1): N, (1, -1): NE, (1, 0): E, (1, 1): SE,
           (0, 1): S, (-1, 1): SW, (-1, 0): W, (-1, -1): NW}[(dx, dy)]
    return not (mask & bit)


CORNERS = {  # (условие: оба ребра открыты) → вырезаемые пиксели скругления r=2
    (N, W): [(0, 0), (1, 0), (0, 1)],
    (N, E): [(15, 0), (14, 0), (15, 1)],
    (S, W): [(0, 15), (1, 15), (0, 14)],
    (S, E): [(15, 15), (14, 15), (15, 14)],
}


def compose_edges(interior, mask, ramp_name, tones, round_corners=True):
    """Собрать тайл автотайла из внутренней текстуры.

    tones: dict с индексами тонов рампы:
      outline — контур открытой грани; top — свет под верхней гранью;
      left — свет у левой грани; shade — тень у нижней/правой грани (или None).
    """
    m = reduce_mask(mask)
    g = copy(interior)
    if round_corners:
        for (a, b), pts in CORNERS.items():
            if not (m & a) and not (m & b):
                for x, y in pts:
                    g[y][x] = None

    def empty(x, y):
        if not inb(x, y):
            return _open_out(m, x, y)
        return g[y][x] is None

    out = grid(False)
    for y in range(T):
        for x in range(T):
            if g[y][x] is None:
                continue
            if any(empty(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out[y][x] = True
    # внутренние углы: оба ребра заняты, диагональ открыта → угловой пиксель контура
    for (bx, by, cx, cy) in ((N, W, 0, 0), (N, E, 15, 0), (S, W, 0, 15), (S, E, 15, 15)):
        diag = {(0, 0): NW, (15, 0): NE, (0, 15): SW, (15, 15): SE}[(cx, cy)]
        if (m & bx) and (m & by) and not (m & diag):
            out[cy][cx] = True

    res = copy(g)
    for y in range(T):
        for x in range(T):
            if g[y][x] is None:
                continue
            if out[y][x]:
                res[y][x] = (ramp_name, tones["outline"])
                continue
            up = inb(x, y - 1) and out[y - 1][x] and empty(x, y - 2)
            lf = inb(x - 1, y) and out[y][x - 1] and empty(x - 2, y)
            dn = inb(x, y + 1) and out[y + 1][x] and empty(x, y + 2)
            rt = inb(x + 1, y) and out[y][x + 1] and empty(x + 2, y)
            if up:
                res[y][x] = (ramp_name, tones["top"])
            elif lf:
                res[y][x] = (ramp_name, tones["left"])
            elif (dn or rt) and tones.get("shade") is not None:
                res[y][x] = (ramp_name, tones["shade"])
    return clean_orphans(res, keep={(ramp_name, tones["outline"])})


def atlas(rows_of_tiles):
    """rows_of_tiles[row][col] = Image 16×16 → атлас без отступов."""
    h = len(rows_of_tiles)
    w = max(len(r) for r in rows_of_tiles)
    a = Image.new("RGBA", (w * T, h * T), (0, 0, 0, 0))
    for r, row in enumerate(rows_of_tiles):
        for c, im in enumerate(row):
            a.alpha_composite(im, (c * T, r * T))
    return a


def rng(seed):
    return random.Random(seed)
