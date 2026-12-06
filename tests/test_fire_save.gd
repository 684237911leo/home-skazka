extends RefCounted
## Сохранение огня и производительность лесного пожара.


func _world() -> WorldData:
	var w := WorldData.new(64, 32, 1)
	for x in 64:
		w.set_block(Vector2i(x, 20), Blocks.Id.STONE)
		w.set_block(Vector2i(x, 19), Blocks.Id.WOOD)
	return w


func test_roundtrip() -> String:
	var w := _world()
	var f := Fire.new(w, WorldObjects.new())
	f.ignite(Vector2i(5, 19), &"lava")
	f.ignite(Vector2i(6, 19), &"flint")
	f.tick(FireData.TICK)
	var data := FireSave.to_data(f)
	var json = JSON.parse_string(JSON.stringify(data))
	var g := Fire.new(w, WorldObjects.new())
	if not FireSave.from_data(json, g):
		return "не загрузилось"
	if g.burning.keys().size() != f.burning.keys().size():
		return "число горящих %d != %d" % [g.count(), f.count()]
	for c in f.burning:
		if not g.is_burning(c):
			return "потерялась клетка %s" % str(c)
		if not is_equal_approx(g.burning[c].t, f.burning[c].t):
			return "время горения %s" % str(c)
	return ""


func test_old_format_no_fire() -> String:
	var w := _world()
	var g := Fire.new(w, WorldObjects.new())
	if not FireSave.from_data({}, g) or g.count() != 0:
		return "пустые данные"
	if FireSave.from_data({version = FireSave.VERSION + 1, cells = [[1, 19, 3.0, 1.0]]}, g) or g.count() != 0:
		return "новая версия должна дать мир без огня"
	FireSave.from_data({version = 1, cells = ["мусор", [1], [2, 20, 3.0, 1.0], [3, 19, "x", 1.0], [4, 19, 2.0, 1.0]]}, g)
	if g.count() != 1 or not g.is_burning(Vector2i(4, 19)):
		return "мусор в данных: %s" % str(g.burning.keys())
	return ""


func test_wildfire_perf() -> String:
	var w := WorldData.new(400, 40, 3)
	for x in 400:
		for y in range(10, 30):
			w.set_block(Vector2i(x, y), Blocks.Id.WOOD if x % 3 else Blocks.Id.LEAVES)
	var f := Fire.new(w, WorldObjects.new())
	f.rng.seed = 5
	for x in range(0, 400, 1):
		f.ignite(Vector2i(x, 20), &"lava")
	if f.count() != FireData.MAX_BURNING:
		return "горит %d" % f.count()
	var t0 := Time.get_ticks_usec()
	var n := 20
	for i in n:
		f.tick(FireData.TICK)
	var per := float(Time.get_ticks_usec() - t0) / n / 1000.0
	print("     пожар %d клеток: %.3f мс/тик" % [f.count(), per])
	if per >= 2.0:
		return "%.3f мс/тик (нужно < 2)" % per
	return ""
