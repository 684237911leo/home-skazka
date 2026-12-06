class_name ClimateSave
extends RefCounted
## Сохранение климата. Сезон и погода считаются из Clock и кода мира, комнаты —
## заливкой заново; хранить нужно только то, что не пересчитать: нагрев комнат.
## Пустые данные (сохранения до этапа 4) — комнаты прогреваются с уличной.

const VERSION := 1


## {version, rooms: [[x, y, temp], ...]}: по одной клетке и температуре на комнату.
static func to_data(climate: Climate) -> Dictionary:
	var out := []
	var ids := climate.rooms.rooms.keys()
	ids.sort()
	for id in ids:
		var r: Dictionary = climate.rooms.rooms[id]
		if is_nan(r.temp):
			continue
		var cell := _first_cell(r.cells)
		out.append([cell.x, cell.y, r.temp])
	for c in climate.rooms.pending_temps:
		out.append([c.x, c.y, climate.rooms.pending_temps[c]])
	return {version = VERSION, rooms = out}


## Наименьшая клетка (по y, потом x) — не зависит от порядка заливки.
static func _first_cell(cells: Dictionary) -> Vector2i:
	var best := Vector2i(1 << 30, 1 << 30)
	for c in cells:
		if c.y < best.y or (c.y == best.y and c.x < best.x):
			best = c
	return best


## Применяет данные к климату. false — версия новее (климат не трогается).
static func apply(d: Dictionary, climate: Climate) -> bool:
	if ItemsSave.num_or(d.get("version", 0), 0) > VERSION:
		return false
	var list = d.get("rooms")
	if not (list is Array):
		return true
	for e in list:
		if not (e is Array and e.size() == 3):
			continue
		var x = ItemsSave.num(e[0])
		var y = ItemsSave.num(e[1])
		var t = ItemsSave.fnum(e[2], NAN)
		if x == null or y == null or is_nan(t):
			continue
		climate.rooms.pending_temps[Vector2i(x, y)] = clampf(t, -100.0, 100.0)
	return true
