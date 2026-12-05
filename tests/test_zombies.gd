extends RefCounted
## Мир 200×40: трава на y=20. Портал в x=100.

const FAR := Rect2i(-100, -100, 1, 3)


func _world() -> WorldData:
	var w := WorldData.new(200, 40, 1)
	for x in 200:
		w.set_block(Vector2i(x, 20), Blocks.Id.GRASS)
		for y in range(21, 40):
			w.set_block(Vector2i(x, y), Blocks.Id.DIRT)
	return w


func _portal() -> Portal:
	return Portal.create_at(Vector2i(100, 19))


func _night_clock() -> Clock:
	var c := Clock.new()
	c.total_hours = 21.0
	return c


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 99
	return r


func _hours(sp: Spawner, w: WorldData, ctx: Dictionary, clock: Clock, hours: int, rng: RandomNumberGenerator) -> void:
	for i in hours:
		var prev := clock.total_hours
		clock.total_hours += 1.0
		sp.tick(w, ctx, clock, prev, 1.0, rng)


func test_zombies_only_at_night() -> String:
	var w := _world()
	var sp := Spawner.new()
	var clock := Clock.new()  # 08:00
	var ctx := {hero = FAR, portal = _portal()}
	_hours(sp, w, ctx, clock, 10, _rng())
	if sp.count(&"zombie") != 0:
		return "зомби днём"
	clock.total_hours = 20.0
	_hours(sp, w, ctx, clock, 3, _rng())
	if sp.count(&"zombie") == 0:
		return "ночью нет зомби"
	for c in sp.list:
		if c.type == &"zombie":
			var dx: float = absf(c.center().x - ctx.portal.center().x)
			if dx < 39.0 or dx > 72.0:
				return "зомби в %f клетках от портала" % dx
	return ""


func test_zombie_cap() -> String:
	var w := _world()
	var sp := Spawner.new()
	var clock := _night_clock()
	clock.total_hours = 20.0
	var ctx := {hero = FAR, portal = _portal()}
	var rng := _rng()
	for i in 9:
		var prev := clock.total_hours
		clock.total_hours += 1.0
		sp.tick(w, ctx, clock, prev, 1.0, rng)
		if sp.count(&"zombie") > Creatures.SPAWN.zombie.cap:
			return "зомби больше предела"
	return ""


func test_zombie_walks_to_portal() -> String:
	var w := _world()
	w.set_block(Vector2i(70, 19), Blocks.Id.DIRT)  # кочка
	var p := _portal()
	var z := Creature.new(&"zombie", Vector2i(50, 19))
	var hp := p.hp
	for i in 1200:
		var ev := CreatureAI.step(z, w, {hero = FAR, portal = p}, 0.05)
		p.damage(ev.hit_portal)
	if p.hp >= hp:
		return "зомби не дошёл до портала (x=%d)" % z.cell.x
	return ""


func test_zombie_breaks_wall() -> String:
	var w := _world()
	for y in range(15, 20):
		w.set_block(Vector2i(80, y), Blocks.Id.PLANKS)
	var p := _portal()
	var z := Creature.new(&"zombie", Vector2i(70, 19))
	var broke := false
	for i in 1200:
		var ev := CreatureAI.step(z, w, {hero = FAR, portal = p}, 0.05)
		if ev.broke != null:
			broke = true
	if not broke or z.cell.x <= 80:
		return "стена не сломана (x=%d)" % z.cell.x
	if w.get_block(Vector2i(80, 15)) != Blocks.Id.PLANKS:
		return "сломан лишний верхний блок"
	return ""


func _break_seconds(skills: Skills) -> float:
	var w := _world()
	for y in range(15, 20):
		w.set_block(Vector2i(80, y), Blocks.Id.STONE)
	var z := Creature.new(&"zombie", Vector2i(79, 19))
	for i in 4000:
		var ev := CreatureAI.step(z, w, {hero = FAR, portal = _portal(), skills = skills}, 0.05)
		if ev.broke != null:
			return (i + 1) * 0.05
	return 9999.0


func test_builder_perk_slows_breaking() -> String:
	var base := _break_seconds(null)
	var s := Skills.new()
	while s.level(&"building") < 10:
		s.add_xp(&"building", SkillsData.xp_to_next(s.level(&"building")))
	s.choose(&"building", 10, &"build_strong")
	var strong := _break_seconds(s)
	if not strong > base * 1.4:
		return "с перком %f, без %f" % [strong, base]
	if base > 10.0 or base < 3.0:
		return "камень ломается %f с" % base
	return ""


func test_zombie_hits_hero_in_reach() -> String:
	var w := _world()
	var z := Creature.new(&"zombie", Vector2i(60, 19))
	var hero := Rect2i(61, 17, 1, 3)
	var ev := CreatureAI.step(z, w, {hero = hero, portal = _portal()}, 0.05)
	if ev.hit_hero != Creatures.DATA.zombie.dmg:
		return "не ударил героя рядом"
	ev = CreatureAI.step(z, w, {hero = hero, portal = _portal()}, 0.05)
	if ev.hit_hero != 0.0:
		return "ударил без перезарядки"
	return ""


func test_zombies_gone_at_dawn() -> String:
	var w := _world()
	var sp := Spawner.new()
	var clock := _night_clock()
	sp.list.append(Creature.new(&"zombie", Vector2i(50, 19)))
	sp.list.append(Creature.new(&"rabbit", Vector2i(52, 19)))
	clock.total_hours = 29.5  # 05:30
	var prev := clock.total_hours
	clock.total_hours = 30.5  # 06:30
	sp.tick(w, {hero = FAR, portal = _portal()}, clock, prev, 1.0, _rng())
	for c in sp.list:
		if c.type == &"zombie":
			return "зомби пережил рассвет"
	if sp.list.is_empty():
		return "кролик исчез"
	return ""


func test_hostile_near_for_sleep() -> String:
	var sp := Spawner.new()
	sp.list.append(Creature.new(&"zombie", Vector2i(50, 19)))
	if not sp.hostile_near(Rect2i(55, 17, 1, 3), TimeData.SLEEP_ENEMY_RADIUS):
		return "зомби рядом не замечен"
	if sp.hostile_near(Rect2i(150, 17, 1, 3), TimeData.SLEEP_ENEMY_RADIUS):
		return "дальний зомби мешает спать"
	return ""
