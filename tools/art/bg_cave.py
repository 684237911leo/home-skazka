"""Фон пещеры: тайл 256×256, бесшовный по обеим осям.

Задняя стена — крупные пласты породы с волнистыми границами (без шума),
уступы со сталактитами (вниз) и сталагмитами (вверх) силуэтами,
редкие фиолетовые кристаллы. Холодный тёмно-сине-фиолетовый, темнее стены пещеры, не чёрный.

python3 tools/art/bg_cave.py → assets/sprites/bg/cave_bg.png
"""
import math
from bg_palette import CAVE_BG
from bg_common import Canvas, despeckle, save, preview, rng

S = 256
# тоны: 0 щели, 1 тёмный пласт, 2 основной, 3 силуэты, 4 свет на кромках, 5 кристалл
DEEP, DARK, BASE, SIL, EDGE, GEM = CAVE_BG


def _wave(x, k, ph, amp):
    return amp * math.sin(x / S * math.tau * k + ph)


def _wedge(put, x, y, w, ln, down):
    """Клин (сталактит вниз / сталагмит вверх): бока лесенкой, кончик 1 px шириной 2 px.
    Свет сверху слева: левая кромка светлая, правая — в тени."""
    for k in range(ln):
        t = (ln - k) / ln
        half = max(0.5, w / 2 * t ** 1.25)
        yy = y + k if down else y - k
        lo, hi = int(round(x - half)), int(round(x + half))
        if hi - lo < 1:
            hi = lo + 1
        for xx in range(lo, hi):
            if xx == lo and hi - lo >= 3:
                col = EDGE
            elif xx >= hi - 2 and hi - lo >= 5:
                col = BASE
            else:
                col = SIL
            put(xx, yy, col)


def make_cave(seed=61):
    """Ярус пещеры: сверху свод со сталактитами, снизу пол со сталагмитами,
    между ними тёмная глубина. Свод одного тайла переходит в пол следующего."""
    r = rng(seed)
    c = Canvas(S, S)

    def put(x, y, col):
        c.set(x % S, y % S, col)

    ph = [r.uniform(0, math.tau) for _ in range(6)]
    DARK_RGB = tuple(int(DARK[j:j + 2], 16) for j in (1, 3, 5))
    ceil = [int(round(36 + 9 * math.sin(x / S * math.tau * 2 + ph[0]) + 4 * math.sin(x / S * math.tau * 5 + ph[1]))) for x in range(S)]
    floor = [int(round(214 + 5 * math.sin(x / S * math.tau * 3 + ph[2]) + 2 * math.sin(x / S * math.tau * 7 + ph[3]))) for x in range(S)]
    for x in range(S):
        # глубина: тёмный тон, к середине ещё темнее (ступени с волнистым краем)
        for y in range(ceil[x], floor[x]):
            put(x, y, DARK)
        # порода: пол и свод
        for y in range(floor[x], ceil[x] + S):
            put(x, y, SIL)
        put(x, floor[x], EDGE)              # верх пола освещён
        put(x, ceil[x] - 1, BASE)           # низ свода в тени
        put(x, ceil[x] - 2, BASE if (x // 3) % 2 else SIL)
    # дальний ряд (темнее — дальше от света): длинные тонкие сталактиты и бугры с конусами
    def far_wedge(x, y, w, ln, down):
        for k in range(ln):
            half = max(0.5, w / 2 * ((ln - k) / ln) ** 0.85)
            yy = y + k if down else y - k
            for xx in range(int(round(x - half)), max(int(round(x + half)), int(round(x - half)) + 1)):
                if c.get(xx % S, yy % S)[:3] == DARK_RGB:
                    put(xx, yy, DEEP)
    x = r.randint(0, 12)
    while x < S:
        w = r.choice((6, 8, 10, 14))
        far_wedge(x, ceil[x % S] - 2, w, r.randint(w * 3, w * 6), True)
        x += w + r.randint(4, 18)
    x = r.randint(0, 12)
    while x < S:
        w = r.choice((10, 16, 24, 30))
        far_wedge(x, floor[x % S], w, r.randint(w // 2 + 4, w + 14), False)
        x += w // 2 + r.randint(6, 22)
    # колонна: сросшиеся сталактит и сталагмит (песочные часы)
    cx = r.randint(150, 200)
    hw = 9
    for y in range(ceil[cx] - 2, floor[cx] + 2):
        k = abs(y - (ceil[cx] + floor[cx]) / 2) / ((floor[cx] - ceil[cx]) / 2)
        half = max(4, round(hw * (0.45 + 0.8 * k ** 2.2)))
        for x in range(cx - half, cx + half + 1):
            col = EDGE if x <= cx - half + (1 if half < 5 else 1) else (BASE if x >= cx + half - 1 else SIL)
            put(x, y, col)
    # пласты в породе: короткие трещины-ступеньки
    for _ in range(16):
        x0 = r.randrange(S)
        y0 = r.choice((r.randint(0, 22), r.randint(222, 250)))
        ln = r.randint(8, 22)
        for k in range(ln):
            put(x0 + k, y0 + k // 6, BASE)
            if k % 6 == 0:
                put(x0 + k, y0 + k // 6 - 1, EDGE)
    # сталактиты: крупные с мелкими рядом
    x = r.randint(0, 10)
    while x < S:
        w = r.choice((5, 7, 9, 12, 16, 22))
        _wedge(put, x, ceil[x % S] - 1, w, r.randint(w * 2, w * 4) if w < 16 else r.randint(40, 70), True)
        if r.random() < 0.7:
            sx = x + w // 2 + r.randint(2, 4)
            _wedge(put, sx, ceil[sx % S] - 1, r.choice((3, 4, 5)), r.randint(6, 14), True)
        x += w + r.randint(6, 26)
    # сталагмиты
    x = r.randint(0, 20)
    while x < S:
        w = r.choice((6, 8, 12, 16))
        _wedge(put, x, floor[x % S], w, r.randint(w + 4, w * 2 + 12), False)
        if r.random() < 0.5:
            sx = x - w // 2 - r.randint(2, 4)
            _wedge(put, sx, floor[sx % S], r.choice((3, 4, 5)), r.randint(4, 9), False)
        x += w + r.randint(14, 40)
    # кристаллы на полу и своде
    for _ in range(4):
        gx = r.randrange(S)
        on_floor = r.random() < 0.6
        for i, (dx, hgt) in enumerate(((0, 5), (2, 9), (4, 4))):
            for k in range(hgt):
                yy = floor[(gx + dx) % S] - 1 - k if on_floor else ceil[(gx + dx) % S] + k
                put(gx + dx, yy, GEM)
                put(gx + dx + 1, yy, EDGE if k else GEM)
    return despeckle(c.img)


def main():
    img = make_cave()
    save(img, "cave_bg.png")
    tile = img.copy()
    from PIL import Image
    four = Image.new("RGBA", (S * 2, S * 2))
    for dx in (0, S):
        for dy in (0, S):
            four.alpha_composite(tile, (dx, dy))
    preview(four, "cave_bg_2x2_x2.png", 2)
    preview(img.crop((0, 0, 96, 96)), "cave_bg_x8.png", 8)
    return img


if __name__ == "__main__":
    main()
