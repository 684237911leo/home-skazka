extends RefCounted


func test_out_of_bounds_is_bedrock() -> String:
	var w := WorldData.new(1500, 400, 1)
	if w.get_block(Vector2i(-1, 0)) != Blocks.Id.BEDROCK:
		return "слева за картой не BEDROCK"
	if w.get_block(Vector2i(0, 400)) != Blocks.Id.BEDROCK:
		return "снизу за картой не BEDROCK"
	return ""


func test_set_outside_rejected() -> String:
	var w := WorldData.new(1500, 400, 1)
	if w.set_block(Vector2i(1500, 0), Blocks.Id.DIRT) != false:
		return "set_block за краем вернул true"
	return ""


func test_roundtrip() -> String:
	var w := WorldData.new(1500, 400, 1)
	var c := Vector2i(10, 20)
	if w.get_block(c) != Blocks.Id.AIR:
		return "новый мир не пустой"
	if not w.set_block(c, Blocks.Id.STONE):
		return "set_block вернул false"
	if w.get_block(c) != Blocks.Id.STONE:
		return "блок не сохранился"
	if w.cells.size() != 1500 * 400:
		return "размер cells %d" % w.cells.size()
	return ""


func test_block_properties() -> String:
	if Blocks.is_solid(Blocks.Id.AIR) or Blocks.is_solid(Blocks.Id.WOOD) or Blocks.is_solid(Blocks.Id.LEAVES):
		return "AIR/WOOD/LEAVES не должны быть твёрдыми"
	if not Blocks.is_solid(Blocks.Id.STONE):
		return "STONE должен быть твёрдым"
	if Blocks.dig_time(Blocks.Id.BEDROCK) >= 0.0:
		return "BEDROCK должен быть неразрушимым"
	if not is_equal_approx(Blocks.dig_time(Blocks.Id.IRON), 2.0):
		return "dig_time IRON"
	return ""
