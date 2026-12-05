extends RefCounted
## QA (report-1): сохранение рюкзака и объектов, испорченные данные.


func _full() -> Dictionary:
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"dirt", 99)
	bp.add(&"torch", 7)
	bp.add(&"stone_axe", 1, 5)
	var o := WorldObjects.new()
	var c := o.restore(&"big_chest", Vector2i(3, 9), 1, null)
	o.get_obj(c).inv.add(&"iron_ingot", 48)
	o.restore(&"anvil", Vector2i(8, 9), 2, null)
	return ItemsSave.to_data(bp, o)


func test_qa_roundtrip_json_twice() -> String:
	var d := _full()
	var d2: Dictionary = JSON.parse_string(JSON.stringify(d))
	var r := ItemsSave.from_data(d2)
	var d3: Dictionary = JSON.parse_string(JSON.stringify(ItemsSave.to_data(r.backpack, r.objects)))
	if JSON.stringify(d2) != JSON.stringify(d3):
		return "второй круг отличается"
	return ""


func test_qa_var_to_str_roundtrip() -> String:
	var d := _full()
	var back = str_to_var(var_to_str(d))
	var r := ItemsSave.from_data(back)
	if r.backpack.count_of(&"torch") != 7:
		return "var_to_str: факелов %d" % r.backpack.count_of(&"torch")
	return ""


func test_qa_old_save_without_backpack() -> String:
	var r := ItemsSave.from_data({version = 1, objects = []})
	if r.is_empty() or r.backpack.size() != Inventory.BACKPACK or not r.backpack.is_empty():
		return "сохранение без рюкзака"
	return ""


func test_qa_version_as_string() -> String:
	var r := ItemsSave.from_data({version = "1", backpack = [["dirt", 5, -1]]})
	if r.is_empty() or r.backpack.count_of(&"dirt") != 5:
		return "версия строкой"
	return ""


## Неверные типы в слоте: null, словарь, массив вместо числа.
func test_qa_wrong_types_in_slot():
	var r := ItemsSave.from_data({version = 1, backpack = [
		["dirt", null, -1],
		["dirt", {}, -1],
		["dirt", [5], -1],
		["dirt", "abc", "x"],
		[null, 3, -1],
		["dirt", 4, -1],
	]})
	if r.is_empty():
		return "пустой результат"
	if r.backpack == null:
		return "рюкзак null: int(null) в items_save.gd:26 оборвал загрузку"
	if r.backpack.count_of(&"dirt") != 4:
		return "земли %d (ожидалось 4 из последнего слота)" % r.backpack.count_of(&"dirt")
	return ""


## Неверные типы в объекте: координаты строкой, null, словарём.
func test_qa_wrong_types_in_object():
	var r := ItemsSave.from_data({version = 1, objects = [
		{type = "chest", x = null, y = 1},
		{type = "chest", x = {}, y = 1},
		{type = "chest", x = 4, y = 9, level = "abc"},
		{type = ["chest"], x = 4, y = 9},
	]})
	if r.is_empty():
		return "пустой результат"
	return ""


func test_qa_huge_and_negative_counts() -> String:
	var r := ItemsSave.from_data({version = 1, backpack = [
		["dirt", 1e30, -1], ["stone", -5, -1], ["coal", 100, -1],
	]})
	if r.backpack.slots[0] == null or r.backpack.slots[0].count > 99:
		return "огромное число: %s" % str(r.backpack.slots[0])
	if r.backpack.slots[1] != null:
		return "отрицательное число дало слот"
	return ""


## БАГ (подозрение) QA-6: стопка 100 молча урезается до 99, одна штука теряется без следа.
func test_qa_overstack_not_lost() -> String:
	var r := ItemsSave.from_data({version = 1, backpack = [["coal", 150, -1]]})
	if r.backpack.count_of(&"coal") != 150:
		return "из 150 угля загружено %d, остальное потеряно молча" % r.backpack.count_of(&"coal")
	return ""


func test_qa_backpack_longer_than_24() -> String:
	var arr := []
	for i in 30:
		arr.append(["dirt", 1, -1])
	var r := ItemsSave.from_data({version = 1, backpack = arr})
	if r.backpack.size() != Inventory.BACKPACK:
		return "размер %d" % r.backpack.size()
	if r.backpack.count_of(&"dirt") != 30:
		return "лишние 6 слотов потеряны молча (загружено %d из 30)" % r.backpack.count_of(&"dirt")
	return ""


func test_qa_huge_level() -> String:
	var r := ItemsSave.from_data({version = 1, objects = [{type = "workbench", x = 1, y = 1, level = 1e12}]})
	var o: WorldObjects = r.objects
	if o.get_obj(1).level != 2:
		return "уровень %s" % str(o.get_obj(1).get("level"))
	return ""


func test_qa_json_garbage_types() -> String:
	for raw in ["", "{", "[]", "null", "42", "\"x\""]:
		var parsed = JSON.parse_string(raw)
		if parsed is Dictionary:
			var r := ItemsSave.from_data(parsed)
			if r.is_empty():
				return "мусор %s дал {}" % raw
	return ""
