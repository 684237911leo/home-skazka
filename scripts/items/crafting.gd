class_name Crafting
extends RefCounted
## Крафт и улучшение станков. Ресурсы берутся сначала из рюкзака, потом из
## сундуков рядом со станком. Ничего не тратится, если результат не влезет.


## Откуда брать ресурсы. station_id -1 — крафт руками, только рюкзак.
static func sources(backpack: Inventory, objects: WorldObjects, station_id: int) -> Array[Inventory]:
	var out: Array[Inventory] = [backpack]
	if station_id == -1 or objects == null:
		return out
	var st := objects.get_obj(station_id)
	if st.is_empty():
		return out
	out.append_array(objects.chests_near_area(objects.rect_of(station_id), Stations.CHEST_RADIUS))
	return out


static func has_all(inputs: Dictionary, srcs: Array[Inventory]) -> bool:
	for item in inputs:
		var have := 0
		for inv in srcs:
			have += inv.count_of(item)
		if have < inputs[item]:
			return false
	return true


## Снимает входы по порядку источников. Вызывать только после has_all.
static func take_all(inputs: Dictionary, srcs: Array[Inventory]) -> void:
	for item in inputs:
		var left: int = inputs[item]
		for inv in srcs:
			var n := mini(inv.count_of(item), left)
			if n > 0:
				inv.remove(item, n)
				left -= n
			if left == 0:
				break


## Подходит ли станок рецепту (тип и уровень). station_id -1 — руки.
static func station_ok(recipe: Dictionary, objects: WorldObjects, station_id: int) -> bool:
	if recipe.station == &"":
		return true
	if station_id == -1 or objects == null:
		return false
	var st := objects.get_obj(station_id)
	return not st.is_empty() and st.type == recipe.station and st.level >= recipe.level


static func can_craft(recipe_id: StringName, backpack: Inventory, objects: WorldObjects = null, station_id: int = -1) -> bool:
	var r := Recipes.find(recipe_id)
	if r.is_empty() or not station_ok(r, objects, station_id):
		return false
	if not has_all(r.inputs, sources(backpack, objects, station_id)):
		return false
	return _fits_after(r, backpack)


## Влезет ли результат в рюкзак после снятия входов из рюкзака.
static func _fits_after(r: Dictionary, backpack: Inventory) -> bool:
	var trial := Inventory.new(backpack.size())
	for i in backpack.size():
		var s = backpack.slots[i]
		trial.slots[i] = null if s == null else s.duplicate()
	take_all(r.inputs, [trial] as Array[Inventory])
	return trial.can_add(r.output, r.count)


## skills и rng (необязательны): опыт за крафт на станке и шанс вернуть
## единицу самого большого входа (кузнец на печи и наковальне, повар на очаге).
static func craft(recipe_id: StringName, backpack: Inventory, objects: WorldObjects = null, station_id: int = -1, skills: Skills = null, rng: RandomNumberGenerator = null) -> bool:
	if not can_craft(recipe_id, backpack, objects, station_id):
		return false
	var r := Recipes.find(recipe_id)
	take_all(r.inputs, sources(backpack, objects, station_id))
	backpack.add(r.output, r.count)
	if skills != null and r.station != &"":
		skills.act(Stations.xp_action(r.station))
		var save := Stations.save_stat(r.station)
		if save != &"" and skills.roll(save, rng):
			backpack.add(_largest_input(r.inputs), 1)
	return true


static func _largest_input(inputs: Dictionary) -> StringName:
	var best: StringName = &""
	for item in inputs:
		if best == &"" or inputs[item] > inputs[best]:
			best = item
	return best


## Поднимает уровень станка на 1, тратя цену из рюкзака и сундуков рядом.
static func upgrade(station_id: int, backpack: Inventory, objects: WorldObjects) -> bool:
	var st := objects.get_obj(station_id)
	if st.is_empty():
		return false
	var cost := Stations.upgrade_cost(st.type, st.level + 1)
	if cost.is_empty():
		return false
	var srcs := sources(backpack, objects, station_id)
	if not has_all(cost, srcs):
		return false
	take_all(cost, srcs)
	st.level += 1
	return true
