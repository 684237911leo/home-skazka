class_name Rooms
extends RefCounted
## Комнаты — замкнутые области воздуха, окружённые сплошными блоками и закрытыми
## дверями, площадью ClimateData.ROOM_MIN_AREA..ROOM_MAX_AREA. Ищутся заливкой
## по запросу, хранятся в кэше и пересчитываются только после смены блока рядом
## (notify_block_changed). У каждой комнаты своя температура с инерцией. Только логика.
##
## Комната: {id, cells: Dictionary (Vector2i -> true), area, bounds: Rect2i,
## anchor — верхняя левая клетка (по ней берётся уличная температура), temp}.

var world: WorldData
## Провайдер дверей: func(c: Vector2i) -> bool, true — в клетке закрытая дверь.
var is_door_closed: Callable

var rooms := {}  # id -> комната
var _cell_room := {}  # Vector2i -> id
## Известные «не комнаты»: [{bounds: Rect2i, cells: Dictionary}], сбрасываются при смене рядом.
var _open := []
var _open_cell := {}  # Vector2i -> запись из _open
## Остывающие разрушенные комнаты: [{cells, offset, hours_left}]; offset — на сколько
## теплее улицы была комната в момент разрушения.
var leaks := []
## Температуры из сохранения: Vector2i -> temp. Берутся, когда комната с этой клеткой найдена.
var pending_temps := {}
var _next_id := 1


func _init(p_world: WorldData = null, p_is_door_closed: Callable = Callable()) -> void:
	world = p_world
	is_door_closed = p_is_door_closed


## Не пропускает воздух: сплошной блок, закрытая дверь или край мира.
func is_wall(c: Vector2i) -> bool:
	if world == null or not world.in_bounds(c):
		return true
	if Blocks.is_solid(world.get_block(c)):
		return true
	return is_door_closed.is_valid() and is_door_closed.call(c)


## id комнаты в клетке c или -1. Ищет и кэширует.
func room_id_at(c: Vector2i) -> int:
	if _cell_room.has(c):
		return _cell_room[c]
	if _open_cell.has(c) or is_wall(c):
		return -1
	return _flood(c)


## Комната в клетке c или {}.
func room_at(c: Vector2i) -> Dictionary:
	return rooms.get(room_id_at(c), {})


func _flood(start: Vector2i) -> int:
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var i := 0
	var open := false
	var join: Variant = null  # запись «не комнаты», в которую упёрлась заливка
	var lo := start
	var hi := start
	while i < queue.size():
		var c := queue[i]
		i += 1
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if seen.has(n):
				continue
			if not world.in_bounds(n):
				open = true  # воздух выходит за край мира — это улица
				continue
			if is_wall(n):
				continue
			if _open_cell.has(n):
				open = true
				join = _open_cell[n]
				break
			seen[n] = true
			queue.append(n)
		if open or seen.size() > ClimateData.ROOM_MAX_AREA:
			open = true
			break
	var bounds := Rect2i(lo, hi - lo + Vector2i.ONE)
	if open or seen.size() < ClimateData.ROOM_MIN_AREA:
		# Упёрлись в известную улицу — дописываем к ней: она сбросится целиком,
		# если поменяется что-то рядом с любой её частью.
		var rec: Dictionary = join if join != null else {bounds = bounds, cells = {}}
		if join != null:
			rec.bounds = rec.bounds.merge(bounds)
		else:
			_open.append(rec)
		for c in seen:
			rec.cells[c] = true
			_open_cell[c] = rec
		return -1
	var id := _next_id
	_next_id += 1
	var anchor := start
	for c in seen:
		if c.y < anchor.y or (c.y == anchor.y and c.x < anchor.x):
			anchor = c
	var room := {id = id, cells = seen, area = seen.size(), bounds = bounds, anchor = anchor, temp = NAN}
	rooms[id] = room
	for c in seen:
		_cell_room[c] = id
	_init_temp(room)
	return id


## Начальная температура: из сохранения или из остывающей прошлой комнаты; иначе NAN —
## Climate поставит уличную при первом tick.
func _init_temp(room: Dictionary) -> void:
	for c in pending_temps:
		if room.cells.has(c):
			room.temp = pending_temps[c]
			pending_temps.erase(c)
			return
	for l in leaks:
		for c in room.cells:
			if l.cells.has(c):
				room.temp_offset_from_leak = l.offset * l.hours_left / ClimateData.LEAK_HOURS
				return


## Вызывать после любой смены блока или двери в клетке c.
## Комнаты и «не комнаты», которых касается c (или соседи c), сбрасываются.
func notify_block_changed(c: Vector2i) -> void:
	for id in rooms.keys():
		var r: Dictionary = rooms[id]
		if r.bounds.grow(1).has_point(c):
			_break(id)
	var keep := []
	for o in _open:
		if o.bounds.grow(1).has_point(c):
			for cell in o.cells:
				_open_cell.erase(cell)
		else:
			keep.append(o)
	_open = keep


## outside — улица для этой комнаты (Climate передаёт), чтобы запомнить, сколько тепла уходит.
func _break(id: int) -> void:
	var r: Dictionary = rooms[id]
	for c in r.cells:
		_cell_room.erase(c)
	rooms.erase(id)
	if not is_nan(r.temp) and r.has(&"outside"):
		var off: float = r.temp - r.outside
		if absf(off) > 0.01:
			leaks.append({cells = r.cells, offset = off, hours_left = ClimateData.LEAK_HOURS})


## Добавка остывающего тепла в клетке c (0, если нет).
func leak_offset(c: Vector2i) -> float:
	var best := 0.0
	for l in leaks:
		if l.cells.has(c):
			var v: float = l.offset * l.hours_left / ClimateData.LEAK_HOURS
			if absf(v) > absf(best):
				best = v
	return best


## Сколько тепла дают источники в комнате (сумма мощностей). sources — [[cell, power], ...].
static func heat_in(room: Dictionary, sources: Array) -> float:
	var sum := 0.0
	for s in sources:
		if room.cells.has(s[0]):
			sum += s[1]
	return sum


## Цель для температуры комнаты: улица + укрытие + источники / площадь, не выше предела.
static func target_temp(outside: float, heat: float, area: int) -> float:
	var t := outside + ClimateData.ROOM_SHELTER + heat / maxf(1.0, area)
	return minf(t, maxf(outside, ClimateData.ROOM_MAX_TEMP))


## Сдвиг комнат к цели и остывание разрушенных. outside_at — func(c: Vector2i) -> float.
func tick(hours: float, outside_at: Callable, sources: Array) -> void:
	for id in rooms:
		var r: Dictionary = rooms[id]
		var out: float = outside_at.call(r.anchor)
		r.outside = out
		if is_nan(r.temp):
			r.temp = out + r.get(&"temp_offset_from_leak", 0.0)
			r.erase(&"temp_offset_from_leak")
		if hours <= 0.0:
			continue
		var target := target_temp(out, heat_in(r, sources), r.area)
		r.temp += (target - r.temp) * (1.0 - exp(-hours / ClimateData.ROOM_TAU))
	if hours <= 0.0:
		return
	var keep := []
	for l in leaks:
		l.hours_left -= hours
		if l.hours_left > 0.0:
			keep.append(l)
	leaks = keep
