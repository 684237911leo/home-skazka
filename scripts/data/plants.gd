class_name Plants
extends RefCounted
## Растения. Только данные. Время — игровые часы.
## seed — чем сажают; soil — на каком блоке растёт; hours — до зрелости;
## stages — сколько стадий у спрайта; water — нужен полив; light — "sky" (нужен
## свет) или "dark" (нужна темнота); crop — [[предмет, мин, макс]];
## regrow — часы до нового урожая (0 — растение убирается при сборе);
## tree — {trunk, crown}: после роста становится деревом из блоков.

const S := [Blocks.Id.FARMLAND]
const GROUND := [Blocks.Id.GRASS, Blocks.Id.DIRT]

const DATA := {
	&"wheat": {seed = &"wheat_seeds", soil = S, hours = 48.0, stages = 4, water = true, light = &"sky",
		crop = [[&"wheat", 1, 2], [&"wheat_seeds", 1, 2]], regrow = 0.0},
	&"potato": {seed = &"potato", soil = S, hours = 40.0, stages = 4, water = true, light = &"sky",
		crop = [[&"potato", 2, 4]], regrow = 0.0},
	&"carrot": {seed = &"carrot", soil = S, hours = 36.0, stages = 4, water = true, light = &"sky",
		crop = [[&"carrot", 2, 3]], regrow = 0.0},
	&"pumpkin": {seed = &"pumpkin_seeds", soil = S, hours = 72.0, stages = 4, water = true, light = &"sky",
		crop = [[&"pumpkin", 1, 1], [&"pumpkin_seeds", 1, 2]], regrow = 0.0},
	&"flax": {seed = &"flax_seeds", soil = S, hours = 48.0, stages = 4, water = true, light = &"sky",
		crop = [[&"flax", 1, 3], [&"flax_seeds", 1, 2]], regrow = 0.0},
	&"berry_bush": {seed = &"berries", soil = [Blocks.Id.GRASS, Blocks.Id.DIRT, Blocks.Id.FARMLAND], hours = 72.0,
		stages = 3, water = true, light = &"sky", crop = [[&"berries", 2, 4]], regrow = 24.0},
	&"mushroom": {seed = &"mushroom", soil = [Blocks.Id.DIRT, Blocks.Id.STONE, Blocks.Id.GRASS], hours = 36.0,
		stages = 2, water = false, light = &"dark", crop = [[&"mushroom", 2, 3]], regrow = 0.0},
	&"oak": {seed = &"oak_sapling", soil = GROUND, hours = 96.0, stages = 2, water = false, light = &"sky",
		crop = [], regrow = 0.0, tree = {trunk = 5, crown = 2}},
	&"pine": {seed = &"pine_sapling", soil = GROUND, hours = 96.0, stages = 2, water = false, light = &"sky",
		crop = [], regrow = 0.0, tree = {trunk = 7, crown = 1}},
	&"apple": {seed = &"apple_sapling", soil = GROUND, hours = 96.0, stages = 2, water = false, light = &"sky",
		crop = [[&"apple", 2, 3]], regrow = 48.0, tree = {trunk = 4, crown = 2}},
}

## Сколько часов держится полив.
const WATER_HOURS := 24.0
## Удобрение: рост быстрее и +1 к первому предмету урожая.
const FERTILIZER_GROWTH := 1.5
const FERTILIZER_BONUS := 1

## Дикие растения: шанс на колонку поверхности (тип -> шанс) и на клетку пола пещеры.
const WILD_SURFACE := {&"berry_bush": 1.0 / 40.0, &"carrot": 1.0 / 70.0, &"potato": 1.0 / 70.0, &"pumpkin": 1.0 / 150.0}
const WILD_CAVE := {&"mushroom": 1.0 / 25.0}
const WILD_CAVE_MIN_Y := 130
## Площадка портала остаётся чистой: столько колонок в обе стороны от центра карты.
const WILD_SKIP_HALF := 10


static func exists(type: StringName) -> bool:
	return DATA.has(type)


static func by_seed(item: StringName) -> StringName:
	for t in DATA:
		if DATA[t].seed == item:
			return t
	return &""


static func get_data(type: StringName) -> Dictionary:
	return DATA.get(type, {})
