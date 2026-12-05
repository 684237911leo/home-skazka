extends RefCounted


func test_textures_16px() -> String:
	for id in Blocks.Id.values():
		var t := PixelArt.block_texture(id)
		if t == null or t.get_width() != 16 or t.get_height() != 16:
			return "текстура блока %d не 16×16" % id
	# Одинаковая при каждом вызове: картинка строится детерминированно.
	var a := PixelArt.make_block_image(Blocks.Id.STONE).get_data()
	var b := PixelArt.make_block_image(Blocks.Id.STONE).get_data()
	if a != b:
		return "STONE рисуется по-разному"
	if a == PixelArt.make_block_image(Blocks.Id.DIRT).get_data():
		return "STONE и DIRT одинаковые"
	return ""


func test_visible_chunks_clamped() -> String:
	var v := WorldView.new()
	v.setup(WorldData.new(1500, 400, 1))
	var chunks := v.visible_chunks(Vector2(0, 0), Vector2(640, 360))
	var last := Vector2i(ceili(1500 / 32.0) - 1, ceili(400 / 32.0) - 1)
	var corner := v.visible_chunks(Vector2(1500 * 16, 400 * 16), Vector2(640, 360))
	v.free()
	if chunks.is_empty():
		return "у левого края нет чанков"
	for c in chunks + corner:
		if c.x < 0 or c.y < 0 or c.x > last.x or c.y > last.y:
			return "чанк за картой: %s" % c
	if not chunks.has(Vector2i(0, 0)):
		return "нет чанка (0,0) у левого края"
	if not corner.has(last):
		return "нет последнего чанка у правого края"
	return ""


func test_far_chunks_excluded() -> String:
	var v := WorldView.new()
	v.setup(WorldData.new(1500, 400, 1))
	var center := Vector2(20 * 512 + 256, 5 * 512 + 256)
	var chunks := v.visible_chunks(center, Vector2(640, 360))
	v.free()
	if not chunks.has(Vector2i(20, 5)):
		return "нет чанка под камерой"
	for c in chunks:
		if absi(c.x - 20) > 2 or absi(c.y - 5) > 2:
			return "лишний дальний чанк %s" % c
	if chunks.size() > 25:
		return "слишком много чанков: %d" % chunks.size()
	return ""


func test_player_cell_rect() -> String:
	var p := Player.new()
	p.position = Vector2(10 * 16 + 8, 6 * 16 - 22)  # центр 14×44, ноги на строке 6
	var r := p.cell_rect()
	p.free()
	# по x 161..175 → клетка 10; по y 52..96 → клетки 3..5
	if r != Rect2i(10, 3, 1, 3):
		return "cell_rect %s" % r
	return ""
