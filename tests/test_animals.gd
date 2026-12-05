extends RefCounted
## Мир 60×30: пол из травы на y=20, под ним земля.

const FAR := Rect2i(-100, -100, 1, 3)


func _world() -> WorldData:
	var w := WorldData.new(60, 30, 1)
	for x in 60:
		w.set_block(Vector2i(x, 20), Blocks.Id.GRASS)
		for y in range(21, 30):
			w.set_block(Vector2i(x, y), Blocks.Id.DIRT)
	return w


func _run(c: Creature, w: WorldData, ctx: Dictionary, seconds: float) -> Dictionary:
	var acc := {hit_hero = 0.0, hit_portal = 0.0}
	var n := int(seconds * 20)
	for i in n:
		var ev := CreatureAI.step(c, w, ctx, 0.05)
		acc.hit_hero += ev.hit_hero
		acc.hit_portal += ev.hit_portal
	return acc


func test_falls_to_ground() -> String:
	var w := _world()
	var c := Creature.new(&"deer", Vector2i(10, 5))
	_run(c, w, {hero = FAR}, 2.0)
	if c.cell.y != 19:
		return "олень висит на y=%d" % c.cell.y
	return ""


func test_steps_up_one() -> String:
	var w := _world()
	w.set_block(Vector2i(12, 19), Blocks.Id.DIRT)  # ступенька в 1 блок
	var z := Creature.new(&"zombie", Vector2i(8, 19))
	_run(z, w, {hero = FAR, portal = Portal.create_at(Vector2i(30, 19))}, 5.0)
	if z.cell.x <= 12 or w.get_block(Vector2i(12, 19)) != Blocks.Id.DIRT:
		return "зомби не перешагнул ступеньку (x=%d)" % z.cell.x
	return ""


func test_blocked_by_two_high_wall() -> String:
	var w := _world()
	w.set_block(Vector2i(12, 19), Blocks.Id.DIRT)
	w.set_block(Vector2i(12, 18), Blocks.Id.DIRT)
	var d := Creature.new(&"deer", Vector2i(8, 19))
	d.scared = 100.0
	d.hit_from = 1
	_run(d, w, {hero = FAR}, 3.0)
	if d.cell.x >= 12:
		return "олень прошёл стену в 2 блока"
	return ""


func test_rabbit_flees() -> String:
	var w := _world()
	var r := Creature.new(&"rabbit", Vector2i(20, 19))
	var hero := Rect2i(17, 17, 1, 3)
	_run(r, w, {hero = hero}, 1.0)
	if r.cell.x <= 22:
		return "кролик не убежал (x=%d)" % r.cell.x
	return ""


func test_boar_retaliates() -> String:
	var w := _world()
	var b := Creature.new(&"boar", Vector2i(25, 19))
	var hero := Rect2i(20, 17, 1, 3)
	if _run(b, w, {hero = hero}, 2.0).hit_hero != 0.0:
		return "спокойный кабан напал"
	b.hit(1.0, 1)
	var acc := _run(b, w, {hero = hero}, 4.0)
	if acc.hit_hero <= 0.0:
		return "кабан не ответил"
	return ""


func test_bird_flies() -> String:
	var w := _world()
	var bird := Creature.new(&"bird", Vector2i(20, 10))
	_run(bird, w, {hero = FAR}, 1.0)
	if bird.cell.y != 10:
		return "птица упала"
	bird.hit(1.0, 1)
	_run(bird, w, {hero = FAR}, 0.5)
	if bird.cell.y >= 10 or bird.cell.x <= 20:
		return "птица не улетела вверх и прочь"
	return ""


func test_loot_deterministic() -> String:
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 5
	b.seed = 5
	for i in 20:
		if Creatures.loot(&"deer", a) != Creatures.loot(&"deer", b):
			return "разная добыча"
	var bp := Inventory.new(Inventory.BACKPACK)
	CreatureAI.loot_to(Creature.new(&"bird", Vector2i.ZERO), bp, a)
	if bp.count_of(&"feather") < 1:
		return "нет перьев"
	return ""


func test_spawn_animals_by_day() -> String:
	var w := _world()
	var sp := Spawner.new()
	var clock := Clock.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var ctx := {hero = Rect2i(5, 17, 1, 3)}
	for i in 10:
		var prev := clock.total_hours
		clock.total_hours += 1.0
		sp.tick(w, ctx, clock, prev, 1.0, rng)
	if sp.count(&"animal") == 0 or sp.count(&"animal") > Creatures.SPAWN.animal.cap:
		return "животных %d" % sp.count(&"animal")
	for c in sp.list:
		if c.data().hostile:
			return "днём появился %s" % c.type
	return ""
