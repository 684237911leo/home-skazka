"""Одна команда для блоков: атласы + превью самопроверки.

Из корня репозитория:
    python3 tools/art/blocks_all.py [папка_превью] [референс.png]
По умолчанию превью в /tmp/blocks_preview, референс не обязателен (без него нет compare.png).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import blocks_preview  # noqa: E402
import blocks_terrain  # noqa: E402

if __name__ == "__main__":
    blocks_terrain.build()
    dst = sys.argv[1] if len(sys.argv) > 1 else "/tmp/blocks_preview"
    ref = sys.argv[2] if len(sys.argv) > 2 else ""
    blocks_preview.main(dst, ref)
    print("атласы:", blocks_terrain.OUT, "| превью:", dst)
