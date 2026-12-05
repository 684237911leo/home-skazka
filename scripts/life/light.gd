class_name Light
extends RefCounted
## Где светло. Небо светит сверху сквозь всё нетвёрдое; факел — в радиусе.


static func sky_open(w: WorldData, c: Vector2i) -> bool:
	for y in range(c.y - 1, -1, -1):
		if Blocks.is_solid(w.get_block(Vector2i(c.x, y))):
			return false
	return true


## lights — клетки факелов. clock (необязательно, этап 1.4) — ночью небо не светит.
static func is_lit(w: WorldData, c: Vector2i, lights: Array = [], clock: Variant = null) -> bool:
	for l in lights:
		if (l as Vector2i).distance_to(c) <= Balance.TORCH_LIGHT_RADIUS:
			return true
	if clock != null and clock.is_night():
		return false
	return sky_open(w, c)
