class_name WorldObjects
extends RefCounted
## Сундуки и станки на карте. Объект: {type, origin, level, inv}.
## origin — левая нижняя клетка; объект растёт вправо и вверх.
## inv — Inventory у сундуков, null у станков. Только логика.

var objects := {}  # id -> Dictionary
var _cells := {}  # Vector2i -> id
var _next_id := 1


static func footprint(type: StringName, origin: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var s := Stations.size(type)
	for dx in s.x:
		for dy in s.y:
			out.append(origin + Vector2i(dx, -dy))
	return out


func can_place(w: WorldData, type: StringName, origin: Vector2i, player: Rect2i) -> bool:
	if not Stations.exists(type):
		return false
	for c in footprint(type, origin):
		if not w.in_bounds(c) or w.get_block(c) != Blocks.Id.AIR or _cells.has(c):
			return false
		if player.has_point(c):
			return false
	for dx in Stations.size(type).x:
		var below := origin + Vector2i(dx, 1)
		if not Blocks.is_solid(w.get_block(below)):
			return false
	return true


## id нового объекта или -1.
func place(w: WorldData, type: StringName, origin: Vector2i, player: Rect2i) -> int:
	if not can_place(w, type, origin, player):
		return -1
	return _add(type, origin, 1, null)


## Возвращает объект из сохранения без проверок места. -1, если тип неизвестен.
func restore(type: StringName, origin: Vector2i, level: int, inv: Inventory) -> int:
	if not Stations.exists(type):
		return -1
	return _add(type, origin, clampi(level, 1, Stations.max_level(type)), inv)


func _add(type: StringName, origin: Vector2i, level: int, inv: Inventory) -> int:
	var id := _next_id
	_next_id += 1
	if inv == null and Stations.slots(type) > 0:
		inv = Inventory.new(Stations.slots(type))
	objects[id] = {type = type, origin = origin, level = level, inv = inv}
	for c in footprint(type, origin):
		_cells[c] = id
	return id


func at(c: Vector2i) -> int:
	return _cells.get(c, -1)


func occupies(c: Vector2i) -> bool:
	return _cells.has(c)


func get_obj(id: int) -> Dictionary:
	return objects.get(id, {})


## Забирает объект и возвращает его предмет. Сундук с вещами не забирается ("").
func remove(id: int) -> StringName:
	var obj := get_obj(id)
	if obj.is_empty():
		return &""
	if obj.inv != null and not obj.inv.is_empty():
		return &""
	for c in footprint(obj.type, obj.origin):
		_cells.erase(c)
	objects.erase(id)
	return Stations.item_of(obj.type)


## Хранилища, у которых хоть одна клетка в квадрате радиуса radius вокруг c.
## Порядок — по возрастанию id (стабилен между запусками).
func chests_near(c: Vector2i, radius: int) -> Array[Inventory]:
	var out: Array[Inventory] = []
	var ids := objects.keys()
	ids.sort()
	for id in ids:
		var obj: Dictionary = objects[id]
		if obj.inv == null:
			continue
		for cell in footprint(obj.type, obj.origin):
			if absi(cell.x - c.x) <= radius and absi(cell.y - c.y) <= radius:
				out.append(obj.inv)
				break
	return out
