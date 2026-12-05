extends RefCounted


func test_add_merges_then_fills() -> String:
	var inv := Inventory.new(4)
	inv.add(&"dirt", 90)
	inv.add(&"dirt", 20)
	if inv.slots[0].count != 99 or inv.slots[1].count != 11:
		return "стопки %s" % str(inv.slots)
	if inv.count_of(&"dirt") != 110:
		return "count_of %d" % inv.count_of(&"dirt")
	return ""


func test_overflow_returns_leftover() -> String:
	var inv := Inventory.new(2)
	var left := inv.add(&"stone", 250)
	if left != 52:
		return "не влезло %d, ждали 52" % left
	if inv.can_add(&"stone", 1):
		return "can_add в полный рюкзак"
	if inv.add(&"nope", 1) != 1:
		return "неизвестный предмет положился"
	return ""


func test_can_add_checks_without_change() -> String:
	var inv := Inventory.new(1)
	inv.add(&"coal", 98)
	if not inv.can_add(&"coal", 1) or inv.can_add(&"coal", 2):
		return "can_add ошибся"
	if inv.count_of(&"coal") != 98:
		return "can_add изменил рюкзак"
	return ""


func test_tools_do_not_stack() -> String:
	var inv := Inventory.new(3)
	inv.add(&"wood_pickaxe", 2)
	if inv.slots[0].count != 1 or inv.slots[1].count != 1:
		return "кирки сложились"
	if inv.slots[0].dur != Items.max_durability(&"wood_pickaxe"):
		return "новая кирка не с полной прочностью"
	inv.add(&"stone_pickaxe", 1, 7)
	if inv.slots[2].dur != 7:
		return "прочность не сохранилась"
	return ""


func test_remove_all_or_nothing() -> String:
	var inv := Inventory.new(3)
	inv.add(&"planks", 5)
	inv.add(&"coal", 1)
	inv.add(&"planks", 99)
	if inv.remove(&"planks", 200):
		return "сняли больше, чем есть"
	if inv.count_of(&"planks") != 104:
		return "неудачное снятие что-то сняло"
	if not inv.remove(&"planks", 100):
		return "не сняли 100"
	if inv.count_of(&"planks") != 4:
		return "осталось %d" % inv.count_of(&"planks")
	return ""


func test_empty_slots_become_null() -> String:
	var inv := Inventory.new(1)
	inv.add(&"coal", 3)
	inv.remove(&"coal", 3)
	if inv.slots[0] != null:
		return "пустой слот не null"
	if not inv.is_empty():
		return "is_empty false"
	return ""


func test_move_merges_same() -> String:
	var inv := Inventory.new(3)
	inv.put_slot(0, {id = &"dirt", count = 60, dur = -1})
	inv.put_slot(1, {id = &"dirt", count = 60, dur = -1})
	inv.move(0, 1)
	if inv.slots[1].count != 99 or inv.slots[0].count != 21:
		return "слияние %s" % str(inv.slots)
	return ""


func test_move_swaps_different() -> String:
	var inv := Inventory.new(3)
	inv.add(&"dirt", 5)
	inv.add(&"coal", 2)
	inv.move(0, 1)
	if inv.slots[0].id != &"coal" or inv.slots[1].id != &"dirt":
		return "обмен %s" % str(inv.slots)
	inv.move(0, 2)
	if inv.slots[0] != null or inv.slots[2].id != &"coal":
		return "перенос в пустой %s" % str(inv.slots)
	return ""


func test_move_between_inventories() -> String:
	var a := Inventory.new(2)
	var b := Inventory.new(2)
	a.add(&"iron_ore", 10)
	a.move(0, 1, b)
	if a.slots[0] != null or b.slots[1].count != 10:
		return "перенос в сундук не прошёл"
	return ""


func test_split_half() -> String:
	var inv := Inventory.new(2)
	inv.add(&"stick", 7)
	if not inv.split(0):
		return "split false"
	if inv.slots[0].count != 4 or inv.slots[1].count != 3:
		return "деление %s" % str(inv.slots)
	if inv.split(0) and inv.slots.size() == 2:
		return "split без места вернул true"
	return ""


func test_hotbar_size() -> String:
	if Inventory.HOTBAR != 8 or Inventory.BACKPACK != 24:
		return "размеры"
	return ""
