class_name Stations
extends RefCounted
## Станки и сундуки, которые ставятся на карту. Только данные.
## size — клеток в ширину и высоту (origin — левая нижняя клетка);
## slots — ячеек хранения (0 у станков); upgrades[n] — цена перехода на уровень n;
## xp — опыт за крафт (SkillsData.XP); save — шанс навыка вернуть единицу ресурса.

## Радиус (в клетках), в котором станок видит сундуки.
const CHEST_RADIUS := 6

const DATA := {
	&"workbench": {size = Vector2i(2, 1), slots = 0, xp = &"craft_workbench", upgrades = {2: {&"planks": 20, &"iron_ingot": 2}}},
	&"furnace": {size = Vector2i(2, 2), slots = 0, xp = &"craft_furnace", save = &"smith_save_chance", upgrades = {}},
	&"anvil": {size = Vector2i(2, 1), slots = 0, xp = &"craft_anvil", save = &"smith_save_chance", upgrades = {2: {&"iron_ingot": 10, &"coal": 10}}},
	&"hearth": {size = Vector2i(2, 2), slots = 0, xp = &"craft_hearth", save = &"cook_save_chance", upgrades = {}},
	&"loom": {size = Vector2i(2, 2), slots = 0, upgrades = {}},
	&"chest": {size = Vector2i(2, 1), slots = 24, upgrades = {}},
	&"big_chest": {size = Vector2i(2, 2), slots = 48, upgrades = {}},
	## Кровать 3×1: герой ростом 3 блока лежит.
	&"bed": {size = Vector2i(3, 1), slots = 0, upgrades = {}},
}


static func exists(type: StringName) -> bool:
	return DATA.has(type)


static func size(type: StringName) -> Vector2i:
	return DATA.get(type, {}).get(&"size", Vector2i.ZERO)


static func slots(type: StringName) -> int:
	return DATA.get(type, {}).get(&"slots", 0)


static func max_level(type: StringName) -> int:
	var ups: Dictionary = DATA.get(type, {}).get(&"upgrades", {})
	var m := 1
	for lvl in ups:
		m = maxi(m, lvl)
	return m


## Пустой словарь, если такого уровня нет.
static func upgrade_cost(type: StringName, to_level: int) -> Dictionary:
	return DATA.get(type, {}).get(&"upgrades", {}).get(to_level, {})


static func xp_action(type: StringName) -> StringName:
	return DATA.get(type, {}).get(&"xp", &"")


static func save_stat(type: StringName) -> StringName:
	return DATA.get(type, {}).get(&"save", &"")


## Предмет, который возвращается, когда объект забирают.
static func item_of(type: StringName) -> StringName:
	return type
