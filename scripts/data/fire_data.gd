class_name FireData
extends RefCounted
## Огонь: что горит, как долго, как перекидывается, урон и пределы. Только данные.
## Время — секунды игрового времени. Шанс — вероятность в секунду поджечь
## одного соседа (умножается на силу огня).

## Шаг логики огня.
const TICK := 0.25
## Больше одновременно не горит: новые возгорания ждут в очереди.
const MAX_BURNING := 300
## Длина очереди отложенных возгораний; лишнее просто не загорается.
const MAX_DEFERRED := 600
## Урон в секунду тому, кто стоит в горящей клетке.
const DAMAGE_PER_SEC := 6.0
## Радиус света горящей клетки (в клетках) — для отрисовки.
const LIGHT_RADIUS := 3
## Шанс в секунду, что горящая клетка выпустит событие дыма.
const SMOKE_PER_SEC := 1.0
## Вверх огонь лезет охотнее: множитель шанса для верхних соседей.
const SPREAD_UP_MULT := 1.5
## Сколько событий копится, если их никто не забирает.
const MAX_EVENTS := 512

## Горючие блоки по имени из Blocks.Id (имени может ещё не быть — тогда пропуск).
## time — сколько горит; spread — шанс в секунду; result — имя блока после; ash — пепел-частицы.
const BLOCKS := {
	"WOOD": {time = 8.0, spread = 0.35, result = "AIR", ash = false},
	"LEAVES": {time = 1.5, spread = 0.8, result = "AIR", ash = true},
	"PLANKS": {time = 10.0, spread = 0.25, result = "AIR", ash = false},
}

## Горючие объекты WorldObjects. Печь, очаг и наковальня здесь нет: не горят.
## Сундуки сгорают, их вещи выпадают (см. Fire.take_drops).
const OBJECTS := {
	&"workbench": {time = 10.0, spread = 0.3},
	&"loom": {time = 8.0, spread = 0.35},
	&"bed": {time = 6.0, spread = 0.4},
	&"chest": {time = 10.0, spread = 0.25},
	&"big_chest": {time = 12.0, spread = 0.25},
}

## Растения Farm (посевы, ростки) — сгорают через колбэк.
const PLANT := {time = 1.5, spread = 0.6}

## Источники огня и их сила. Факела нет: факел у горючего не поджигает (допущение).
const SOURCES := {
	&"fire": 1.0,
	&"lava": 1.5,
	&"spell": 1.2,
	&"flint": 1.0,
	&"campfire": 1.0,
	&"lightning": 2.0,
}

## Заготовка предмета-огнива. В Items пока не добавлен — решит тред предметов.
const ITEM_CANDIDATES := {
	&"flint": {kind = &"tool", stack = 1, durability = 40, source = &"flint"},
}

static var _by_id := {}


static func _cache() -> Dictionary:
	if _by_id.is_empty():
		for name in BLOCKS:
			var id: int = Blocks.Id.get(name, -1)
			if id < 0:
				continue
			var d: Dictionary = BLOCKS[name].duplicate()
			d.result_id = Blocks.Id.get(d.result, Blocks.Id.AIR)
			_by_id[id] = d
	return _by_id


static func is_flammable_block(id: int) -> bool:
	return _cache().has(id)


## {time, spread, result_id, ash} или {}.
static func block_burn(id: int) -> Dictionary:
	return _cache().get(id, {})


## {time, spread} или {}.
static func object_burn(type: StringName) -> Dictionary:
	return OBJECTS.get(type, {})


## Сила источника; 0 — этот источник не поджигает.
static func source_power(source: StringName) -> float:
	return SOURCES.get(source, 0.0)
