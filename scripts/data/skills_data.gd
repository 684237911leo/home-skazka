class_name SkillsData
extends RefCounted
## Навыки, кривая опыта, перки и опыт за дела. Только данные.

const IDS := [&"chopping", &"mining", &"farming", &"smithing", &"building", &"combat", &"cooking"]

## Переход с уровня L на L+1 стоит round(XP_BASE * L^XP_EXP). Потолка нет.
const XP_BASE := 20.0
const XP_EXP := 1.5
## Перк выбирается на каждом PERK_EVERY-м уровне.
const PERK_EVERY := 10

## Числа, на которые влияют навыки. base — значение без навыков и перков.
const STATS := {
	&"chop_speed": 1.0, # скорость рубки
	&"mine_speed": 1.0, # скорость копания камня и руды
	&"seed_mult": 1.0, # множитель шанса семян и саженцев
	&"double_ore_chance": 0.0,
	&"growth_speed": 1.0,
	&"harvest_bonus": 0.0, # штук к каждому урожаю
	&"wear_save_chance": 0.0, # шанс, что инструмент не износится
	&"smith_save_chance": 0.0, # шанс вернуть единицу ресурса при крафте на печи и наковальне
	&"build_speed": 1.0,
	&"block_strength": 1.0, # во сколько раз дольше зомби ломают постройки
	&"damage": 1.0,
	&"damage_taken": 1.0,
	&"food_value": 1.0,
	&"cook_save_chance": 0.0, # шанс вернуть единицу продукта при готовке
}

## Прибавка к числу за каждый уровень выше первого.
const LEVEL_BONUS := {
	&"chopping": {&"chop_speed": 0.02},
	&"mining": {&"mine_speed": 0.02},
	&"farming": {&"growth_speed": 0.02},
	&"smithing": {&"wear_save_chance": 0.005},
	&"building": {&"build_speed": 0.02},
	&"combat": {&"damage": 0.02},
	&"cooking": {&"food_value": 0.02},
}

## Перки: PERKS[навык][уровень] = [перк А, перк Б]. Эффект — ["mul", x] или ["add", x].
## Перки 20-го уровня и выше ещё не придуманы (открытый вопрос GDD).
const PERKS := {
	&"chopping": {10: [
		{id = &"chop_fast", stats = {&"chop_speed": ["mul", 1.3]}},
		{id = &"chop_seeds", stats = {&"seed_mult": ["mul", 2.0]}},
	]},
	&"mining": {10: [
		{id = &"mine_fast", stats = {&"mine_speed": ["mul", 1.3]}},
		{id = &"mine_double", stats = {&"double_ore_chance": ["add", 0.2]}},
	]},
	&"farming": {10: [
		{id = &"farm_yield", stats = {&"harvest_bonus": ["add", 1.0]}},
		{id = &"farm_growth", stats = {&"growth_speed": ["mul", 1.3]}},
	]},
	&"smithing": {10: [
		{id = &"smith_durable", stats = {&"wear_save_chance": ["add", 0.25]}},
		{id = &"smith_thrifty", stats = {&"smith_save_chance": ["add", 0.25]}},
	]},
	&"building": {10: [
		{id = &"build_fast", stats = {&"build_speed": ["mul", 1.3]}},
		{id = &"build_strong", stats = {&"block_strength": ["mul", 1.5]}},
	]},
	&"combat": {10: [
		{id = &"combat_damage", stats = {&"damage": ["mul", 1.2]}},
		{id = &"combat_guard", stats = {&"damage_taken": ["mul", 0.8]}},
	]},
	&"cooking": {10: [
		{id = &"cook_filling", stats = {&"food_value": ["mul", 1.2]}},
		{id = &"cook_thrifty", stats = {&"cook_save_chance": ["add", 0.25]}},
	]},
}

## Опыт за дела: action -> [навык, опыт].
const XP := {
	&"dig_wood": [&"chopping", 1],
	&"dig_stone": [&"mining", 1],
	&"dig_ore": [&"mining", 3],
	&"place_block": [&"building", 1],
	&"till": [&"farming", 1],
	&"plant": [&"farming", 1],
	&"harvest": [&"farming", 2],
	&"craft_workbench": [&"building", 1],
	&"craft_furnace": [&"smithing", 2],
	&"craft_anvil": [&"smithing", 3],
	&"craft_hearth": [&"cooking", 2],
	&"hit": [&"combat", 1],
	&"kill": [&"combat", 5],
}


static func xp_to_next(level: int) -> int:
	return int(round(XP_BASE * pow(level, XP_EXP)))


static func perk_options(skill: StringName, level: int) -> Array:
	return PERKS.get(skill, {}).get(level, [])


static func find_perk(id: StringName) -> Dictionary:
	for s in PERKS:
		for lvl in PERKS[s]:
			for p in PERKS[s][lvl]:
				if p.id == id:
					return p
	return {}
