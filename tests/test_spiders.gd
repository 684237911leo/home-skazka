extends RefCounted
## Мир 100×200: поверхность y=20, ниже камень; пещера-коридор y=150..152, x 10..90.


func _world() -> WorldData:
	var w := WorldData.new(100, 200, 1)
	for x in 100:
		w.set_block(Vector2i(x, 20), Blocks.Id.GRASS)
		for y in range(21, 200):
			w.set_block(Vector2i(x, y), Blocks.Id.STONE)
	for x in range(10, 90):
		for y in range(145, 153):
			w.set_block(Vector2i(x, y), Blocks.Id.AIR)
	return w


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 11
	return r


func test_spiders_only_in_dark_caves() -> String:
	var w := _world()
	var sp := Spawner.new()
	var clock := Clock.new()
	var rng := _rng()
	var ctx := {hero = Rect2i(50, 150, 1, 3)}
	for i in 30:
		var prev := clock.total_hours
		clock.total_hours += 1.0
		sp.tick(w, ctx, clock, prev, 1.0, rng)
	if sp.count(&"spider") == 0:
		return "пауков нет"
	for c in sp.list:
		if c.type == &"spider" and (c.cell.y < 130 or Light.sky_open(w, c.cell)):
			return "паук не в пещере: %s" % c.cell
	var surf := Spawner.new()
	var ctx2 := {hero = Rect2i(50, 17, 1, 3)}
	for i in 30:
		var prev := clock.total_hours
		clock.total_hours += 1.0
		surf.tick(w, ctx2, clock, prev, 1.0, rng)
	if surf.count(&"spider") != 0:
		return "паук у поверхности"
	return ""


func test_spider_climbs_wall() -> String:
	var w := _world()
	# Стена x=32 от пола до y=147, над ней проход; герой за стеной наверху.
	var s := Creature.new(&"spider", Vector2i(30, 152))
	for y in range(147, 153):
		w.set_block(Vector2i(32, y), Blocks.Id.STONE)
	for y in range(141, 145):
		for x in range(28, 40):
			w.set_block(Vector2i(x, y), Blocks.Id.AIR)
	var hero := Rect2i(36, 144, 1, 3)
	for i in 200:
		CreatureAI.step(s, w, {hero = hero}, 0.05)
	if s.cell.y >= 152:
		return "паук не полез вверх"
	return ""


func test_spider_chases_within_10() -> String:
	var w := _world()
	var s := Creature.new(&"spider", Vector2i(40, 152))
	var hero := Rect2i(48, 150, 1, 3)
	var hits := 0.0
	for i in 100:
		hits += CreatureAI.step(s, w, {hero = hero}, 0.05).hit_hero
	if hits <= 0.0:
		return "паук не догнал и не укусил (x=%d)" % s.cell.x
	return ""


func test_spider_ignores_far_hero() -> String:
	var w := _world()
	var s := Creature.new(&"spider", Vector2i(20, 152))
	var hero := Rect2i(60, 150, 1, 3)
	for i in 60:
		CreatureAI.step(s, w, {hero = hero}, 0.05)
	if s.cell.x != 20:
		return "паук пошёл к далёкому герою"
	return ""


func test_spider_cap() -> String:
	var w := _world()
	var sp := Spawner.new()
	var clock := Clock.new()
	var rng := _rng()
	var ctx := {hero = Rect2i(50, 150, 1, 3)}
	for i in 60:
		var prev := clock.total_hours
		clock.total_hours += 1.0
		sp.tick(w, ctx, clock, prev, 1.0, rng)
		if sp.count(&"spider") > Creatures.SPAWN.spider.cap:
			return "пауков больше предела"
	return ""
