extends RefCounted

const FAR := Rect2i(0, 0, 1, 1)


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	return r


func test_eat_raises_food() -> String:
	var v := Vitals.new()
	v.food = 50.0
	if not v.eat(&"bread"):
		return "хлеб не съелся"
	if not is_equal_approx(v.food, 50.0 + Foods.food(&"bread")):
		return "еда %f" % v.food
	if v.eat(&"stone"):
		return "съели камень"
	return ""


func test_full_refuses() -> String:
	var v := Vitals.new()
	if v.eat(&"apple"):
		return "сытый ест"
	v.food = 95.0
	v.eat(&"pumpkin_pie")
	if v.food != Needs.MAX:
		return "сытость выше максимума"
	return ""


func test_cook_skill_more_food() -> String:
	var s := Skills.new()
	while s.level(&"cooking") < 10:
		s.add_xp(&"cooking", SkillsData.xp_to_next(s.level(&"cooking")))
	s.choose(&"cooking", 10, &"cook_filling")
	var a := Vitals.new()
	var b := Vitals.new()
	a.food = 10.0
	b.food = 10.0
	a.eat(&"bread")
	b.eat(&"bread", s)
	if not (b.food - 10.0) > (a.food - 10.0) * 1.3:
		return "повар 10 ур. с перком: %f против %f" % [b.food, a.food]
	return ""


func test_warm_dish_sets_warm() -> String:
	var v := Vitals.new()
	v.food = 10.0
	v.eat(&"mushroom_soup")
	if v.warm_hours != Needs.WARM_DISH_HOURS:
		return "суп не согрел"
	v.tick(10.0)
	if v.warm_hours != 0.0:
		return "тепло не прошло"
	return ""


func test_hearth_recipes_from_chest() -> String:
	var w := WorldData.new(30, 20, 1)
	for x in 30:
		w.set_block(Vector2i(x, 10), Blocks.Id.STONE)
	var o := WorldObjects.new()
	var hearth := o.place(w, &"hearth", Vector2i(5, 9), FAR)
	var chest := o.place(w, &"chest", Vector2i(8, 9), FAR)
	o.get_obj(chest).inv.add(&"wheat", 3)
	var bp := Inventory.new(Inventory.BACKPACK)
	var s := Skills.new()
	if not Crafting.craft(&"bread", bp, o, hearth, s, _rng()):
		return "хлеб не испёкся из сундука"
	if bp.count_of(&"bread") != 1:
		return "хлеба нет"
	if s.xp[&"cooking"] != 2:
		return "опыт повара %d" % s.xp[&"cooking"]
	return ""


func test_cook_thrifty_refunds() -> String:
	var w := WorldData.new(30, 20, 1)
	for x in 30:
		w.set_block(Vector2i(x, 10), Blocks.Id.STONE)
	var o := WorldObjects.new()
	var hearth := o.place(w, &"hearth", Vector2i(5, 9), FAR)
	var s := Skills.new()
	while s.level(&"cooking") < 10:
		s.add_xp(&"cooking", SkillsData.xp_to_next(s.level(&"cooking")))
	s.choose(&"cooking", 10, &"cook_thrifty")
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"potato", 99)
	var rng := _rng()
	var n := 0
	while Crafting.craft(&"baked_potato", bp, o, hearth, s, rng):
		n += 1
		if n > 500:
			return "бесконечная готовка"
	if n <= 110:
		return "экономия не сработала: %d из 99" % n
	return ""


func test_all_foods_are_items() -> String:
	for f in Foods.DATA:
		if Items.kind(f) != &"food":
			return "%s не еда в предметах" % f
	for id in Items.all_ids():
		if Items.kind(id) == &"food" and not Foods.is_food(id):
			return "%s без сытости" % id
	return ""
