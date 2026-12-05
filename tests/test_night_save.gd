extends RefCounted


func _world() -> WorldData:
	var w := WorldData.new(1500, 60, 1)
	for x in 1500:
		w.set_block(Vector2i(x, 40), Blocks.Id.GRASS)
	return w


func _sample() -> Array:
	var clock := Clock.new()
	clock.total_hours = 53.25
	clock.set_speed(2)
	var eq := Equipment.new()
	var bp := Inventory.new(4)
	bp.add(&"iron_helmet", 1, 50)
	bp.add(&"wood_shield")
	eq.equip(bp, 0)
	eq.equip(bp, 1)
	var sp := Spawner.new()
	var z := Creature.new(&"zombie", Vector2i(700, 39))
	z.hp = 12.0
	sp.list.append(z)
	sp.list.append(Creature.new(&"rabbit", Vector2i(720, 39)))
	var p := Portal.create_at(Vector2i(748, 39))
	p.damage(123.0)
	return [clock, eq, sp, p]


func _check(r: Dictionary) -> String:
	if r.clock.total_hours != 53.25 or r.clock.speed != 2:
		return "часы"
	if r.equipment.armor[&"head"] == null or r.equipment.armor[&"head"].dur != 50:
		return "шлем"
	if r.equipment.off_hand == null or r.equipment.visible(&"body") != &"tshirt":
		return "щит или футболка"
	if r.spawner.list.size() != 2 or r.spawner.list[0].hp != 12.0 or r.spawner.list[0].cell != Vector2i(700, 39):
		return "существа"
	if r.portal.hp != PortalData.MAX_HP - 123.0:
		return "портал"
	return ""


func test_roundtrip() -> String:
	var s := _sample()
	return _check(NightSave.from_data(NightSave.to_data(s[0], false, &"", s[1], s[2], s[3]), _world()))


func test_json_plain() -> String:
	var s := _sample()
	var d = JSON.parse_string(JSON.stringify(NightSave.to_data(s[0], false, &"", s[1], s[2], s[3])))
	return _check(NightSave.from_data(d, _world()))


func test_old_save_defaults() -> String:
	var w := _world()
	var r := NightSave.from_data({}, w)
	if r.clock.hour() != TimeData.START_HOUR or r.clock.day() != 1:
		return "не утро первого дня"
	if r.equipment.visible(&"body") != &"tshirt" or r.equipment.visible(&"legs") != &"pants":
		return "не одет"
	if not r.spawner.list.is_empty() or r.over:
		return "лишнее"
	if r.portal.hp != PortalData.MAX_HP or r.portal.origin != Vector2i(PortalData.ORIGIN_X, 39):
		return "портал %s" % r.portal.origin
	return ""


func test_unknown_creature_skipped() -> String:
	var s := _sample()
	var d = JSON.parse_string(JSON.stringify(NightSave.to_data(s[0], false, &"", s[1], s[2], s[3])))
	d.creatures.append(["dragon", 1, 1, 100, 1])
	d.equipment.armor["head"] = ["crown", 1, 5]
	var r := NightSave.from_data(d, _world())
	if r.spawner.list.size() != 2:
		return "дракон загрузился"
	if r.equipment.armor[&"head"] != null:
		return "корона надета"
	return ""


func test_over_flag_kept() -> String:
	var s := _sample()
	var d = JSON.parse_string(JSON.stringify(NightSave.to_data(s[0], true, &"hero_dead", s[1], s[2], s[3])))
	var r := NightSave.from_data(d, _world())
	if not r.over or r.over_reason != &"hero_dead":
		return "конец игры забыт"
	return ""


func test_newer_version_refused() -> String:
	if not NightSave.from_data({version = NightSave.VERSION + 1}, _world()).is_empty():
		return "новая версия открылась"
	return ""


func test_garbage_types_do_not_crash() -> String:
	var r := NightSave.from_data({version = 1, clock = {total = "x", speed = null},
		equipment = {clothes = 5, armor = {"head": [1, 2, 3]}, off_hand = ["wood_shield", 1, 0]},
		creatures = [["zombie", null, 1, 5, 1], ["zombie", 3, 4, "x", {}], ["rabbit", 1, 1, -3, 1]],
		portal = {x = [], y = 1}, over = "yes"}, _world())
	if r.is_empty():
		return "упало"
	if r.clock.hour() != TimeData.START_HOUR or r.over:
		return "часы или конец"
	if r.equipment.off_hand != null:
		return "сломанный щит загрузился"
	if r.spawner.list.size() != 1:
		return "существ %d" % r.spawner.list.size()
	if r.portal.hp != PortalData.MAX_HP:
		return "портал"
	return ""
