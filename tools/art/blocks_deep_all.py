"""Одна команда для глубин: блоки, кристаллы, жидкости + превью самопроверки.

Из корня репозитория:
    python3 tools/art/blocks_deep_all.py [папка_превью] [референс.png]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import blocks_deep  # noqa: E402
import blocks_deep_liquids  # noqa: E402
import blocks_deep_preview  # noqa: E402

if __name__ == "__main__":
    blocks_deep.build()
    blocks_deep_liquids.build()
    a = sys.argv[1:] + [""] * 2
    dst = a[0] or "/tmp/deep_preview"
    blocks_deep_preview.main(dst, a[1])
    print("готово:", blocks_deep.OUT, blocks_deep_liquids.OUT, "| превью:", dst)
