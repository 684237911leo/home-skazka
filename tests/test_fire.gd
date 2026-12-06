extends RefCounted
## Огонь: горение, распространение, тушение, объекты, растения, лимит, урон.


func _world() -> WorldData:
	var w := WorldData.new(64, 32, 1)
	for x in 64:
		w.set_block(Vector2i(x, 20), Blocks.Id.STONE)
	return w


func _fire(w: WorldData, objs: WorldObjects = null, seed: int = 7) -> Fire:
	var f := Fire.new(w, objs if objs != null else WorldObjects.new())
	f.rng.seed = seed
	return f


## Прогнать огонь sec секунд игрового времени.
func _run(f: Fire, sec: float) -> void:
	var steps := int(ceil(sec / FireData.TICK))
	for i in steps:
		f.tick(FireData.TICK)


func _burn_time(id: int) -> float:
	return FireData.block_burn(id).time


func test_tree_burns_to_air() -> String:
	var w := _world()
	var c := Vector2i(10, 19)
	w.set_block(c, Blocks.Id.WOOD)
	var f := _fire(w)
	if not f.ignite(c, &"lava"):
		return "дерево не загорелось"
	if not f.is_burning(c):
		return "клетка не горит"
	_run(f, _burn_time(Blocks.Id.WOOD) + FireData.TICK)
	if w.get_block(c) != Blocks.Id.AIR:
		return "ствол не сгорел: %d" % w.get_block(c)
	if f.is_burning(c) or f.count() != 0:
		return "огонь не погас после сгорания"
	return ""


func test_spreads_to_neighbour_tree_fixed_seed() -> String:
	var w := _world()
	for y in range(15, 20):
		w.set_block(Vector2i(10, y), Blocks.Id.WOOD)
		w.set_block(Vector2i(11, y), Blocks.Id.WOOD)
	var f := _fire(w, null, 42)
	f.ignite(Vector2i(10, 19), &"lava")
	_run(f, 60.0)
	for y in range(15, 20):
		if w.get_block(Vector2i(11, y)) != Blocks.Id.AIR:
			return "соседнее дерево уцелело в (11,%d)" % y
	# Тот же seed — тот же результат.
	var w2 := _world()
	for y in range(15, 20):
		w2.set_block(Vector2i(10, y), Blocks.Id.WOOD)
		w2.set_block(Vector2i(11, y), Blocks.Id.WOOD)
	var a := _fire(w2, null, 42)
	var b_w := _world()
	for y in range(15, 20):
		b_w.set_block(Vector2i(10, y), Blocks.Id.WOOD)
		b_w.set_block(Vector2i(11, y), Blocks.Id.WOOD)
	var b := _fire(b_w, null, 42)
	a.ignite(Vector2i(10, 19), &"lava")
	b.ignite(Vector2i(10, 19), &"lava")
	for i in 12:
		a.tick(FireData.TICK)
		b.tick(FireData.TICK)
		if a.burning.keys() != b.burning.keys():
			return "один seed дал разный пожар на шаге %d" % i
	return ""


func test_stone_does_not_burn() -> String:
	var w := _world()
	var f := _fire(w)
	if f.ignite(Vector2i(10, 20), &"lava"):
		return "камень загорелся"
	if f.ignite(Vector2i(10, 19), &"lava"):
		return "воздух загорелся"
	if f.can_burn(Vector2i(10, 20)):
		return "камень считается горючим"
	return ""


func test_unknown_source_ignored() -> String:
	var w := _world()
	w.set_block(Vector2i(10, 19), Blocks.Id.WOOD)
	var f := _fire(w)
	if f.ignite(Vector2i(10, 19), &"magic_banana"):
		return "неизвестный источник поджёг"
	return ""


func test_torch_next_to_planks_does_not_ignite() -> String:
	var w := _world()
	var planks: int = Blocks.Id.get("PLANKS", -1)
	if planks < 0:
		return ""
	w.set_block(Vector2i(10, 19), planks)
	var f := _fire(w)
	if f.ignite(Vector2i(10, 19), &"torch"):
		return "факел поджёг доски"
	if not FireData.is_flammable_block(planks):
		return "доски должны гореть от других источников"
	if not f.ignite(Vector2i(10, 19), &"flint"):
		return "огниво не подожгло доски"
	return ""


func test_water_extinguishes_and_prevents() -> String:
	var w := _world()
	w.set_block(Vector2i(10, 19), Blocks.Id.WOOD)
	w.set_block(Vector2i(12, 19), Blocks.Id.WOOD)
	var f := _fire(w)
	var wet := {}
	f.has_water = func(c: Vector2i) -> bool: return wet.has(c)
	wet[Vector2i(12, 19)] = true
	if f.ignite(Vector2i(12, 19), &"lava"):
		return "мокрая клетка загорелась"
	f.ignite(Vector2i(10, 19), &"lava")
	wet[Vector2i(10, 19)] = true
	f.tick(FireData.TICK)
	if f.is_burning(Vector2i(10, 19)):
		return "вода не потушила"
	if w.get_block(Vector2i(10, 19)) != Blocks.Id.WOOD:
		return "потушенный ствол исчез"
	return ""


func test_rain_and_watering_can() -> String:
	var w := _world()
	w.set_block(Vector2i(10, 19), Blocks.Id.WOOD)
	var f := _fire(w)
	f.ignite(Vector2i(10, 19), &"lava")
	if not f.extinguish(Vector2i(10, 19)):
		return "лейка не потушила"
	var rain := true
	f.is_raining_at = func(_c: Vector2i) -> bool: return rain
	if f.ignite(Vector2i(10, 19), &"lava"):
		return "под дождём загорелось"
	rain = false
	f.ignite(Vector2i(10, 19), &"lava")
	rain = true
	f.tick(FireData.TICK)
	if f.is_burning(Vector2i(10, 19)):
		return "дождь не потушил"
	return ""


func test_chest_burns_and_drops_items() -> String:
	var w := _world()
	var objs := WorldObjects.new()
	var id := objs.place(w, &"chest", Vector2i(10, 19), Rect2i())
	if id < 0:
		return "сундук не поставился"
	var inv: Inventory = objs.get_obj(id).inv
	inv.add(&"coal", 5)
	inv.add(&"stick", 3)
	var f := _fire(w, objs)
	if not f.ignite(Vector2i(11, 19), &"spell"):
		return "сундук не загорелся"
	_run(f, FireData.object_burn(&"chest").time + 1.0)
	if objs.at(Vector2i(10, 19)) != -1:
		return "сундук не сгорел"
	var drops := f.take_drops()
	var got := {}
	for d in drops:
		got[d.id] = got.get(d.id, 0) + d.count
	if got.get(&"coal", 0) != 5 or got.get(&"stick", 0) != 3:
		return "вещи не выпали: %s" % str(got)
	if got.has(&"chest"):
		return "сам сундук не должен выпадать"
	return ""


func test_furnace_does_not_burn() -> String:
	var w := _world()
	var objs := WorldObjects.new()
	objs.place(w, &"furnace", Vector2i(10, 19), Rect2i())
	objs.place(w, &"anvil", Vector2i(14, 19), Rect2i())
	var f := _fire(w, objs)
	if f.ignite(Vector2i(10, 19), &"lava") or f.ignite(Vector2i(14, 19), &"lava"):
		return "печь или наковальня загорелась"
	return ""


func test_plants_burn_via_callback() -> String:
	var w := _world()
	var plants := {Vector2i(10, 19): true}
	var burned := []
	var f := _fire(w)
	f.plant_at = func(c: Vector2i) -> bool: return plants.has(c)
	f.burn_plant = func(c: Vector2i) -> void:
		plants.erase(c)
		burned.append(c)
	if not f.ignite(Vector2i(10, 19), &"flint"):
		return "посев не загорелся"
	_run(f, FireData.PLANT.time + 0.5)
	if burned != [Vector2i(10, 19)]:
		return "растение не сгорело: %s" % str(burned)
	return ""


func test_limit_defers() -> String:
	var w := WorldData.new(400, 8, 1)
	for x in 400:
		w.set_block(Vector2i(x, 3), Blocks.Id.WOOD)
	var f := _fire(w)
	var ok := 0
	for x in 400:
		if f.ignite(Vector2i(x, 3), &"lava"):
			ok += 1
	if f.count() > FireData.MAX_BURNING:
		return "горит больше лимита: %d" % f.count()
	if f.count() != FireData.MAX_BURNING or f.deferred_count() != 100:
		return "ожидалось %d горит и 100 ждут, а %d и %d" % [FireData.MAX_BURNING, f.count(), f.deferred_count()]
	_run(f, FireData.block_burn(Blocks.Id.WOOD).time + 1.0)
	if f.count() > FireData.MAX_BURNING:
		return "лимит нарушен после тика"
	_run(f, 60.0)
	for x in 400:
		if w.get_block(Vector2i(x, 3)) != Blocks.Id.AIR:
			return "отложенное возгорание пропало в x=%d" % x
	return ""


func test_entities_take_damage() -> String:
	var w := _world()
	w.set_block(Vector2i(10, 19), Blocks.Id.WOOD)
	var f := _fire(w)
	f.entities = func() -> Array:
		return [{id = 1, rect = Rect2i(10, 17, 1, 3)}, {id = 2, rect = Rect2i(30, 17, 1, 3)}]
	var got := []
	f.burning_entities.connect(func(list: Array) -> void: got.append_array(list))
	f.ignite(Vector2i(10, 19), &"lava")
	f.tick(FireData.TICK)
	if got.size() != 1 or got[0].id != 1:
		return "урон не тому: %s" % str(got)
	if not is_equal_approx(got[0].damage, FireData.DAMAGE_PER_SEC * FireData.TICK):
		return "урон за тик %s" % str(got[0].damage)
	return ""


func test_light_and_events() -> String:
	var w := _world()
	w.set_block(Vector2i(10, 19), Blocks.Id.LEAVES)
	var f := _fire(w)
	f.ignite(Vector2i(10, 19), &"lava")
	if f.light_cells() != [Vector2i(10, 19)]:
		return "свет огня: %s" % str(f.light_cells())
	_run(f, FireData.block_burn(Blocks.Id.LEAVES).time + 0.5)
	var kinds := {}
	for e in f.take_events():
		kinds[e.type] = true
	for k in [&"ignite", &"smoke", &"ash", &"burned"]:
		if not kinds.has(k):
			return "нет события %s: %s" % [k, str(kinds.keys())]
	if w.get_block(Vector2i(10, 19)) != Blocks.Id.AIR:
		return "листья не сгорели"
	return ""
