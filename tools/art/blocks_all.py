"""Одна команда для блоков: атласы + превью самопроверки.

Из корня репозитория:
    python3 tools/art/blocks_all.py [папка_превью] [референс.png] [старый_снимок.png] [снимок_v1.png]
По умолчанию превью в /tmp/blocks_preview; без референса и снимков compare.png содержит только итог.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import blocks_preview  # noqa: E402
import blocks_terrain  # noqa: E402

if __name__ == "__main__":
    blocks_terrain.build()
    a = sys.argv[1:] + [""] * 4
    dst = a[0] or "/tmp/blocks_preview"
    blocks_preview.main(dst, a[1], a[2], a[3])
    print("атласы:", blocks_terrain.OUT, "| превью:", dst)
