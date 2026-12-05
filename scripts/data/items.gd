class_name Items
extends RefCounted
## Все предметы игры. Только данные. В сохранениях предмет записан строковым id,
## поэтому новые предметы можно добавлять куда угодно.
##
## Поля: kind (resource, tool, weapon, armor, placeable, light, seed, food, utility, clothing, ammo), stack,
## dur (прочность, 0 = нет), tool (pickaxe, axe), tier, power (во сколько раз
## быстрее рук), block (какой блок ставит), object (какой станок/сундук ставит).
## Части тела одежды и брони, урон оружия — в combat_data.gd.

const DATA := {
	# Ресурсы
	&"dirt": {kind = &"resource", stack = 99, block = Blocks.Id.DIRT},
	&"stone": {kind = &"resource", stack = 99, block = Blocks.Id.STONE},
	&"coal": {kind = &"resource", stack = 99},
	&"iron_ore": {kind = &"resource", stack = 99},
	&"iron_ingot": {kind = &"resource", stack = 99},
	&"log": {kind = &"resource", stack = 99},
	&"planks": {kind = &"resource", stack = 99, block = Blocks.Id.PLANKS},
	&"stick": {kind = &"resource", stack = 99},
	&"torch": {kind = &"light", stack = 99},
	# Инструменты
	&"wood_pickaxe": {kind = &"tool", stack = 1, dur = 60, tool = &"pickaxe", tier = 1, power = 1.5},
	&"stone_pickaxe": {kind = &"tool", stack = 1, dur = 130, tool = &"pickaxe", tier = 2, power = 2.0},
	&"iron_pickaxe": {kind = &"tool", stack = 1, dur = 250, tool = &"pickaxe", tier = 3, power = 3.0},
	&"wood_axe": {kind = &"tool", stack = 1, dur = 60, tool = &"axe", tier = 1, power = 1.5},
	&"stone_axe": {kind = &"tool", stack = 1, dur = 130, tool = &"axe", tier = 2, power = 2.0},
	&"iron_axe": {kind = &"tool", stack = 1, dur = 250, tool = &"axe", tier = 3, power = 3.0},
	# Оружие (бой появится в 1.4)
	&"wood_sword": {kind = &"weapon", stack = 1, dur = 60},
	&"stone_sword": {kind = &"weapon", stack = 1, dur = 130},
	&"iron_sword": {kind = &"weapon", stack = 1, dur = 250},
	&"wood_shield": {kind = &"weapon", stack = 1, dur = 80},
	# Броня (носится с 1.4)
	&"iron_helmet": {kind = &"armor", stack = 1, dur = 200},
	&"iron_chestplate": {kind = &"armor", stack = 1, dur = 300},
	&"iron_leggings": {kind = &"armor", stack = 1, dur = 260},
	&"iron_boots": {kind = &"armor", stack = 1, dur = 180},
	# Растения и урожай (1.3)
	&"wheat_seeds": {kind = &"seed", stack = 99},
	&"flax_seeds": {kind = &"seed", stack = 99},
	&"pumpkin_seeds": {kind = &"seed", stack = 99},
	&"oak_sapling": {kind = &"seed", stack = 99},
	&"pine_sapling": {kind = &"seed", stack = 99},
	&"apple_sapling": {kind = &"seed", stack = 99},
	&"wheat": {kind = &"resource", stack = 99},
	&"flax": {kind = &"resource", stack = 99},
	&"compost": {kind = &"resource", stack = 99},
	# Еда (числа сытости — в foods.gd). Картофель, морковь, ягоды и грибы ещё и сажаются.
	&"berries": {kind = &"food", stack = 99},
	&"apple": {kind = &"food", stack = 99},
	&"carrot": {kind = &"food", stack = 99},
	&"potato": {kind = &"food", stack = 99},
	&"mushroom": {kind = &"food", stack = 99},
	&"root": {kind = &"food", stack = 99},
	&"pumpkin": {kind = &"food", stack = 99},
	&"baked_potato": {kind = &"food", stack = 99},
	&"bread": {kind = &"food", stack = 99},
	&"mushroom_soup": {kind = &"food", stack = 20},
	&"veg_stew": {kind = &"food", stack = 20},
	&"pumpkin_pie": {kind = &"food", stack = 20},
	# Инструменты фермера
	&"wood_hoe": {kind = &"tool", stack = 1, dur = 60, tool = &"hoe", tier = 1, power = 1.0},
	&"stone_hoe": {kind = &"tool", stack = 1, dur = 130, tool = &"hoe", tier = 2, power = 1.0},
	&"iron_hoe": {kind = &"tool", stack = 1, dur = 250, tool = &"hoe", tier = 3, power = 1.0},
	## Лейка не кончается и не изнашивается (воды в мире нет до этапа 4).
	&"watering_can": {kind = &"utility", stack = 1},
	# Оружие и боеприпасы (1.4)
	&"wood_spear": {kind = &"weapon", stack = 1, dur = 60},
	&"stone_spear": {kind = &"weapon", stack = 1, dur = 130},
	&"iron_spear": {kind = &"weapon", stack = 1, dur = 250},
	&"bow": {kind = &"weapon", stack = 1, dur = 150},
	&"arrow": {kind = &"ammo", stack = 99},
	# Одежда (тепло) и кожаная броня (1.4)
	&"tshirt": {kind = &"clothing", stack = 1, dur = 300},
	&"pants": {kind = &"clothing", stack = 1, dur = 300},
	&"linen_shirt": {kind = &"clothing", stack = 1, dur = 400},
	&"linen_pants": {kind = &"clothing", stack = 1, dur = 400},
	&"fur_coat": {kind = &"clothing", stack = 1, dur = 400},
	&"fur_hat": {kind = &"clothing", stack = 1, dur = 300},
	&"leather_helmet": {kind = &"armor", stack = 1, dur = 120},
	&"leather_chest": {kind = &"armor", stack = 1, dur = 180},
	&"leather_legs": {kind = &"armor", stack = 1, dur = 150},
	&"leather_boots": {kind = &"armor", stack = 1, dur = 100},
	# Добыча с животных и ткани (1.4)
	&"meat": {kind = &"food", stack = 99},
	&"cooked_meat": {kind = &"food", stack = 99},
	&"meat_stew": {kind = &"food", stack = 20},
	&"hide": {kind = &"resource", stack = 99},
	&"leather": {kind = &"resource", stack = 99},
	&"feather": {kind = &"resource", stack = 99},
	&"thread": {kind = &"resource", stack = 99},
	&"linen": {kind = &"resource", stack = 99},
	# Станки и сундуки
	&"workbench": {kind = &"placeable", stack = 10, object = &"workbench"},
	&"furnace": {kind = &"placeable", stack = 10, object = &"furnace"},
	&"anvil": {kind = &"placeable", stack = 10, object = &"anvil"},
	&"hearth": {kind = &"placeable", stack = 10, object = &"hearth"},
	&"loom": {kind = &"placeable", stack = 10, object = &"loom"},
	&"chest": {kind = &"placeable", stack = 10, object = &"chest"},
	&"big_chest": {kind = &"placeable", stack = 10, object = &"big_chest"},
	&"bed": {kind = &"placeable", stack = 10, object = &"bed"},
}


static func all_ids() -> Array:
	return DATA.keys()


static func exists(id: StringName) -> bool:
	return DATA.has(id)


static func _field(id: StringName, field: StringName, default: Variant) -> Variant:
	var d: Dictionary = DATA.get(id, {})
	return d.get(field, default)


## 0 у неизвестного предмета: его нельзя положить никуда.
static func max_stack(id: StringName) -> int:
	return _field(id, &"stack", 0)


static func kind(id: StringName) -> StringName:
	return _field(id, &"kind", &"")


static func max_durability(id: StringName) -> int:
	return _field(id, &"dur", 0)


static func tool_type(id: StringName) -> StringName:
	return _field(id, &"tool", &"")


static func tool_tier(id: StringName) -> int:
	return _field(id, &"tier", 0)


static func tool_power(id: StringName) -> float:
	return _field(id, &"power", 1.0)


static func places_block(id: StringName) -> int:
	return _field(id, &"block", -1)


static func places_object(id: StringName) -> StringName:
	return _field(id, &"object", &"")
