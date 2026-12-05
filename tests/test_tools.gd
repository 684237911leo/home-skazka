extends RefCounted

const FAR := Rect2i(0, 7, 1, 3)


func _bp_with(id: StringName, dur: int = -1) -> Inventory:
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(id, 1, dur)
	return bp


func _world() -> WorldData:
	var w := WorldData.new(40, 20, 1)
	for x in 40:
		for y in range(10, 20):
			w.set_block(Vector2i(x, y), Blocks.Id.STONE)
	return w


func test_hand_cannot_mine_stone() -> String:
	if Tools.dig_time(Blocks.Id.STONE, null) >= 0.0:
		return "камень руками"
	if Tools.dig_time(Blocks.Id.DIRT, null) <= 0.0:
		return "земля руками не копается"
	var bp := _bp_with(&"wood_axe")
	if Tools.dig_time(Blocks.Id.STONE, bp.slots[0]) >= 0.0:
		return "камень топором"
	if Tools.dig(Inventory.new(4), -1, Blocks.Id.STONE).ok:
		return "dig камня руками ok"
	return ""


func test_iron_needs_stone_pickaxe() -> String:
	if Tools.dig_time(Blocks.Id.IRON, _bp_with(&"wood_pickaxe").slots[0]) >= 0.0:
		return "железо деревянной киркой"
	if Tools.dig_time(Blocks.Id.IRON, _bp_with(&"stone_pickaxe").slots[0]) <= 0.0:
		return "железо каменной не копается"
	return ""


func test_pickaxe_faster() -> String:
	var wood := Tools.dig_time(Blocks.Id.STONE, _bp_with(&"wood_pickaxe").slots[0])
	var iron := Tools.dig_time(Blocks.Id.STONE, _bp_with(&"iron_pickaxe").slots[0])
	if not (iron < wood):
		return "железная %f не быстрее деревянной %f" % [iron, wood]
	return ""


func test_axe_speeds_wood() -> String:
	var hand := Tools.dig_time(Blocks.Id.WOOD, null)
	var axe := Tools.dig_time(Blocks.Id.WOOD, _bp_with(&"stone_axe").slots[0])
	var pick := Tools.dig_time(Blocks.Id.WOOD, _bp_with(&"stone_pickaxe").slots[0])
	if not (axe < hand) or not is_equal_approx(pick, hand):
		return "руки %f топор %f кирка %f" % [hand, axe, pick]
	return ""


func test_dig_puts_drop() -> String:
	var bp := _bp_with(&"wood_pickaxe")
	var r := Tools.dig(bp, 0, Blocks.Id.COAL)
	if not r.ok or r.drop != &"coal" or bp.count_of(&"coal") != 1:
		return "уголь не в рюкзаке %s" % str(r)
	r = Tools.dig(bp, -1, Blocks.Id.LEAVES)
	if not r.ok or r.drop != &"":
		return "листья %s" % str(r)
	return ""


func test_wear_only_matching() -> String:
	var bp := _bp_with(&"wood_pickaxe")
	var full: int = bp.slots[0].dur
	Tools.dig(bp, 0, Blocks.Id.DIRT)
	if bp.slots[0].dur != full:
		return "кирка износилась о землю"
	Tools.dig(bp, 0, Blocks.Id.STONE)
	if bp.slots[0].dur != full - 1:
		return "кирка не износилась о камень"
	return ""


func test_zero_durability_breaks_forever() -> String:
	var bp := _bp_with(&"wood_pickaxe", 1)
	var r := Tools.dig(bp, 0, Blocks.Id.STONE)
	if not r.ok or not r.broke:
		return "не сломалась %s" % str(r)
	if bp.count_of(&"wood_pickaxe") != 0:
		return "сломанная кирка осталась"
	if bp.count_of(&"stone") != 1:
		return "последний удар не дал камень"
	return ""


func test_full_backpack_blocks_dig() -> String:
	var bp := Inventory.new(1)
	bp.add(&"wood_pickaxe")
	var r := Tools.dig(bp, 0, Blocks.Id.STONE)
	if r.ok:
		return "копнули без места"
	if bp.slots[0].dur != Items.max_durability(&"wood_pickaxe"):
		return "износ без добычи"
	var bp2 := Inventory.new(1)
	bp2.add(&"dirt", 99)
	if not Tools.dig(bp2, -1, Blocks.Id.LEAVES).ok:
		return "листья без добычи не копаются при полном рюкзаке"
	return ""


func test_repair_cost_less_than_new() -> String:
	var cost := Tools.repair_cost(_bp_with(&"iron_pickaxe", 0).slots[0])
	if cost.get(&"iron_ingot", 0) >= 3 or cost.get(&"iron_ingot", 0) < 1:
		return "починка с нуля %s" % str(cost)
	if cost.has(&"stick"):
		return "починка просит палки"
	var tiny := Tools.repair_cost(_bp_with(&"iron_pickaxe", 249).slots[0])
	if tiny.get(&"iron_ingot", 0) != 1:
		return "мелкая починка %s" % str(tiny)
	return ""


func test_repair_full_tool_refused() -> String:
	if not Tools.repair_cost(_bp_with(&"iron_pickaxe").slots[0]).is_empty():
		return "у целой есть цена"
	if not Tools.repair_cost(_bp_with(&"coal").slots[0]).is_empty():
		return "у угля есть цена"
	return ""


func test_repair_at_right_station() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var wb := o.place(w, &"workbench", Vector2i(10, 9), FAR)
	var anvil := o.place(w, &"anvil", Vector2i(13, 9), FAR)
	var bp := _bp_with(&"iron_pickaxe", 10)
	bp.add(&"iron_ingot", 5)
	if Tools.repair(bp, 0, o, wb):
		return "железную чинят на верстаке"
	if not Tools.repair(bp, 0, o, anvil):
		return "на наковальне не чинится"
	if bp.slots[0].dur != 250 or bp.count_of(&"iron_ingot") != 3:
		return "после починки %s, слитков %d" % [str(bp.slots[0]), bp.count_of(&"iron_ingot")]
	return ""


func test_weapon_wear_breaks() -> String:
	var bp := _bp_with(&"wood_sword", 2)
	if Tools.wear(bp, 0) or bp.slots[0].dur != 1:
		return "первый износ"
	if not Tools.wear(bp, 0) or bp.slots[0] != null:
		return "меч не сломался"
	return ""
