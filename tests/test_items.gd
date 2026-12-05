extends RefCounted


func test_all_drops_are_items() -> String:
	for b in Blocks.Id.values():
		var d := Mining.drop(b)
		if d != &"" and not Items.exists(d):
			return "блок %d даёт неизвестный предмет %s" % [b, d]
	return ""


func test_all_places_block_valid() -> String:
	for id in Items.all_ids():
		var b := Items.places_block(id)
		if b == -1:
			continue
		if not b in Blocks.Id.values() or b == Blocks.Id.AIR or b == Blocks.Id.BEDROCK:
			return "%s ставит неверный блок %d" % [id, b]
		if not Blocks.is_solid(b):
			return "%s ставит нетвёрдый блок" % id
	return ""


func test_places_object_known() -> String:
	for id in Items.all_ids():
		var t := Items.places_object(id)
		if t != &"" and not Stations.exists(t):
			return "%s ставит неизвестный объект %s" % [id, t]
	return ""


func test_tools_have_durability() -> String:
	for id in Items.all_ids():
		var k := Items.kind(id)
		if k in [&"tool", &"weapon", &"armor"]:
			if Items.max_durability(id) <= 0:
				return "%s без прочности" % id
			if Items.max_stack(id) != 1:
				return "%s складывается в стопку" % id
	return ""


func test_resources_stack_99() -> String:
	for id in [&"dirt", &"stone", &"coal", &"iron_ore", &"log", &"planks"]:
		if Items.max_stack(id) != 99:
			return "%s стопка %d" % [id, Items.max_stack(id)]
	return ""


func test_unknown_item() -> String:
	if Items.exists(&"nope"):
		return "nope существует"
	if Items.max_stack(&"nope") != 0:
		return "у неизвестного предмета стопка"
	return ""


func test_bedrock_never_mined() -> String:
	if Mining.required_tier(Blocks.Id.BEDROCK) != -1:
		return "BEDROCK копается"
	if Mining.required_tier(Blocks.Id.AIR) != -1:
		return "AIR копается"
	return ""


func test_iron_needs_stone_pickaxe() -> String:
	if Mining.required_tier(Blocks.Id.IRON) != Items.tool_tier(&"stone_pickaxe"):
		return "железо: уровень %d" % Mining.required_tier(Blocks.Id.IRON)
	if Mining.required_tier(Blocks.Id.STONE) != Items.tool_tier(&"wood_pickaxe"):
		return "камень не от деревянной кирки"
	if Mining.required_tier(Blocks.Id.DIRT) != 0:
		return "земля не руками"
	if Mining.best_tool(Blocks.Id.WOOD) != &"axe":
		return "дерево не топором"
	return ""


func test_planks_block_added_last() -> String:
	# Номера старых блоков записаны в сохранениях 1.1 и не должны сдвигаться.
	var expected := [&"AIR", &"GRASS", &"DIRT", &"STONE", &"COAL", &"IRON", &"WOOD", &"LEAVES", &"BEDROCK", &"PLANKS", &"FARMLAND"]
	var keys := Blocks.Id.keys()
	for i in expected.size():
		if keys[i] != expected[i]:
			return "блок %d: %s вместо %s" % [i, keys[i], expected[i]]
	if not Blocks.is_solid(Blocks.Id.PLANKS):
		return "доски не твёрдые"
	if Blocks.dig_time(Blocks.Id.PLANKS) <= 0.0:
		return "доски не копаются"
	return ""
