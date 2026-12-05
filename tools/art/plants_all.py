"""Вся флора одной командой: python3 tools/art/plants_all.py  (из корня репозитория).
Перерисовывает assets/sprites/plants/ и превью самопроверки."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import plants_trees
import plants_small
import plants_crops
import plants_preview

if __name__ == "__main__":
    plants_trees.main()
    plants_small.main()
    plants_crops.main()
    sys.argv = sys.argv[:1] + sys.argv[1:]
    plants_preview.main()
