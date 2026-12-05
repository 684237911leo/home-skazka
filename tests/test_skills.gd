extends RefCounted


func test_curve_grows() -> String:
	var prev := 0
	for l in range(1, 40):
		var n := SkillsData.xp_to_next(l)
		if n <= prev:
			return "уровень %d стоит %d, не больше %d" % [l, n, prev]
		prev = n
	return ""


func test_level_up_carries_xp() -> String:
	var s := Skills.new()
	var need := SkillsData.xp_to_next(1)
	if s.add_xp(&"mining", need + 3) != 1:
		return "не 1 уровень"
	if s.level(&"mining") != 2 or s.xp[&"mining"] != 3:
		return "уровень %d опыт %d" % [s.level(&"mining"), s.xp[&"mining"]]
	if s.add_xp(&"nope", 100) != 0:
		return "неизвестный навык"
	return ""


func _to_level(s: Skills, skill: StringName, target: int) -> void:
	while s.level(skill) < target:
		s.add_xp(skill, SkillsData.xp_to_next(s.level(skill)))


func test_perk_pending_at_10() -> String:
	var s := Skills.new()
	_to_level(s, &"chopping", 9)
	if not s.pending.is_empty():
		return "перк раньше 10"
	_to_level(s, &"chopping", 10)
	if s.choosable().size() != 1 or s.pending[0].level != 10:
		return "нет выбора на 10"
	if s.options(&"chopping", 10).size() != 2:
		return "не два варианта"
	return ""


func test_choose_once() -> String:
	var s := Skills.new()
	_to_level(s, &"combat", 10)
	if not s.choose(&"combat", 10, &"combat_damage"):
		return "выбор не прошёл"
	if s.choose(&"combat", 10, &"combat_guard"):
		return "второй перк того же уровня"
	if not s.pending.is_empty():
		return "ожидание не снято"
	return ""


func test_choose_wrong_refused() -> String:
	var s := Skills.new()
	_to_level(s, &"combat", 10)
	if s.choose(&"combat", 10, &"mine_fast"):
		return "перк чужого навыка"
	if s.choose(&"mining", 10, &"mine_fast"):
		return "перк без уровня"
	return ""


func test_level_20_pending_without_options() -> String:
	var s := Skills.new()
	_to_level(s, &"farming", 20)
	if s.pending.size() != 2:
		return "ожиданий %d" % s.pending.size()
	if s.choosable().size() != 1:
		return "для 20 есть выбор, хотя перков нет"
	return ""


func test_stat_level_bonus() -> String:
	var s := Skills.new()
	if s.stat(&"mine_speed") != 1.0:
		return "база"
	_to_level(s, &"mining", 6)
	if not is_equal_approx(s.stat(&"mine_speed"), 1.0 + 5 * 0.02):
		return "уровень 6: %f" % s.stat(&"mine_speed")
	return ""


func test_perk_changes_stat() -> String:
	var s := Skills.new()
	_to_level(s, &"cooking", 10)
	var before := s.stat(&"food_value")
	s.choose(&"cooking", 10, &"cook_filling")
	if not is_equal_approx(s.stat(&"food_value"), before * 1.2):
		return "перк не умножил: %f" % s.stat(&"food_value")
	return ""


func test_every_skill_has_two_perks() -> String:
	for sk in SkillsData.IDS:
		var opts := SkillsData.perk_options(sk, 10)
		if opts.size() != 2:
			return "%s: %d перков" % [sk, opts.size()]
		for p in opts:
			for st in p.stats:
				if not SkillsData.STATS.has(st):
					return "перк %s меняет неизвестное %s" % [p.id, st]
		if not SkillsData.LEVEL_BONUS.has(sk):
			return "%s без прибавки за уровень" % sk
	for a in SkillsData.XP:
		if not SkillsData.XP[a][0] in SkillsData.IDS:
			return "опыт %s в неизвестный навык" % a
	return ""


func test_act_gives_xp() -> String:
	var s := Skills.new()
	s.act(&"dig_ore")
	if s.xp[&"mining"] != 3:
		return "руда дала %d" % s.xp[&"mining"]
	return ""


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 12345
	return r


func test_mining_xp_from_dig() -> String:
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"stone_pickaxe")
	var s := Skills.new()
	Tools.dig(bp, 0, Blocks.Id.IRON, s, _rng())
	Tools.dig(bp, 0, Blocks.Id.STONE, s, _rng())
	if s.xp[&"mining"] != 4:
		return "опыт добычи %d" % s.xp[&"mining"]
	return ""


func test_mine_speed_perk_faster() -> String:
	var bp := Inventory.new(4)
	bp.add(&"stone_pickaxe")
	var s := Skills.new()
	var t0 := Tools.dig_time(Blocks.Id.STONE, bp.slots[0], s)
	_to_level(s, &"mining", 10)
	s.choose(&"mining", 10, &"mine_fast")
	var t1 := Tools.dig_time(Blocks.Id.STONE, bp.slots[0], s)
	if not t1 < t0 * 0.8:
		return "перк не ускорил: %f -> %f" % [t0, t1]
	if Tools.dig_time(Blocks.Id.DIRT, null, s) != Blocks.dig_time(Blocks.Id.DIRT):
		return "кирочный перк ускорил землю"
	return ""


func test_double_ore_perk() -> String:
	var s := Skills.new()
	_to_level(s, &"mining", 10)
	s.choose(&"mining", 10, &"mine_double")
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"iron_pickaxe")
	var rng := _rng()
	for i in 100:
		Tools.dig(bp, 0, Blocks.Id.COAL, s, rng)
	var got := bp.count_of(&"coal")
	if got <= 105 or got >= 140:
		return "угля %d из 100 при шансе 0.2" % got
	return ""


func test_seed_drops_deterministic() -> String:
	var a := Inventory.new(Inventory.BACKPACK)
	var b := Inventory.new(Inventory.BACKPACK)
	var ra := _rng()
	var rb := _rng()
	for i in 200:
		Tools.dig(a, -1, Blocks.Id.GRASS, null, ra)
		Tools.dig(b, -1, Blocks.Id.GRASS, null, rb)
	if a.count_of(&"wheat_seeds") != b.count_of(&"wheat_seeds") or a.count_of(&"wheat_seeds") == 0:
		return "семена %d / %d" % [a.count_of(&"wheat_seeds"), b.count_of(&"wheat_seeds")]
	var s := Skills.new()
	_to_level(s, &"chopping", 10)
	s.choose(&"chopping", 10, &"chop_seeds")
	var c := Inventory.new(Inventory.BACKPACK)
	var rc := _rng()
	for i in 200:
		Tools.dig(c, -1, Blocks.Id.GRASS, s, rc)
	if c.count_of(&"wheat_seeds") <= a.count_of(&"wheat_seeds"):
		return "перк семян не помог"
	return ""


func test_wear_save_perk() -> String:
	var s := Skills.new()
	_to_level(s, &"smithing", 10)
	s.choose(&"smithing", 10, &"smith_durable")
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"iron_pickaxe")
	var rng := _rng()
	for i in 100:
		Tools.dig(bp, 0, Blocks.Id.STONE, s, rng)
	var worn: int = 250 - bp.slots[0].dur
	if worn >= 90 or worn <= 50:
		return "износ %d из 100" % worn
	return ""


func test_smith_xp_from_anvil() -> String:
	var w := WorldData.new(30, 20, 1)
	for x in 30:
		w.set_block(Vector2i(x, 10), Blocks.Id.STONE)
	var o := WorldObjects.new()
	var anvil := o.place(w, &"anvil", Vector2i(5, 9), Rect2i(0, 0, 1, 1))
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"iron_ingot", 3)
	bp.add(&"stick", 2)
	var s := Skills.new()
	if not Crafting.craft(&"iron_pickaxe", bp, o, anvil, s, _rng()):
		return "не скрафтилось"
	if s.xp[&"smithing"] != 3:
		return "опыт кузнеца %d" % s.xp[&"smithing"]
	bp.add(&"log", 1)
	Crafting.craft(&"planks", bp, null, -1, s, _rng())
	if s.xp[&"building"] != 0:
		return "опыт за крафт руками"
	return ""


func test_old_calls_still_work() -> String:
	var bp := Inventory.new(4)
	bp.add(&"wood_pickaxe")
	if not Tools.dig(bp, 0, Blocks.Id.STONE).ok:
		return "dig без навыков"
	if Tools.dig(bp, -1, Blocks.Id.GRASS).extra.size() != 0:
		return "без rng выпали семена"
	return ""
