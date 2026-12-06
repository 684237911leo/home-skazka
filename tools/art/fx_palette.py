"""Рампы эффектов и частиц (тред 1-15). Общие рампы берутся из palette.py.

Каждая рампа — от тёмного [0] к светлому [-1], с hue shifting:
тени холоднее и насыщеннее, света теплее.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from palette import RAMPS  # noqa: E402
from plants_palette import FOLIAGE_OAK, FOLIAGE_APPLE, BARK, WOOD_CUT  # noqa: E402

FX = {
    # огонь: [0] тёмно-бордовый край, [-1] почти белое ядро
    "FIRE": ["#4a0e24", "#9a1e22", "#dc4a1a", "#f8842a", "#ffc23e", "#fff2a0"],
    # искры удара и угольки: от оранжевого к белому
    "SPARK": ["#a8381a", "#f08a26", "#ffd25a", "#fffbe0"],
    # пыль земли (тёплая, светлее земли — пыль висит в воздухе)
    "DUST": ["#4a2e2c", "#6e4a3a", "#93704f", "#b89468", "#d8bb8c", "#f0dcb0"],
    # дым: холодный серо-фиолетовый
    "SMOKE": ["#24202e", "#3e3a4c", "#5c5a6c", "#80808e", "#a8aab4", "#cfd2d8"],
    # вода
    "WATER": ["#102a6a", "#1a54b4", "#2f88e0", "#6cbcf6", "#bdeaff", "#f4feff"],
    # золото повышения навыка
    "GLORY": ["#5a2a08", "#a8600c", "#e89c1a", "#ffd23e", "#fff08a", "#fffde6"],
    # портал: фиолетовый и бирюзовый
    "PORTAL": ["#22104e", "#4e22a0", "#8448e0", "#b88aff", "#e8d4ff"],
    "PORTAL_CYAN": ["#0c3a5e", "#1e86b8", "#52d0ee", "#c8faff"],
    # лечение
    "HEAL": ["#0c3a26", "#1a7a3a", "#40c04a", "#98ec6a", "#e6ffd0"],
    # прах зомби: серо-зелёный, как гнилая плоть, остывшая на рассвете
    "ASH": ["#1e2622", "#36423a", "#526050", "#768266", "#a0a888", "#cccdb4"],
    # крошки еды (хлеб, печёное)
    "CRUMB": ["#4a2414", "#844a22", "#bc8038", "#e4b462", "#f8dc98"],
    # сон: бледно-голубые буквы
    "DREAM": ["#1c2462", "#3c56b4", "#7ea2ec", "#cfe0ff", "#ffffff"],
    # цифры урона
    "NUM_NORMAL": ["#3a0e18", "#ffc84a", "#fffbe6"],   # контур, низ, верх
    "NUM_CRIT": ["#2e0612", "#ee3a1c", "#ffb03a"],
    "NUM_HEAL": ["#0a2a18", "#3cbc48", "#c8ff9a"],
}

# Крошки при копании: материал -> (основная рампа, вторая рампа или None).
# Вторая — для части крошек (трава поверх земли, руда в камне).
CHIP_MATERIALS = {
    "dirt": (RAMPS["DIRT"][1:6], None),
    "grass": (RAMPS["DIRT"][1:6], RAMPS["GRASS"][1:6]),
    "stone": (RAMPS["STONE"][1:6], None),
    "coal": (RAMPS["STONE"][1:6], RAMPS["COAL"][0:5]),
    "iron": (RAMPS["STONE"][1:6], RAMPS["IRON"][0:5]),
    "wood": (BARK[0:5], WOOD_CUT[0:5]),
    "leaves": (FOLIAGE_OAK[1:6], FOLIAGE_APPLE[2:6] + ["#d8f070"]),
    "planks": (RAMPS["WOOD"][0:5], RAMPS["WOOD"][1:6]),
    "farmland": (["#1c0c10", "#2e1612", "#46241a", "#5e3422", "#7a4a2c"], None),
}
