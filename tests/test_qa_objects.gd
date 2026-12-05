extends RefCounted
## QA (report-1): сундуки и станки.

const FAR := Rect2i(0, 0, 1, 3)


func _world() -> WorldData:
	var w := WorldData.new(60, 20, 1)
	for x in 60:
		for y in range(10, 20):
			w.set_block(Vector2i(x, y), Blocks.Id.STONE)
	return w


func test_qa_chest_with_items_keeps_items() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var c := o.place(w, &"chest", Vector2i(20, 9), FAR)
	o.get_obj(c).inv.add(&"coal", 5)
	if o.remove(c) != &"":
		return "сундук с вещами забран"
	if o.get_obj(c).inv.count_of(&"coal") != 5 or not o.occupies(Vector2i(21, 9)):
		return "вещи или клетки сундука пропали"
	return ""


func test_qa_radius_6_seen_7_not() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var wb := o.place(w, &"workbench", Vector2i(10, 9), FAR)
	var near := o.place(w, &"chest", Vector2i(4, 9), FAR)   # правая клетка x=5: 5 клеток
	var srcs := Crafting.sources(Inventory.new(1), o, wb)
	if srcs.size() != 2:
		return "сундук на расстоянии 5 не виден"
	var o2 := WorldObjects.new()
	var wb2 := o2.place(w, &"workbench", Vector2i(10, 9), FAR)
	o2.place(w, &"chest", Vector2i(2, 9), FAR)   # ближняя клетка x=3: ровно 7 до origin
	if Crafting.sources(Inventory.new(1), o2, wb2).size() != 1:
		return "сундук на расстоянии 7 виден"
	var o3 := WorldObjects.new()
	var wb3 := o3.place(w, &"workbench", Vector2i(10, 9), FAR)
	o3.place(w, &"chest", Vector2i(3, 9), FAR)   # ближняя клетка x=4: ровно 6
	if Crafting.sources(Inventory.new(1), o3, wb3).size() != 2:
		return "сундук на расстоянии ровно 6 не виден"
	return ""


## БАГ QA-3 (подозрение по смыслу): радиус считается от левой клетки станка, а не от всего станка.
## Сундук в 6 клетках справа от правого края верстака 2×1 не виден, а такой же слева виден.
func test_qa_radius_symmetric() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var wb := o.place(w, &"workbench", Vector2i(10, 9), FAR)   # клетки x=10,11
	o.place(w, &"chest", Vector2i(17, 9), FAR)   # ближняя клетка x=17: 6 от правого края станка
	if Crafting.sources(Inventory.new(1), o, wb).size() != 2:
		return "сундук в 6 клетках от правого края станка не виден (радиус от origin)"
	return ""


func test_qa_two_stations_one_chest() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var furnace := o.place(w, &"furnace", Vector2i(10, 9), FAR)
	var wb := o.place(w, &"workbench", Vector2i(16, 9), FAR)
	var c := o.place(w, &"chest", Vector2i(13, 9), FAR)
	o.get_obj(c).inv.add(&"coal", 1)
	o.get_obj(c).inv.add(&"iron_ore", 1)
	o.get_obj(c).inv.add(&"stick", 1)
	var bp := Inventory.new(Inventory.BACKPACK)
	if not Crafting.craft(&"iron_ingot", bp, o, furnace):
		return "печь не сделала слиток из сундука"
	if Crafting.craft(&"torch", bp, o, wb):
		return "уголь потрачен дважды: верстак сделал факел"
	if o.get_obj(c).inv.count_of(&"stick") != 1:
		return "палка пропала"
	return ""


## БАГ QA-4: restore из сохранения не проверяет пересечение; удаление одного объекта
## стирает клетки другого.
func test_qa_restore_overlap() -> String:
	var o := WorldObjects.new()
	var a := o.restore(&"chest", Vector2i(5, 9), 1, null)
	var b := o.restore(&"chest", Vector2i(6, 9), 1, null)
	o.remove(b)
	if o.at(Vector2i(6, 9)) != a and not o.get_obj(a).is_empty():
		return "после удаления b клетка (6,9) сундука a свободна: можно поставить блок поверх"
	return ""
