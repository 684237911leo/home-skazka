extends RefCounted
## QA (report-1): прочность и починка.

const FAR := Rect2i(0, 0, 1, 3)


func _world() -> WorldData:
	var w := WorldData.new(60, 20, 1)
	for x in 60:
		for y in range(10, 20):
			w.set_block(Vector2i(x, y), Blocks.Id.STONE)
	return w


func test_qa_dur_1_to_0_breaks() -> String:
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"wood_pickaxe", 1, 1)
	var r := Tools.dig(bp, 0, Blocks.Id.STONE)
	if not r.ok or not r.broke or bp.count_of(&"wood_pickaxe") != 0:
		return "кирка с 1 прочности не сломалась: %s" % str(r)
	if bp.count_of(&"stone") != 1:
		return "камень не получен при поломке"
	return ""


## Сохранение не может дать вещь с прочностью 0: make_stack поднимает её до полной.
## БАГ QA-5: прочность 0 (и любая отрицательная) из сохранения превращается в полную.
func test_qa_save_dur_zero_not_full() -> String:
	var inv := ItemsSave.inv_from_data([["wood_pickaxe", 1, 0], ["wood_pickaxe", 1, -7]], 2)
	for s in inv.slots:
		if s != null and s.dur == Items.max_durability(&"wood_pickaxe"):
			return "кирка с прочностью 0/-7 из сохранения стала новой (dur=%d)" % s.dur
	return ""


func test_qa_repair_over_max_refused() -> String:
	var s := Inventory.make_stack(&"wood_pickaxe", 1, 999)
	if s.dur != 60:
		return "прочность выше максимума: %d" % s.dur
	if not Tools.repair_cost(s).is_empty():
		return "починка полной вещи что-то стоит"
	return ""


func test_qa_repair_cheaper_all_tools() -> String:
	for id in Items.all_ids():
		var md := Items.max_durability(id)
		var r := Recipes.making(id)
		if md <= 0 or r.is_empty():
			continue
		var cost := Tools.repair_cost(Inventory.make_stack(id, 1, 1))
		for item in cost:
			if cost[item] >= r.inputs.get(item, 0) and r.inputs.get(item, 0) > 1:
				return "%s: починка %s %d не дешевле нового %d" % [id, item, cost[item], r.inputs[item]]
	return ""


func test_qa_repair_and_restore() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var wb := o.place(w, &"workbench", Vector2i(10, 9), FAR)
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"wood_pickaxe", 1, 30)
	bp.add(&"planks", 1)
	if not Tools.repair(bp, 0, o, wb):
		return "починка 30/60 за 1 доску не прошла"
	if bp.slots[0].dur != 60 or bp.count_of(&"planks") != 0:
		return "после починки %s, доски %d" % [str(bp.slots[0]), bp.count_of(&"planks")]
	return ""


func test_qa_repair_empty_slot() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var wb := o.place(w, &"workbench", Vector2i(10, 9), FAR)
	var bp := Inventory.new(Inventory.BACKPACK)
	if Tools.repair(bp, 0, o, wb):
		return "починка пустого слота"
	return ""


## Копание чужим предметом в руке (земля в слоте) не изнашивает и не ломает.
func test_qa_dig_with_resource_in_hand() -> String:
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"dirt", 5)
	var r := Tools.dig(bp, 0, Blocks.Id.DIRT)
	if not r.ok or bp.count_of(&"dirt") != 6:
		return "копание с землёй в руке: %s, земли %d" % [str(r), bp.count_of(&"dirt")]
	return ""


## Полный рюкзак: кирка не изнашивается, если добыча не влезла.
func test_qa_full_backpack_no_wear() -> String:
	var bp := Inventory.new(2)
	bp.add(&"wood_pickaxe", 1, 10)
	bp.add(&"dirt", 99)
	var r := Tools.dig(bp, 0, Blocks.Id.STONE)
	if r.ok or bp.slots[0].dur != 10:
		return "износ без добычи: %s" % str(bp.slots[0])
	return ""


## Сломавшаяся кирка освобождает слот: добыча кладётся туда же. Проверка, что
## последний удар при полном рюкзаке не теряет камень.
func test_qa_last_hit_full_backpack() -> String:
	var bp := Inventory.new(2)
	bp.add(&"wood_pickaxe", 1, 1)
	bp.add(&"dirt", 99)
	var r := Tools.dig(bp, 0, Blocks.Id.STONE)
	if r.ok and bp.count_of(&"stone") != 1:
		return "камень потерян"
	return ""


## Индекс слота за пределами рюкзака: dig падает с ошибкой индекса (QA-9, низкий).
## Тест без типа возврата, чтобы ошибка не превратилась в "" (см. QA-0).
func test_qa_dig_bad_slot():
	var bp := Inventory.new(2)
	var r := Tools.dig(bp, 5, Blocks.Id.DIRT)
	if r.is_empty():
		return "dig со слотом 5 вернул пусто"
	return ""
