extends RefCounted
## Герой в клетке (10, 10) смотрит вправо. Цели — живучие кролики (1×1) рядом.


func _bp(item: StringName = &"") -> Inventory:
	var bp := Inventory.new(Inventory.BACKPACK)
	if item != &"":
		bp.add(item)
	return bp


func _target(x: int) -> Creature:
	var c := Creature.new(&"rabbit", Vector2i(x, 10))
	c.hp = 1000.0
	return c


const POS := Vector2(10.5, 9.5)


func test_sword_range() -> String:
	var hc := HeroCombat.new()
	var near := _target(11)
	var far := _target(14)
	var behind := _target(7)
	var r := hc.attack(POS, 1, _bp(&"stone_sword"), 0, [near, far, behind])
	if r.hits != [near]:
		return "мечом задеты %d" % r.hits.size()
	if near.hp != 1000.0 - CombatData.WEAPONS[&"stone_sword"].dmg:
		return "урон %f" % (1000.0 - near.hp)
	return ""


func test_spear_longer() -> String:
	var hc := HeroCombat.new()
	var t := _target(12)
	if hc.attack(POS, 1, _bp(&"stone_sword"), 0, [t]).hits.size() != 0:
		return "меч достал на 2.5"
	hc.attack_cd = 0.0
	if hc.attack(POS, 1, _bp(&"stone_spear"), 0, [t]).hits.size() != 1:
		return "копьё не достало"
	return ""


func test_fist_without_weapon() -> String:
	var hc := HeroCombat.new()
	var t := _target(11)
	hc.attack(POS, 1, _bp(&"dirt"), 0, [t])
	if t.hp != 1000.0 - CombatData.FIST.dmg:
		return "землёй бьют сильнее кулака"
	return ""


func test_cooldown() -> String:
	var hc := HeroCombat.new()
	var bp := _bp(&"iron_sword")
	if not hc.attack(POS, 1, bp, 0, []).ok:
		return "первый удар"
	if hc.attack(POS, 1, bp, 0, []).ok:
		return "удар без перезарядки"
	hc.tick(0.6)
	if not hc.attack(POS, 1, bp, 0, []).ok:
		return "после перезарядки"
	return ""


func test_bow_uses_arrow() -> String:
	var hc := HeroCombat.new()
	var bp := _bp(&"bow")
	if hc.attack(POS, 1, bp, 0, []).ok:
		return "выстрел без стрел"
	bp.add(&"arrow", 2)
	var r := hc.attack(POS, 1, bp, 0, [])
	if r.projectile == null or bp.count_of(&"arrow") != 1:
		return "стрела не вылетела"
	return ""


func test_arrow_hits_target() -> String:
	var w := WorldData.new(40, 20, 1)
	var t := _target(20)
	var p := Projectile.new(POS, Vector2(20.0, 0.0), 7.0)
	for i in 120:
		var r := p.tick(1.0 / 60.0, w, [t])
		if r.done:
			break
	if t.hp != 993.0:
		return "стрела не попала, hp %f" % t.hp
	return ""


func test_arrow_stops_at_wall() -> String:
	var w := WorldData.new(40, 20, 1)
	for y in 20:
		w.set_block(Vector2i(15, y), Blocks.Id.STONE)
	var t := _target(20)
	var p := Projectile.new(POS, Vector2(20.0, 0.0), 7.0)
	for i in 120:
		if p.tick(1.0 / 60.0, w, [t]).done:
			break
	if t.hp != 1000.0 or p.pos.x > 16.0:
		return "стрела прошла стену"
	return ""


func test_dodge_iframes() -> String:
	var hc := HeroCombat.new()
	var v := Vitals.new()
	var e := Equipment.new()
	if hc.dodge(1) != CombatData.DODGE_DISTANCE:
		return "нет рывка"
	if hc.take_hit(10.0, 1, 1, v, e) != 0.0 or v.health != Needs.MAX:
		return "урон во время уклонения"
	hc.tick(CombatData.DODGE_IFRAMES + 0.01)
	if hc.take_hit(10.0, 1, 1, v, e) <= 0.0:
		return "неуязвим после уклонения"
	return ""


func test_dodge_cooldown() -> String:
	var hc := HeroCombat.new()
	hc.dodge(1)
	if hc.dodge(1) != 0.0:
		return "второе уклонение сразу"
	hc.tick(CombatData.DODGE_COOLDOWN)
	if hc.dodge(-1) != -CombatData.DODGE_DISTANCE:
		return "после перезарядки"
	return ""


func test_shield_front_only() -> String:
	var e := Equipment.new()
	var bp := _bp(&"wood_shield")
	e.equip(bp, 0)
	var hc := HeroCombat.new()
	var v := Vitals.new()
	var front := hc.take_hit(10.0, 1, 1, v, e)
	var back := hc.take_hit(10.0, -1, 1, v, e)
	if not is_equal_approx(front, 10.0 * CombatData.SHIELD_PASS) or back != 10.0:
		return "спереди %f сзади %f" % [front, back]
	if e.off_hand.dur != Items.max_durability(&"wood_shield") - 1:
		return "щит не износился"
	return ""


func test_combat_perk_damage() -> String:
	var s := Skills.new()
	while s.level(&"combat") < 10:
		s.add_xp(&"combat", SkillsData.xp_to_next(s.level(&"combat")))
	s.choose(&"combat", 10, &"combat_damage")
	var hc := HeroCombat.new()
	var t := _target(11)
	hc.attack(POS, 1, _bp(), -1, [t], s)
	var dealt := 1000.0 - t.hp
	if not dealt > CombatData.FIST.dmg * 1.4:
		return "урон с перком %f" % dealt
	return ""


func test_weapon_wears_on_hit() -> String:
	var hc := HeroCombat.new()
	var bp := _bp(&"wood_sword")
	hc.attack(POS, 1, bp, 0, [])
	if bp.slots[0].dur != 60:
		return "износ при промахе"
	hc.tick(1.0)
	hc.attack(POS, 1, bp, 0, [_target(11)])
	if bp.slots[0].dur != 59:
		return "нет износа при попадании"
	return ""


func test_kill_gives_combat_xp() -> String:
	var hc := HeroCombat.new()
	var s := Skills.new()
	var rabbit := Creature.new(&"rabbit", Vector2i(11, 10))
	var r := hc.attack(POS, 1, _bp(&"iron_sword"), 0, [rabbit], s)
	if r.kills != 1 or not rabbit.is_dead():
		return "кролик жив"
	if s.xp[&"combat"] != 6:
		return "опыт боя %d" % s.xp[&"combat"]
	return ""
