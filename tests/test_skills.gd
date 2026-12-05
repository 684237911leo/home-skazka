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
