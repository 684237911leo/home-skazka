extends RefCounted
## QA (report-1): граничные случаи рюкзака.


func test_qa_stack_99_then_100() -> String:
	var bp := Inventory.new(2)
	if bp.add(&"dirt", 99) != 0 or bp.slots[0].count != 99 or bp.slots[1] != null:
		return "99 штук не легли в один слот"
	if bp.add(&"dirt", 1) != 0 or bp.slots[1] == null or bp.slots[1].count != 1:
		return "сотая штука не легла во второй слот"
	return ""


func test_qa_partial_add() -> String:
	var bp := Inventory.new(1)
	bp.add(&"dirt", 90)
	var left := bp.add(&"dirt", 20)
	if left != 11 or bp.count_of(&"dirt") != 99:
		return "остаток %d, в рюкзаке %d" % [left, bp.count_of(&"dirt")]
	return ""


func test_qa_tool_into_full_backpack() -> String:
	var bp := Inventory.new(2)
	bp.add(&"dirt", 99)
	bp.add(&"stone", 99)
	if bp.can_add(&"wood_pickaxe", 1):
		return "can_add: кирка влезает в полный рюкзак"
	if bp.add(&"wood_pickaxe", 1) != 1:
		return "кирка не вернулась остатком"
	return ""


func test_qa_add_zero() -> String:
	var bp := Inventory.new(4)
	if bp.add(&"dirt", 0) != 0 or not bp.is_empty():
		return "add(0) что-то положил"
	return ""


## БАГ QA-1: отрицательное количество уменьшает чужую стопку и создаёт слот с count<0.
func test_qa_add_negative_rejected() -> String:
	var bp := Inventory.new(4)
	bp.add(&"dirt", 10)
	bp.add(&"dirt", -5)
	if bp.count_of(&"dirt") != 10:
		return "add(-5) изменил стопку: теперь %d" % bp.count_of(&"dirt")
	for s in bp.slots:
		if s != null and s.count <= 0:
			return "появился слот с count=%d" % s.count
	return ""


## БАГ QA-2: remove с отрицательным количеством добавляет предметы.
func test_qa_remove_negative_rejected() -> String:
	var bp := Inventory.new(4)
	bp.add(&"dirt", 10)
	bp.remove(&"dirt", -5)
	if bp.count_of(&"dirt") != 10:
		return "remove(-5) дал %d земли (было 10)" % bp.count_of(&"dirt")
	return ""


func test_qa_remove_more_than_have() -> String:
	var bp := Inventory.new(4)
	bp.add(&"dirt", 10)
	if bp.remove(&"dirt", 11) or bp.count_of(&"dirt") != 10:
		return "remove больше, чем есть, что-то снял"
	return ""


func test_qa_remove_zero() -> String:
	var bp := Inventory.new(4)
	bp.add(&"dirt", 10)
	if not bp.remove(&"dirt", 0) or bp.count_of(&"dirt") != 10:
		return "remove(0) изменил рюкзак"
	return ""


## move внутри рюкзака: частичное слияние до 99.
func test_qa_move_partial_merge() -> String:
	var bp := Inventory.new(3)
	bp.slots[0] = Inventory.make_stack(&"dirt", 60)
	bp.slots[1] = Inventory.make_stack(&"dirt", 60)
	bp.move(0, 1)
	if bp.slots[1].count != 99 or bp.slots[0] == null or bp.slots[0].count != 21:
		return "после слияния %s / %s" % [str(bp.slots[0]), str(bp.slots[1])]
	return ""


## split делит стопку, но копию кладёт без make_stack: проверяем, что сумма не меняется.
func test_qa_split_keeps_total() -> String:
	var bp := Inventory.new(3)
	bp.add(&"dirt", 7)
	bp.split(0)
	if bp.count_of(&"dirt") != 7:
		return "после split %d" % bp.count_of(&"dirt")
	return ""
