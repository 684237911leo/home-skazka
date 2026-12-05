"""Художник Фона: собрать все слои, превью и самопроверку одной командой.

python3 tools/art/bg_all.py
  → assets/sprites/bg/*.png
  → превью и отчёт самопроверки в $BG_PREVIEW (по умолчанию /tmp/art-bg)
"""
import os
from PIL import Image

import bg_sky
import bg_mountains
import bg_forest
import bg_cave
import bg_scene
from bg_common import OUT, PREVIEW, orphans, colors, grid


def seam_score(img, axis="x"):
    """Доля строк, где пиксели по обе стороны шва совпадают, против той же доли внутри картинки.
    Бесшовный слой: на шве не хуже, чем в среднем внутри."""
    w, h = img.size
    px = img.load()
    if axis == "x":
        at_seam = sum(px[w - 1, y] == px[0, y] for y in range(h)) / h
        inside = sum(sum(px[x, y] == px[x + 1, y] for y in range(h)) for x in range(0, w - 1, 7)) / (h * len(range(0, w - 1, 7)))
    else:
        at_seam = sum(px[x, h - 1] == px[x, 0] for x in range(w)) / w
        inside = sum(sum(px[x, y] == px[x, y + 1] for x in range(w)) for y in range(0, h - 1, 7)) / (w * len(range(0, h - 1, 7)))
    return at_seam, inside


def main():
    bg_sky.main()
    bg_mountains.main()
    bg_forest.main()
    bg_cave.main()
    bg_scene.main()
    lines = ["файл | размер | цветов | сирот | шов x (на шве / внутри)"]
    names = sorted(n for n in os.listdir(OUT) if n.endswith(".png"))
    for n in names:
        im = Image.open(os.path.join(OUT, n)).convert("RGBA")
        wrap = n not in ("sun.png",) and not n.startswith("cloud_")
        o = orphans(im, wrap=wrap)
        s = seam_score(im) if wrap else ("—", "—")
        sx = f"{s[0]:.2f} / {s[1]:.2f}" if wrap else "—"
        lines.append(f"{n} | {im.width}x{im.height} | {len(colors(im))} | {o} | {sx}")
        grid(im if im.width <= 256 else im.crop((0, 0, 256, im.height)), 8).save(os.path.join(PREVIEW, f"x8_{n}"))
    cave = Image.open(os.path.join(OUT, "cave_bg.png")).convert("RGBA")
    sy = seam_score(cave, "y")
    lines.append(f"cave_bg.png шов y: {sy[0]:.2f} / {sy[1]:.2f}")
    report = "\n".join(lines)
    print(report)
    with open(os.path.join(PREVIEW, "selfcheck.txt"), "w") as f:
        f.write(report + "\n")


if __name__ == "__main__":
    main()
