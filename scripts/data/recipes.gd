class_name Recipes
extends RefCounted
## Рецепты. station "" = руками; level — минимальный уровень станка.

const LIST := [
	# Руками
	{id = &"planks", station = &"", level = 1, inputs = {&"log": 1}, output = &"planks", count = 4},
	{id = &"stick", station = &"", level = 1, inputs = {&"planks": 2}, output = &"stick", count = 4},
	{id = &"workbench", station = &"", level = 1, inputs = {&"planks": 10}, output = &"workbench", count = 1},
	{id = &"compost", station = &"", level = 1, inputs = {&"wheat": 3, &"dirt": 2}, output = &"compost", count = 2},
	# Верстак
	{id = &"chest", station = &"workbench", level = 1, inputs = {&"planks": 8}, output = &"chest", count = 1},
	{id = &"torch", station = &"workbench", level = 1, inputs = {&"stick": 1, &"coal": 1}, output = &"torch", count = 4},
	{id = &"wood_pickaxe", station = &"workbench", level = 1, inputs = {&"planks": 3, &"stick": 2}, output = &"wood_pickaxe", count = 1},
	{id = &"wood_axe", station = &"workbench", level = 1, inputs = {&"planks": 3, &"stick": 2}, output = &"wood_axe", count = 1},
	{id = &"wood_sword", station = &"workbench", level = 1, inputs = {&"planks": 2, &"stick": 1}, output = &"wood_sword", count = 1},
	{id = &"wood_shield", station = &"workbench", level = 1, inputs = {&"planks": 6}, output = &"wood_shield", count = 1},
	{id = &"stone_pickaxe", station = &"workbench", level = 1, inputs = {&"stone": 3, &"stick": 2}, output = &"stone_pickaxe", count = 1},
	{id = &"stone_axe", station = &"workbench", level = 1, inputs = {&"stone": 3, &"stick": 2}, output = &"stone_axe", count = 1},
	{id = &"stone_sword", station = &"workbench", level = 1, inputs = {&"stone": 2, &"stick": 1}, output = &"stone_sword", count = 1},
	{id = &"furnace", station = &"workbench", level = 1, inputs = {&"stone": 20}, output = &"furnace", count = 1},
	{id = &"hearth", station = &"workbench", level = 1, inputs = {&"stone": 10, &"planks": 5}, output = &"hearth", count = 1},
	{id = &"loom", station = &"workbench", level = 1, inputs = {&"planks": 12, &"stick": 4}, output = &"loom", count = 1},
	{id = &"anvil", station = &"workbench", level = 1, inputs = {&"iron_ingot": 5, &"stone": 10}, output = &"anvil", count = 1},
	{id = &"wood_hoe", station = &"workbench", level = 1, inputs = {&"planks": 2, &"stick": 2}, output = &"wood_hoe", count = 1},
	{id = &"stone_hoe", station = &"workbench", level = 1, inputs = {&"stone": 2, &"stick": 2}, output = &"stone_hoe", count = 1},
	{id = &"watering_can", station = &"workbench", level = 1, inputs = {&"planks": 5}, output = &"watering_can", count = 1},
	{id = &"bed", station = &"workbench", level = 1, inputs = {&"planks": 12}, output = &"bed", count = 1},
	{id = &"wood_spear", station = &"workbench", level = 1, inputs = {&"stick": 3, &"planks": 1}, output = &"wood_spear", count = 1},
	{id = &"stone_spear", station = &"workbench", level = 1, inputs = {&"stick": 2, &"stone": 2}, output = &"stone_spear", count = 1},
	{id = &"bow", station = &"workbench", level = 1, inputs = {&"stick": 3, &"thread": 2}, output = &"bow", count = 1},
	{id = &"arrow", station = &"workbench", level = 1, inputs = {&"stick": 1, &"feather": 1, &"stone": 1}, output = &"arrow", count = 4},
	{id = &"big_chest", station = &"workbench", level = 2, inputs = {&"planks": 16, &"iron_ingot": 2}, output = &"big_chest", count = 1},
	# Печь
	{id = &"iron_ingot", station = &"furnace", level = 1, inputs = {&"iron_ore": 1, &"coal": 1}, output = &"iron_ingot", count = 1},
	# Наковальня
	{id = &"iron_pickaxe", station = &"anvil", level = 1, inputs = {&"iron_ingot": 3, &"stick": 2}, output = &"iron_pickaxe", count = 1},
	{id = &"iron_axe", station = &"anvil", level = 1, inputs = {&"iron_ingot": 3, &"stick": 2}, output = &"iron_axe", count = 1},
	{id = &"iron_sword", station = &"anvil", level = 1, inputs = {&"iron_ingot": 2, &"stick": 1}, output = &"iron_sword", count = 1},
	{id = &"iron_hoe", station = &"anvil", level = 1, inputs = {&"iron_ingot": 2, &"stick": 2}, output = &"iron_hoe", count = 1},
	{id = &"iron_spear", station = &"anvil", level = 1, inputs = {&"iron_ingot": 2, &"stick": 2}, output = &"iron_spear", count = 1},
	{id = &"iron_helmet", station = &"anvil", level = 2, inputs = {&"iron_ingot": 5}, output = &"iron_helmet", count = 1},
	{id = &"iron_chestplate", station = &"anvil", level = 2, inputs = {&"iron_ingot": 8}, output = &"iron_chestplate", count = 1},
	{id = &"iron_leggings", station = &"anvil", level = 2, inputs = {&"iron_ingot": 7}, output = &"iron_leggings", count = 1},
	{id = &"iron_boots", station = &"anvil", level = 2, inputs = {&"iron_ingot": 4}, output = &"iron_boots", count = 1},
	# Очаг
	{id = &"baked_potato", station = &"hearth", level = 1, inputs = {&"potato": 1}, output = &"baked_potato", count = 1},
	{id = &"bread", station = &"hearth", level = 1, inputs = {&"wheat": 3}, output = &"bread", count = 1},
	{id = &"mushroom_soup", station = &"hearth", level = 1, inputs = {&"mushroom": 2, &"root": 1}, output = &"mushroom_soup", count = 1},
	{id = &"veg_stew", station = &"hearth", level = 1, inputs = {&"potato": 1, &"carrot": 1, &"mushroom": 1}, output = &"veg_stew", count = 1},
	{id = &"pumpkin_pie", station = &"hearth", level = 1, inputs = {&"pumpkin": 1, &"wheat": 2}, output = &"pumpkin_pie", count = 1},
	{id = &"cooked_meat", station = &"hearth", level = 1, inputs = {&"meat": 1}, output = &"cooked_meat", count = 1},
	{id = &"meat_stew", station = &"hearth", level = 1, inputs = {&"meat": 1, &"potato": 1, &"carrot": 1}, output = &"meat_stew", count = 1},
	# Ткацкий стол
	{id = &"thread", station = &"loom", level = 1, inputs = {&"flax": 2}, output = &"thread", count = 2},
	{id = &"linen", station = &"loom", level = 1, inputs = {&"flax": 3}, output = &"linen", count = 1},
	{id = &"linen_shirt", station = &"loom", level = 1, inputs = {&"linen": 3}, output = &"linen_shirt", count = 1},
	{id = &"linen_pants", station = &"loom", level = 1, inputs = {&"linen": 3}, output = &"linen_pants", count = 1},
	{id = &"tshirt", station = &"loom", level = 1, inputs = {&"linen": 2}, output = &"tshirt", count = 1},
	{id = &"pants", station = &"loom", level = 1, inputs = {&"linen": 2}, output = &"pants", count = 1},
	{id = &"leather", station = &"loom", level = 1, inputs = {&"hide": 2}, output = &"leather", count = 1},
	{id = &"fur_coat", station = &"loom", level = 1, inputs = {&"hide": 6, &"thread": 2}, output = &"fur_coat", count = 1},
	{id = &"fur_hat", station = &"loom", level = 1, inputs = {&"hide": 2, &"thread": 1}, output = &"fur_hat", count = 1},
	{id = &"leather_helmet", station = &"loom", level = 1, inputs = {&"leather": 3}, output = &"leather_helmet", count = 1},
	{id = &"leather_chest", station = &"loom", level = 1, inputs = {&"leather": 5}, output = &"leather_chest", count = 1},
	{id = &"leather_legs", station = &"loom", level = 1, inputs = {&"leather": 4}, output = &"leather_legs", count = 1},
	{id = &"leather_boots", station = &"loom", level = 1, inputs = {&"leather": 2}, output = &"leather_boots", count = 1},
]


static func find(id: StringName) -> Dictionary:
	for r in LIST:
		if r.id == id:
			return r
	return {}


## Рецепт, которым делается предмет (для починки), или {}.
static func making(item: StringName) -> Dictionary:
	for r in LIST:
		if r.output == item:
			return r
	return {}


## Рецепты, доступные на станке этого уровня. type "" — руками.
static func for_station(type: StringName, level: int = 1) -> Array:
	var out := []
	for r in LIST:
		if r.station == type and r.level <= level:
			out.append(r)
	return out
