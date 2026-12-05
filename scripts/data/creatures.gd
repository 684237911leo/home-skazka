class_name Creatures
extends RefCounted
## Существа. Только данные. size — клетки (ширина, высота); speed — клеток в секунду;
## step — на сколько блоков поднимается без прыжка; ai — поведение;
## aggro — с какого расстояния замечает героя; loot — [[предмет, мин, макс]].

const DATA := {
	&"zombie": {size = Vector2i(1, 3), hp = 40.0, speed = 1.2, dmg = 10.0, cd = 1.2, reach = 1.5, step = 1,
		ai = &"zombie", aggro = 4.0, hostile = true, loot = [[&"hide", 0, 1]],
		## Ломает блок перед собой за dig_time × break_mult секунд.
		break_mult = 4.0},
	&"spider": {size = Vector2i(2, 1), hp = 20.0, speed = 3.0, dmg = 6.0, cd = 0.9, reach = 1.5, step = 1,
		ai = &"spider", aggro = 10.0, hostile = true, climbs = true, loot = [[&"thread", 1, 2]]},
	&"rabbit": {size = Vector2i(1, 1), hp = 6.0, speed = 4.0, dmg = 0.0, cd = 1.0, reach = 0.0, step = 1,
		ai = &"flee", aggro = 6.0, hostile = false, loot = [[&"meat", 1, 1], [&"hide", 0, 1]]},
	&"deer": {size = Vector2i(2, 2), hp = 25.0, speed = 4.0, dmg = 0.0, cd = 1.0, reach = 0.0, step = 1,
		ai = &"flee", aggro = 8.0, hostile = false, loot = [[&"meat", 2, 3], [&"hide", 1, 2]]},
	&"boar": {size = Vector2i(2, 1), hp = 30.0, speed = 2.5, dmg = 7.0, cd = 1.0, reach = 1.5, step = 1,
		ai = &"boar", aggro = 8.0, hostile = false, loot = [[&"meat", 2, 3], [&"hide", 1, 1]]},
	&"bird": {size = Vector2i(1, 1), hp = 4.0, speed = 5.0, dmg = 0.0, cd = 1.0, reach = 0.0, step = 0,
		ai = &"flee", aggro = 6.0, hostile = false, flies = true, loot = [[&"feather", 1, 3]]},
}

## Сколько секунд обиженный кабан гонится за героем.
const BOAR_ANGRY_SECONDS := 10.0
## Сколько секунд животное бежит после испуга.
const FLEE_SECONDS := 4.0


static func exists(type: StringName) -> bool:
	return DATA.has(type)


static func get_data(type: StringName) -> Dictionary:
	return DATA.get(type, {})


static func loot(type: StringName, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	for l in get_data(type).get(&"loot", []):
		var n: int = l[1] if rng == null else rng.randi_range(l[1], l[2])
		if n > 0:
			out[l[0]] = out.get(l[0], 0) + n
	return out

## Появление: rate — в игровой час, cap — максимум одновременно, dist — [мин, макс]
## клеток от центра (портала для зомби, героя для остальных), when — night/day/any.
const SPAWN := {
	&"zombie": {rate = 4.0, cap = 8, dist = [40, 70], when = &"night", around = &"portal"},
	&"spider": {rate = 2.0, cap = 6, dist = [20, 40], when = &"any", around = &"hero", min_y = 130, y_spread = 20},
	&"animal": {rate = 3.0, cap = 8, dist = [30, 80], when = &"day", around = &"hero",
		weights = {&"rabbit": 4, &"deer": 2, &"boar": 2, &"bird": 3}},
}
## Птица появляется на столько клеток выше земли.
const BIRD_SPAWN_HEIGHT := 3
## Скорость падения: клеток за шаг логики.
const FALL_PER_STEP := 1
## Сколько попыток найти место для появления.
const SPAWN_TRIES := 10
