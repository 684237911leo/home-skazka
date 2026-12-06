class_name FireSave
extends RefCounted
## Огонь в простые данные и обратно. Старые сохранения (без раздела огня)
## и сохранения новее этой версии открываются без огня.

const VERSION := 1


static func to_data(f: Fire) -> Dictionary:
	var cells := []
	for c in f.burning:
		var b: Dictionary = f.burning[c]
		cells.append([c.x, c.y, b.t, b.power])
	var wait := []
	for c in f.deferred:
		wait.append([c.x, c.y, f.deferred[c]])
	return {version = VERSION, cells = cells, deferred = wait}


static func _entry(a: Variant, n: int) -> Array:
	if not (a is Array) or a.size() < n:
		return []
	var out := []
	for i in n:
		if typeof(a[i]) not in [TYPE_INT, TYPE_FLOAT] or is_nan(float(a[i])):
			return []
		out.append(a[i])
	return out


## Восстанавливает огонь в f (поверх пустого). false — версия новее, огонь пуст.
## Клетки, которые уже не горючи, пропускаются.
static func from_data(d: Variant, f: Fire) -> bool:
	f.burning.clear()
	f.deferred.clear()
	if not (d is Dictionary):
		return true
	if ItemsSave.num_or(d.get("version", 0), 0) > VERSION:
		return false
	var cells = d.get("cells")
	if cells is Array:
		for a in cells:
			var e := _entry(a, 4)
			if e.is_empty():
				continue
			var c := Vector2i(int(e[0]), int(e[1]))
			var t := clampf(float(e[2]), 0.0, 1000.0)
			if t <= 0.0 or not f.ignite_restored(c, clampf(float(e[3]), 0.1, 10.0)):
				continue
			f.burning[f.key_of(c)].t = t
	var wait = d.get("deferred")
	if wait is Array:
		for a in wait:
			var e := _entry(a, 3)
			if not e.is_empty():
				f.ignite_restored(Vector2i(int(e[0]), int(e[1])), clampf(float(e[2]), 0.1, 10.0))
	return true
