class_name ItemsSave
extends RefCounted
## Рюкзак и объекты на карте в простые данные (строки, числа, массивы) и обратно.
## Предметы записаны строковым id: неизвестные при загрузке пропускаются.
## Сам файл пишет WorldSave (задача 7 плана 1.2).

const VERSION := 1


static func inv_to_data(inv: Inventory) -> Array:
	var out := []
	for s in inv.slots:
		out.append(null if s == null else [String(s.id), s.count, s.dur])
	return out


static func inv_from_data(arr: Variant, size: int) -> Inventory:
	var inv := Inventory.new(size)
	if not arr is Array:
		return inv
	for i in mini(arr.size(), size):
		var s = arr[i]
		if not (s is Array and s.size() == 3):
			continue
		var id := StringName(str(s[0]))
		var count := clampi(int(s[1]), 0, Items.max_stack(id))
		if not Items.exists(id) or count <= 0:
			continue
		inv.slots[i] = Inventory.make_stack(id, count, int(s[2]))
	return inv


static func to_data(backpack: Inventory, objects: WorldObjects) -> Dictionary:
	var objs := []
	var ids := objects.objects.keys()
	ids.sort()
	for id in ids:
		var o: Dictionary = objects.objects[id]
		objs.append({
			type = String(o.type), x = o.origin.x, y = o.origin.y, level = o.level,
			inv = null if o.inv == null else inv_to_data(o.inv),
		})
	return {version = VERSION, backpack = inv_to_data(backpack), objects = objs}


## {backpack, objects}. Пустые данные — пустой рюкзак и карта без объектов.
## Данные новее этой версии игры — {} (их нельзя открывать и перезаписывать).
static func from_data(d: Dictionary) -> Dictionary:
	var objects := WorldObjects.new()
	if d.is_empty():
		return {backpack = Inventory.new(Inventory.BACKPACK), objects = objects}
	if int(d.get("version", 0)) > VERSION:
		return {}
	var backpack := inv_from_data(d.get("backpack"), Inventory.BACKPACK)
	var objs = d.get("objects", [])
	if objs is Array:
		for o in objs:
			if not o is Dictionary:
				continue
			var type := StringName(str(o.get("type", "")))
			var slots := Stations.slots(type)
			var inv: Inventory = inv_from_data(o.get("inv"), slots) if slots > 0 else null
			var origin := Vector2i(int(o.get("x", 0)), int(o.get("y", 0)))
			objects.restore(type, origin, int(o.get("level", 1)), inv)
	return {backpack = backpack, objects = objects}
