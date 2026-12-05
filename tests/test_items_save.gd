extends RefCounted


func _sample() -> Array:
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"dirt", 42)
	bp.add(&"iron_pickaxe", 1, 17)
	var o := WorldObjects.new()
	var chest := o.restore(&"chest", Vector2i(5, 9), 1, null)
	o.get_obj(chest).inv.add(&"coal", 30)
	o.restore(&"workbench", Vector2i(8, 9), 2, null)
	return [bp, o]


func _through_json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


func _check(r: Dictionary) -> String:
	var bp: Inventory = r.backpack
	var o: WorldObjects = r.objects
	if bp.count_of(&"dirt") != 42:
		return "земля %d" % bp.count_of(&"dirt")
	if bp.slots[1] == null or bp.slots[1].id != &"iron_pickaxe" or bp.slots[1].dur != 17:
		return "кирка %s" % str(bp.slots[1])
	var chest := o.at(Vector2i(5, 9))
	if chest == -1 or o.get_obj(chest).inv.count_of(&"coal") != 30:
		return "сундук потерян"
	var wb := o.at(Vector2i(9, 9))
	if wb == -1 or o.get_obj(wb).level != 2 or o.get_obj(wb).inv != null:
		return "верстак потерян"
	return ""


func test_roundtrip() -> String:
	var s := _sample()
	return _check(ItemsSave.from_data(ItemsSave.to_data(s[0], s[1])))


func test_data_is_plain() -> String:
	var s := _sample()
	return _check(ItemsSave.from_data(_through_json(ItemsSave.to_data(s[0], s[1]))))


func test_unknown_item_skipped() -> String:
	var s := _sample()
	var d := _through_json(ItemsSave.to_data(s[0], s[1]))
	d.backpack[0] = ["dragon_scale", 3, -1]
	d.objects.append({type = "teleporter", x = 1, y = 1, level = 1, inv = null})
	var r := ItemsSave.from_data(d)
	if r.is_empty():
		return "загрузка упала"
	if r.backpack.slots[0] != null:
		return "неизвестный предмет загрузился"
	if r.backpack.slots[1].id != &"iron_pickaxe":
		return "соседний слот пострадал"
	if r.objects.objects.size() != 2:
		return "объектов %d" % r.objects.objects.size()
	return ""


func test_empty_data_gives_empty_backpack() -> String:
	var r := ItemsSave.from_data({})
	if r.backpack.size() != Inventory.BACKPACK or not r.backpack.is_empty():
		return "рюкзак не пустой"
	if not r.objects.objects.is_empty():
		return "объекты есть"
	return ""


func test_newer_version_refused() -> String:
	if not ItemsSave.from_data({version = ItemsSave.VERSION + 1}).is_empty():
		return "новая версия открылась"
	return ""


func test_garbage_does_not_crash() -> String:
	var r := ItemsSave.from_data({version = 1, backpack = "x", objects = [1, {type = "chest"}]})
	if r.is_empty() or not r.backpack.is_empty():
		return "мусор дал вещи"
	return ""
