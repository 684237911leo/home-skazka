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


## Число из сохранения: int, float или строка-число. null — не число.
## Огромные значения ограничиваются, чтобы int() не переполнился.
static func num(x: Variant) -> Variant:
	var f: float
	match typeof(x):
		TYPE_INT, TYPE_FLOAT:
			f = float(x)
		TYPE_STRING, TYPE_STRING_NAME:
			if not String(x).is_valid_float():
				return null
			f = String(x).to_float()
		_:
			return null
	if is_nan(f):
		return null
	return int(clampf(f, -MAX_NUMBER, MAX_NUMBER))


## Число или default, если в данных не число.
static func num_or(x: Variant, default: Variant) -> Variant:
	var n = num(x)
	return default if n == null else n


## Дробное число из сохранения или default.
static func fnum(x: Variant, default: float) -> float:
	if typeof(x) in [TYPE_INT, TYPE_FLOAT] and not is_nan(float(x)):
		return clampf(float(x), -MAX_NUMBER, MAX_NUMBER)
	return default


## true только для настоящего true в данных.
static func flag(x: Variant) -> bool:
	return typeof(x) == TYPE_BOOL and x


## Предел чисел при загрузке (больше в игре не бывает).
const MAX_NUMBER := 1.0e9


## Рюкзак или сундук из данных. Плохие слоты пропускаются. Стопки больше нормы
## и слоты сверх размера не теряются: излишек раскладывается по свободным слотам.
## Что не влезло совсем, считается в lost (если передан словарь).
static func inv_from_data(arr: Variant, size: int, lost: Dictionary = {}) -> Inventory:
	var inv := Inventory.new(size)
	if not arr is Array:
		return inv
	var extra := []  # [id, count, dur]
	for i in arr.size():
		var s = arr[i]
		if not (s is Array and s.size() == 3) or typeof(s[0]) not in [TYPE_STRING, TYPE_STRING_NAME]:
			continue
		var id := StringName(s[0])
		var count = num(s[1])
		var dur = num(s[2])
		if not Items.exists(id) or count == null or count <= 0:
			continue
		if dur == null:
			dur = -1
		if Items.max_durability(id) > 0 and dur <= 0:
			continue  # сломанная вещь не возвращается новой
		var cap := Items.max_stack(id)
		var here: int = mini(count, cap)
		if i < size:
			inv.slots[i] = Inventory.make_stack(id, here, dur)
		else:
			here = 0
		if count > cap * size:
			# Больше, чем влезет во весь инвентарь, — испорченное число: не раскладываем.
			lost[id] = lost.get(id, 0) + count - here
		elif count > here:
			extra.append([id, count - here, dur])
	# Излишек — сначала в такие же стопки, потом в пустые слоты с конца, чтобы не сдвигать панель быстрого доступа.
	for e in extra:
		var left: int = e[1]
		var cap := Items.max_stack(e[0])
		if cap > 1:
			for st in inv.slots:
				if left > 0 and st != null and st.id == e[0] and st.count < cap:
					var n := mini(cap - st.count, left)
					st.count += n
					left -= n
		for i in range(size - 1, -1, -1):
			if left == 0:
				break
			if inv.slots[i] == null:
				var n := mini(cap, left)
				inv.slots[i] = Inventory.make_stack(e[0], n, e[2])
				left -= n
		if left > 0:
			lost[e[0]] = lost.get(e[0], 0) + left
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


## {backpack, objects, lost}. lost — {предмет: штук}, что не влезло при загрузке.
## Пустые данные — пустой рюкзак и карта без объектов.
## Данные новее этой версии игры — {} (их нельзя открывать и перезаписывать).
static func from_data(d: Dictionary) -> Dictionary:
	var objects := WorldObjects.new()
	if d.is_empty():
		return {backpack = Inventory.new(Inventory.BACKPACK), objects = objects}
	var ver = num(d.get("version", 0))
	if ver != null and ver > VERSION:
		return {}
	var lost := {}
	var backpack := inv_from_data(d.get("backpack"), Inventory.BACKPACK, lost)
	var objs = d.get("objects", [])
	if objs is Array:
		for o in objs:
			if not o is Dictionary or typeof(o.get("type")) not in [TYPE_STRING, TYPE_STRING_NAME]:
				continue
			var type := StringName(o.type)
			var x = num(o.get("x"))
			var y = num(o.get("y"))
			if not Stations.exists(type) or x == null or y == null:
				continue
			var level = num(o.get("level", 1))
			var slots := Stations.slots(type)
			var inv: Inventory = inv_from_data(o.get("inv"), slots, lost) if slots > 0 else null
			objects.restore(type, Vector2i(x, y), level if level != null else 1, inv)
	return {backpack = backpack, objects = objects, lost = lost}
