extends RefCounted
## Мир 30×30: трава на y=20, под ней земля. Небо открыто.


func _world() -> WorldData:
	var w := WorldData.new(30, 30, 1)
	for x in 30:
		w.set_block(Vector2i(x, 20), Blocks.Id.GRASS)
		for y in range(21, 30):
			w.set_block(Vector2i(x, y), Blocks.Id.DIRT)
	return w


func _bp(items: Array) -> Inventory:
	var bp := Inventory.new(Inventory.BACKPACK)
	for it in items:
		bp.add(it[0], it[1])
	return bp


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	return r


## Готовая грядка с пшеницей в клетке (5,19).
func _wheat(w: WorldData, f: Farm) -> Vector2i:
	w.set_block(Vector2i(5, 20), Blocks.Id.FARMLAND)
	var bp := _bp([[&"wheat_seeds", 1]])
	f.plant(w, Vector2i(5, 19), bp, 0)
	return Vector2i(5, 19)


func test_till_needs_hoe() -> String:
	var w := _world()
	var f := Farm.new()
	var bp := _bp([[&"stone", 1], [&"wood_hoe", 1]])
	if f.till(w, Vector2i(3, 20), bp, 0):
		return "вскопали камнем"
	if not f.till(w, Vector2i(3, 20), bp, 1):
		return "мотыга не вскопала"
	if w.get_block(Vector2i(3, 20)) != Blocks.Id.FARMLAND:
		return "не FARMLAND"
	if bp.slots[1].dur != 59:
		return "мотыга не износилась"
	if f.till(w, Vector2i(3, 25), bp, 1) and w.get_block(Vector2i(3, 24)) != Blocks.Id.AIR:
		pass
	return ""


func test_plant_needs_soil() -> String:
	var w := _world()
	var f := Farm.new()
	var bp := _bp([[&"wheat_seeds", 2]])
	if f.plant(w, Vector2i(4, 19), bp, 0):
		return "пшеница на траве"
	w.set_block(Vector2i(4, 20), Blocks.Id.FARMLAND)
	if not f.plant(w, Vector2i(4, 19), bp, 0):
		return "не посадилась на грядку"
	if f.plant(w, Vector2i(4, 19), bp, 0):
		return "вторая в ту же клетку"
	if bp.count_of(&"wheat_seeds") != 1:
		return "семян %d" % bp.count_of(&"wheat_seeds")
	return ""


func test_no_growth_without_water() -> String:
	var w := _world()
	var f := Farm.new()
	var c := _wheat(w, f)
	f.tick(w, 10.0)
	if f.plant_at(c).growth != 0.0:
		return "растёт без полива"
	f.water(c)
	f.tick(w, 10.0)
	if not is_equal_approx(f.plant_at(c).growth, 10.0):
		return "рост %f" % f.plant_at(c).growth
	return ""


func test_water_runs_out() -> String:
	var w := _world()
	var f := Farm.new()
	var c := _wheat(w, f)
	f.water(c)
	f.tick(w, 30.0)
	if not is_equal_approx(f.plant_at(c).growth, Plants.WATER_HOURS):
		return "полив не кончился: %f" % f.plant_at(c).growth
	return ""


func test_no_growth_without_light() -> String:
	var w := _world()
	var f := Farm.new()
	var c := _wheat(w, f)
	w.set_block(Vector2i(5, 10), Blocks.Id.STONE)  # крыша
	f.water(c)
	f.tick(w, 5.0)
	if f.plant_at(c).growth != 0.0:
		return "растёт в темноте"
	f.tick(w, 5.0, [Vector2i(7, 18)])
	if f.plant_at(c).growth <= 0.0:
		return "факел не помог"
	return ""


func test_mushroom_needs_dark() -> String:
	var w := _world()
	var f := Farm.new()
	var bp := _bp([[&"mushroom", 2]])
	if not f.plant(w, Vector2i(8, 19), bp, 0):
		return "гриб не посажен"
	f.tick(w, 5.0)
	if f.plant_at(Vector2i(8, 19)).growth != 0.0:
		return "гриб растёт на свету"
	w.set_block(Vector2i(8, 15), Blocks.Id.STONE)
	f.tick(w, 5.0)
	if f.plant_at(Vector2i(8, 19)).growth != 5.0:
		return "гриб не растёт в темноте без полива"
	return ""


func test_growth_kept_when_dry() -> String:
	var w := _world()
	var f := Farm.new()
	var c := _wheat(w, f)
	f.water(c)
	f.tick(w, 10.0)
	f.tick(w, 100.0)  # полив кончился на 24-м часу
	var g: float = f.plant_at(c).growth
	f.tick(w, 50.0)
	if f.plant_at(c).growth != g or g <= 0.0:
		return "прогресс изменился без воды"
	return ""


func test_fertilizer_speeds_and_adds() -> String:
	var w := _world()
	var f := Farm.new()
	var c := _wheat(w, f)
	var bp := _bp([[&"compost", 2]])
	if not f.fertilize(c, bp, 0):
		return "удобрение не легло"
	if f.fertilize(c, bp, 0):
		return "удобрили дважды"
	f.water(c)
	f.tick(w, 10.0)
	if not is_equal_approx(f.plant_at(c).growth, 10.0 * Plants.FERTILIZER_GROWTH):
		return "рост %f" % f.plant_at(c).growth
	f.plant_at(c).growth = 48.0
	var r := f.harvest(c, Inventory.new(Inventory.BACKPACK))
	if r.items.get(&"wheat", 0) != 1 + Plants.FERTILIZER_BONUS:
		return "урожай %s" % str(r.items)
	return ""


func test_farmer_perk_growth() -> String:
	var w := _world()
	var f := Farm.new()
	var c := _wheat(w, f)
	var s := Skills.new()
	while s.level(&"farming") < 10:
		s.add_xp(&"farming", SkillsData.xp_to_next(s.level(&"farming")))
	s.choose(&"farming", 10, &"farm_growth")
	f.water(c)
	f.tick(w, 10.0, [], s)
	if not f.plant_at(c).growth > 10.0 * 1.3:
		return "рост %f" % f.plant_at(c).growth
	return ""


func test_harvest_unripe_refused() -> String:
	var w := _world()
	var f := Farm.new()
	var c := _wheat(w, f)
	var bp := Inventory.new(Inventory.BACKPACK)
	if f.harvest(c, bp).ok:
		return "собрали незрелое"
	f.plant_at(c).growth = 48.0
	var s := Skills.new()
	var r := f.harvest(c, bp, s, _rng())
	if not r.ok or bp.count_of(&"wheat") < 1 or bp.count_of(&"wheat_seeds") < 1:
		return "сбор %s" % str(r)
	if not f.plant_at(c).is_empty():
		return "однолетнее осталось"
	if s.xp[&"farming"] != 2:
		return "опыт фермера %d" % s.xp[&"farming"]
	return ""


func test_full_backpack_keeps_plant() -> String:
	var w := _world()
	var f := Farm.new()
	var c := _wheat(w, f)
	f.plant_at(c).growth = 48.0
	var bp := Inventory.new(1)
	bp.add(&"stone", 99)
	if f.harvest(c, bp).ok or f.plant_at(c).is_empty():
		return "урожай пропал без места"
	return ""


func test_perennial_regrows() -> String:
	var w := _world()
	var f := Farm.new()
	var bp := _bp([[&"berries", 1]])
	var c := Vector2i(10, 19)
	f.plant(w, c, bp, 0)
	f.plant_at(c).growth = 72.0
	if not f.harvest(c, bp).ok:
		return "куст не собрался"
	if f.plant_at(c).is_empty() or Farm.is_mature(f.plant_at(c)):
		return "куст пропал или сразу созрел"
	f.water(c)
	f.tick(w, 24.0)
	if not Farm.is_mature(f.plant_at(c)):
		return "ягоды не выросли за 24 часа"
	return ""


func test_tree_grows_into_blocks() -> String:
	var w := _world()
	var f := Farm.new()
	var bp := _bp([[&"oak_sapling", 1]])
	var c := Vector2i(15, 19)
	if not f.plant(w, c, bp, 0):
		return "саженец не посажен"
	f.tick(w, 100.0)
	for i in 5:
		if w.get_block(c + Vector2i(0, -i)) != Blocks.Id.WOOD:
			return "ствол на высоте %d" % i
	if w.get_block(c + Vector2i(-2, -4)) != Blocks.Id.LEAVES:
		return "нет кроны"
	if not f.plant_at(c).is_empty():
		return "дуб остался растением"
	return ""


func test_apple_tree_fruits() -> String:
	var w := _world()
	var f := Farm.new()
	var bp := _bp([[&"apple_sapling", 1]])
	var c := Vector2i(15, 19)
	f.plant(w, c, bp, 0)
	f.tick(w, 96.0)
	if not f.plant_at(c).grown or Farm.is_mature(f.plant_at(c)):
		return "яблоня не выросла или сразу с яблоками"
	f.tick(w, 48.0)
	var r := f.harvest(c, bp)
	if not r.ok or bp.count_of(&"apple") < 2:
		return "яблок нет %s" % str(r)
	return ""


func test_tree_waits_for_space() -> String:
	var w := _world()
	var f := Farm.new()
	var bp := _bp([[&"pine_sapling", 1]])
	var c := Vector2i(15, 19)
	f.plant(w, c, bp, 0)
	w.set_block(Vector2i(15, 14), Blocks.Id.PLANKS)  # потолок мешает
	w.set_block(Vector2i(15, 2), Blocks.Id.AIR)
	f.tick(w, 200.0, [Vector2i(15, 18)])
	if w.get_block(c) != Blocks.Id.AIR or not Farm.is_mature(f.plant_at(c)):
		return "дерево выросло сквозь потолок"
	w.set_block(Vector2i(15, 14), Blocks.Id.AIR)
	f.tick(w, 1.0)
	if w.get_block(c) != Blocks.Id.WOOD:
		return "не выросло, когда место освободилось"
	return ""


func test_soil_dug_removes_plant() -> String:
	var w := _world()
	var f := Farm.new()
	var c := _wheat(w, f)
	w.set_block(c + Vector2i.DOWN, Blocks.Id.AIR)
	var removed := f.on_block_changed(w, c + Vector2i.DOWN)
	if removed != [&"wheat"] or not f.plant_at(c).is_empty():
		return "растение висит в воздухе"
	return ""


func test_flora_deterministic() -> String:
	var w := WorldGenerator.generate(4242)
	var a := Farm.new()
	var b := Farm.new()
	Flora.populate(w, a, 4242)
	Flora.populate(w, b, 4242)
	if a.plants.size() != b.plants.size() or a.plants.keys() != b.plants.keys():
		return "разные растения по одному коду"
	var bush := 0
	var mush := 0
	for c in a.plants:
		var p: Dictionary = a.plants[c]
		if p.type == &"berry_bush":
			bush += 1
		if p.type == &"mushroom":
			mush += 1
		if c.x >= Plants.WILD_SKIP_X.x and c.x <= Plants.WILD_SKIP_X.y and c.y < 130:
			return "растение на площадке портала"
	if bush == 0 or mush == 0:
		return "кустов %d грибов %d" % [bush, mush]
	return ""


func test_all_plant_items_exist() -> String:
	for t in Plants.DATA:
		var d: Dictionary = Plants.DATA[t]
		if not Items.exists(d.seed):
			return "%s: семя %s" % [t, d.seed]
		for y in d.crop:
			if not Items.exists(y[0]):
				return "%s: урожай %s" % [t, y[0]]
	return ""
