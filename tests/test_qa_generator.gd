extends RefCounted
## QA (report-1): генератор и данные мира, края карты.


func test_qa_edges_have_ground_and_bedrock():
	var w := WorldGenerator.generate(777)
	for x in [0, 1, w.width - 2, w.width - 1]:
		var s := WorldGenerator.surface_y(w, x)
		if s < WorldGenerator.SURFACE_MIN or s > WorldGenerator.SURFACE_MAX:
			return "край x=%d: поверхность %d" % [x, s]
		if w.get_block(Vector2i(x, w.height - 1)) != Blocks.Id.BEDROCK:
			return "край x=%d: низ не BEDROCK" % x
	return ""


func test_qa_seed_extremes():
	for sd in [0, -1, 2147483647, -9223372036854775807]:
		var a := WorldGenerator.generate(sd)
		var b := WorldGenerator.generate(sd)
		if a.cells != b.cells:
			return "seed %d: мир не повторяется" % sd
	if WorldGenerator.generate(0).cells == WorldGenerator.generate(-1).cells:
		return "seed 0 и -1 дали одинаковый мир"
	return ""


func test_qa_neighbour_seeds_differ():
	var a := WorldGenerator.generate(100)
	var b := WorldGenerator.generate(101)
	var diff := 0
	for i in range(0, a.cells.size(), 97):
		if a.cells[i] != b.cells[i]:
			diff += 1
	if diff < 100:
		return "соседние seed почти одинаковы: %d отличий" % diff
	return ""


func test_qa_only_known_blocks():
	var w := WorldGenerator.generate(5)
	var max_id: int = Blocks.Id.values().max()
	for v in w.cells:
		if v > max_id:
			return "неизвестный блок %d" % v
	return ""


func test_qa_no_trees_or_air_holes_on_spawn():
	var w := WorldGenerator.generate(31337)
	var y := WorldGenerator.surface_y(w, 750)
	for x in range(730, 771):
		for yy in range(y - 10, y):
			if w.get_block(Vector2i(x, yy)) != Blocks.Id.AIR:
				return "над площадкой в x=%d,y=%d блок %d" % [x, yy, w.get_block(Vector2i(x, yy))]
	return ""


## БАГ QA-10 (низкий): генератор с картой уже 771 клетки или ниже 121 падает
## (индексы площадки и поверхности захардкожены). Сейчас размер всегда 1500×400,
## но GDD обещает выбор размера позже.
func test_qa_small_world_does_not_crash():
	var w := WorldGenerator.generate(1, 300, 200)
	if w == null or w.cells.size() != 300 * 200:
		return "маленькая карта 300×200 не сгенерировалась"
	var grass := 0
	for x in 300:
		if w.get_block(Vector2i(x, WorldGenerator.surface_y(w, x))) == Blocks.Id.GRASS:
			grass += 1
	if grass < 200:
		return "карта 300×200 пустая или битая: травы на поверхности %d из 300" % grass
	return ""


func test_qa_set_block_negative():
	var w := WorldData.new(10, 10, 1)
	if w.set_block(Vector2i(-1, 5), Blocks.Id.DIRT) or w.set_block(Vector2i(5, -1), Blocks.Id.DIRT):
		return "set_block за левым/верхним краем вернул true"
	if w.get_block(Vector2i(5, -1)) != Blocks.Id.BEDROCK:
		return "над картой не BEDROCK"
	return ""
