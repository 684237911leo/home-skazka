extends RefCounted
## Генерация медленная, поэтому миры строятся один раз на весь набор тестов.

const SPAWN_FROM := 730
const SPAWN_TO := 770

var _a: WorldData
var _b: WorldData


func _world() -> WorldData:
	if _a == null:
		_a = WorldGenerator.generate(12345)
	return _a


func test_same_seed_same_cells() -> String:
	_b = WorldGenerator.generate(12345)
	if _b.cells != _world().cells:
		return "одинаковый код мира дал разные клетки"
	return ""


func test_other_seed_differs() -> String:
	var other := WorldGenerator.generate(54321)
	if other.cells == _world().cells:
		return "разные коды мира дали одинаковые клетки"
	return ""


func test_size_and_seed() -> String:
	var w := _world()
	if w.width != 1500 or w.height != 400 or w.seed != 12345:
		return "размер %dx%d, seed %d" % [w.width, w.height, w.seed]
	return ""


func test_flat_spawn() -> String:
	var w := _world()
	var y0 := WorldGenerator.surface_y(w, SPAWN_FROM)
	for x in range(SPAWN_FROM, SPAWN_TO + 1):
		var y := WorldGenerator.surface_y(w, x)
		if y != y0:
			return "x=%d: поверхность %d, ожидалось %d" % [x, y, y0]
		if w.get_block(Vector2i(x, y)) != Blocks.Id.GRASS:
			return "x=%d: на площадке не трава" % x
		for dy in range(1, 8):
			if w.get_block(Vector2i(x, y - dy)) != Blocks.Id.AIR:
				return "x=%d: над площадкой не пусто" % x
	return ""


func test_surface_in_range() -> String:
	var w := _world()
	for x in w.width:
		var y := WorldGenerator.surface_y(w, x)
		if y < 80 or y > 120:
			return "x=%d: поверхность на y=%d" % [x, y]
	return ""


func test_bottom_row_bedrock() -> String:
	var w := _world()
	for x in w.width:
		if w.get_block(Vector2i(x, w.height - 1)) != Blocks.Id.BEDROCK:
			return "x=%d: нижний ряд не BEDROCK" % x
	return ""


func test_has_coal_iron_and_caves() -> String:
	var w := _world()
	var coal := 0
	var iron := 0
	var cave_air := 0
	var deep_air := 0
	for y in range(130, w.height):
		for x in w.width:
			match w.cells[y * w.width + x]:
				Blocks.Id.COAL: coal += 1
				Blocks.Id.IRON: iron += 1
				Blocks.Id.AIR:
					cave_air += 1
					if y >= 260:
						deep_air += 1
	if coal < 500:
		return "мало угля: %d" % coal
	if iron < 200:
		return "мало железа: %d" % iron
	if cave_air < 10000:
		return "мало пещер: %d" % cave_air
	if deep_air < 5000:
		return "мало глубоких пещер: %d" % deep_air
	return ""


func test_iron_below_coal_start() -> String:
	var w := _world()
	for y in range(0, 160):
		for x in w.width:
			var id := w.cells[y * w.width + x]
			if id == Blocks.Id.IRON:
				return "железо на y=%d" % y
			if id == Blocks.Id.COAL and y < 110:
				return "уголь на y=%d" % y
	return ""


func test_no_caves_above_130() -> String:
	var w := _world()
	for x in w.width:
		var top := WorldGenerator.surface_y(w, x)
		for y in range(top, 130):
			var id := w.get_block(Vector2i(x, y))
			if id == Blocks.Id.AIR:
				return "пустота под землёй на (%d, %d)" % [x, y]
	return ""


func test_trees_exist_outside_spawn() -> String:
	var w := _world()
	var trunks := 0
	for x in w.width:
		for y in range(40, 121):
			if w.get_block(Vector2i(x, y)) == Blocks.Id.WOOD:
				if x >= SPAWN_FROM - 2 and x <= SPAWN_TO + 2:
					return "дерево на площадке старта, x=%d" % x
				trunks += 1
	if trunks < 50:
		return "мало деревьев: %d блоков ствола" % trunks
	return ""
