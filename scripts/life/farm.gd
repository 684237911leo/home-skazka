class_name Farm
extends RefCounted
## Растения на карте. Растение стоит в клетке воздуха над почвой (у выросшего
## дерева — в клетке нижнего блока ствола). Запись: {type, growth, water, fert, wild, grown}.
## growth — накопленные часы роста; зрелое, когда growth >= hours. Только логика.

var plants := {}  # Vector2i -> Dictionary


func plant_at(c: Vector2i) -> Dictionary:
	return plants.get(c, {})


static func is_mature(p: Dictionary) -> bool:
	return not p.is_empty() and p.growth >= Plants.get_data(p.type).hours


## Стадия для спрайта: 0..stages-1.
static func stage(p: Dictionary) -> int:
	var d := Plants.get_data(p.type)
	if is_mature(p):
		return d.stages - 1
	return mini(d.stages - 2, int(p.growth / d.hours * (d.stages - 1)))


static func _wear(bp: Inventory, slot: int) -> void:
	Tools.wear(bp, slot)


## Вскопать мотыгой: GRASS или DIRT становится FARMLAND. c — клетка почвы.
func till(w: WorldData, c: Vector2i, bp: Inventory, slot: int, skills: Skills = null) -> bool:
	var s = bp.get_slot(slot)
	if s == null or Items.tool_type(s.id) != &"hoe":
		return false
	var b := w.get_block(c)
	if b != Blocks.Id.GRASS and b != Blocks.Id.DIRT:
		return false
	if plants.has(c + Vector2i.UP):
		return false
	w.set_block(c, Blocks.Id.FARMLAND)
	_wear(bp, slot)
	if skills != null:
		skills.act(&"till")
	return true


## Посадить семя из слота в клетку воздуха c над подходящей почвой.
func plant(w: WorldData, c: Vector2i, bp: Inventory, slot: int, skills: Skills = null) -> bool:
	var s = bp.get_slot(slot)
	if s == null:
		return false
	var type := Plants.by_seed(s.id)
	if type == &"" or plants.has(c) or w.get_block(c) != Blocks.Id.AIR or not w.in_bounds(c):
		return false
	if not w.get_block(c + Vector2i.DOWN) in Plants.get_data(type).soil:
		return false
	_take_one(bp, slot)
	plants[c] = {type = type, growth = 0.0, water = 0.0, fert = false, wild = false, grown = false}
	if skills != null:
		skills.act(&"plant")
	return true


static func _take_one(bp: Inventory, slot: int) -> void:
	bp.slots[slot].count -= 1
	if bp.slots[slot].count <= 0:
		bp.slots[slot] = null


## Полить (лейка не кончается). false — нечего или не нужно поливать.
func water(c: Vector2i) -> bool:
	var p := plant_at(c)
	if p.is_empty() or not Plants.get_data(p.type).water or p.wild:
		return false
	p.water = Plants.WATER_HOURS
	return true


func fertilize(c: Vector2i, bp: Inventory, slot: int) -> bool:
	var p := plant_at(c)
	var s = bp.get_slot(slot)
	if p.is_empty() or p.fert or s == null or s.id != &"compost" or is_mature(p):
		return false
	_take_one(bp, slot)
	p.fert = true
	return true


## Рост за hours часов. lights — клетки факелов; clock — для дня и ночи (1.4);
## climate (Climate, этап 4) — зимой снаружи не растёт, в тёплой комнате растёт.
func tick(w: WorldData, hours: float, lights: Array = [], skills: Skills = null, clock: Variant = null, climate: Variant = null) -> void:
	var speed := skills.stat(&"growth_speed") if skills != null else 1.0
	for c in plants.keys():
		var p: Dictionary = plants[c]
		var d := Plants.get_data(p.type)
		if is_mature(p):
			if d.has(&"tree") and not p.grown:
				_try_grow_tree(w, c, p)
			continue
		if climate != null and not climate.can_grow(c):
			continue
		var lit := Light.is_lit(w, c, lights, clock)
		if (d.light == &"sky") != lit:
			continue
		var h := hours
		if d.water and not p.wild:
			h = minf(hours, p.water)
			p.water = maxf(0.0, p.water - hours)
		if h <= 0.0:
			continue
		var mult := speed * (Plants.FERTILIZER_GROWTH if p.fert else 1.0)
		p.growth = minf(d.hours, p.growth + h * mult)
		if is_mature(p) and d.has(&"tree") and not p.grown:
			_try_grow_tree(w, c, p)


## Ставит ствол и крону, если хватает места. Иначе ждёт.
func _try_grow_tree(w: WorldData, c: Vector2i, p: Dictionary) -> void:
	var t: Dictionary = Plants.get_data(p.type).tree
	var top := c + Vector2i(0, -(t.trunk - 1))
	var trunk: Array[Vector2i] = []
	for i in t.trunk:
		var cell := c + Vector2i(0, -i)
		if not w.in_bounds(cell) or w.get_block(cell) != Blocks.Id.AIR:
			return
		trunk.append(cell)
	var crown: Array[Vector2i] = []
	for dx in range(-t.crown, t.crown + 1):
		for dy in range(-t.crown - 1, 1):
			var cell := top + Vector2i(dx, dy)
			if cell in trunk:
				continue
			var b := w.get_block(cell)
			if not w.in_bounds(cell) or (b != Blocks.Id.AIR and b != Blocks.Id.LEAVES) or plants.has(cell):
				return
			crown.append(cell)
	for cell in trunk:
		w.set_block(cell, Blocks.Id.WOOD)
	for cell in crown:
		w.set_block(cell, Blocks.Id.LEAVES)
	p.grown = true
	var d := Plants.get_data(p.type)
	if d.regrow > 0.0:
		p.growth = d.hours - d.regrow  # плоды появятся через regrow часов
	else:
		plants.erase(c)  # обычное дерево дальше живёт как блоки


## Собрать урожай. {ok, items}. Ничего не меняется, если урожай не влез.
func harvest(c: Vector2i, bp: Inventory, skills: Skills = null, rng: RandomNumberGenerator = null) -> Dictionary:
	var p := plant_at(c)
	var res := {ok = false, items = {}}
	if not is_mature(p):
		return res
	var d := Plants.get_data(p.type)
	if d.crop.is_empty() or (d.has(&"tree") and not p.grown):
		return res
	var items := {}
	var bonus := int(skills.stat(&"harvest_bonus")) if skills != null else 0
	if p.fert:
		bonus += Plants.FERTILIZER_BONUS
	for i in d.crop.size():
		var y: Array = d.crop[i]
		var n: int = y[1] if rng == null else rng.randi_range(y[1], y[2])
		if i == 0:
			n += bonus
		items[y[0]] = items.get(y[0], 0) + n
	var trial := Inventory.new(bp.size())
	for i in bp.size():
		trial.slots[i] = null if bp.slots[i] == null else bp.slots[i].duplicate()
	for item in items:
		if trial.add(item, items[item]) > 0:
			return res
	for item in items:
		bp.add(item, items[item])
	if d.regrow > 0.0:
		p.growth = d.hours - d.regrow
		p.fert = false
	else:
		plants.erase(c)
	if skills != null:
		skills.act(&"harvest")
	res.ok = true
	res.items = items
	return res


## Вызывать после любой смены блока в клетке c. Убирает растения, которым
## теперь негде стоять. Возвращает типы убранных растений.
func on_block_changed(w: WorldData, c: Vector2i) -> Array:
	var removed := []
	for cell in [c, c + Vector2i.UP]:
		var p := plant_at(cell)
		if p.is_empty():
			continue
		var ok: bool
		if p.grown:
			ok = w.get_block(cell) == Blocks.Id.WOOD
		else:
			ok = w.get_block(cell) == Blocks.Id.AIR and w.get_block(cell + Vector2i.DOWN) in Plants.get_data(p.type).soil
		if not ok:
			plants.erase(cell)
			removed.append(p.type)
	return removed


## Добавить готовое растение (дикое или из сохранения) без проверок.
func restore(c: Vector2i, p: Dictionary) -> void:
	plants[c] = p
