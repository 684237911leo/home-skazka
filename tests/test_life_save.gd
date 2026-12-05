extends RefCounted


func _sample() -> Array:
	var v := Vitals.new()
	v.food = 33.0
	v.sleep = 12.5
	v.warm_hours = 4.0
	var s := Skills.new()
	while s.level(&"mining") < 10:
		s.add_xp(&"mining", SkillsData.xp_to_next(s.level(&"mining")))
	s.add_xp(&"mining", 7)
	s.choose(&"mining", 10, &"mine_double")
	while s.level(&"combat") < 10:
		s.add_xp(&"combat", SkillsData.xp_to_next(s.level(&"combat")))
	var f := Farm.new()
	f.restore(Vector2i(3, 4), {type = &"wheat", growth = 12.0, water = 5.0, fert = true, wild = false, grown = false})
	f.restore(Vector2i(9, 4), {type = &"apple", growth = 60.0, water = 0.0, fert = false, wild = false, grown = true})
	return [v, s, f]


func _check(r: Dictionary) -> String:
	var v: Vitals = r.vitals
	var s: Skills = r.skills
	var f: Farm = r.farm
	if v.food != 33.0 or v.sleep != 12.5 or v.warm_hours != 4.0:
		return "показатели %f %f" % [v.food, v.sleep]
	if s.level(&"mining") != 10 or s.xp[&"mining"] != 7 or not s.has_perk(&"mine_double"):
		return "добыча %d %d" % [s.level(&"mining"), s.xp[&"mining"]]
	if s.choosable().size() != 1 or s.choosable()[0].skill != &"combat":
		return "ожидающий перк боя потерян"
	var p := f.plant_at(Vector2i(3, 4))
	if p.is_empty() or p.growth != 12.0 or not p.fert:
		return "пшеница %s" % str(p)
	if not f.plant_at(Vector2i(9, 4)).grown:
		return "яблоня"
	return ""


func test_roundtrip() -> String:
	var a := _sample()
	return _check(LifeSave.from_data(LifeSave.to_data(a[0], a[1], a[2])))


func test_json_plain() -> String:
	var a := _sample()
	var d = JSON.parse_string(JSON.stringify(LifeSave.to_data(a[0], a[1], a[2])))
	return _check(LifeSave.from_data(d))


func test_old_save_defaults() -> String:
	var r := LifeSave.from_data({})
	if r.vitals.food != Needs.MAX or r.vitals.health != Needs.MAX:
		return "показатели не полные"
	if r.skills.level(&"chopping") != 1 or not r.skills.perks.is_empty():
		return "навыки не с нуля"
	if not r.farm.plants.is_empty():
		return "растения из ниоткуда"
	return ""


func test_unknown_perk_and_plant_skipped() -> String:
	var a := _sample()
	var d = JSON.parse_string(JSON.stringify(LifeSave.to_data(a[0], a[1], a[2])))
	d.skills.perks.append("fly")
	d.skills.levels["magic"] = 5
	d.skills.pending.append(["magic", 10])
	d.farm.append([1, 1, "dragonfruit", 1, 0, false, false, false])
	var r := LifeSave.from_data(d)
	if r.is_empty():
		return "упало"
	if r.skills.has_perk(&"fly") or r.skills.levels.has(&"magic"):
		return "неизвестное загрузилось"
	if r.farm.plants.size() != 2:
		return "растений %d" % r.farm.plants.size()
	return _check(r)


func test_newer_version_refused() -> String:
	if not LifeSave.from_data({version = LifeSave.VERSION + 1}).is_empty():
		return "новая версия открылась"
	return ""


func test_items_save_v1_still_loads() -> String:
	# Сохранение 1.2: рюкзак без предметов 1.3 открывается, новые предметы сохраняются.
	var old := {version = 1, backpack = [["dirt", 5, -1], null, ["wheat_seeds", 3, -1]], objects = [
		{type = "bed", x = 1, y = 1, level = 1, inv = null}]}
	var r := ItemsSave.from_data(JSON.parse_string(JSON.stringify(old)))
	if r.backpack.count_of(&"dirt") != 5 or r.backpack.count_of(&"wheat_seeds") != 3:
		return "рюкзак"
	if r.objects.objects.size() != 1:
		return "кровать не загрузилась"
	return ""


func test_garbage_types_do_not_crash() -> String:
	var r := LifeSave.from_data({version = "1", vitals = {food = null, sleep = "x", bed = {}},
		skills = {levels = {"mining": [3]}, xp = "no", perks = 5, pending = [["mining", null], "x"]},
		farm = [[null, 1, "wheat", 1, 0, false, false, false], [1, 2, "wheat", {}, "w", 1, null, false]]})
	if r.is_empty():
		return "упало"
	if r.vitals.food != Needs.MAX or r.skills.level(&"mining") != 1:
		return "умолчания не подставлены"
	if r.farm.plants.size() != 1 or r.farm.plant_at(Vector2i(1, 2)).growth != 0.0:
		return "растения %s" % str(r.farm.plants)
	return ""
