extends RefCounted
## QA (report-1): крафт.

const FAR := Rect2i(0, 0, 1, 3)


func _world() -> WorldData:
	var w := WorldData.new(60, 20, 1)
	for x in 60:
		for y in range(10, 20):
			w.set_block(Vector2i(x, y), Blocks.Id.STONE)
	return w


func test_qa_no_resources() -> String:
	var bp := Inventory.new(Inventory.BACKPACK)
	if Crafting.craft(&"planks", bp) or not bp.is_empty():
		return "доски из ничего"
	return ""


func test_qa_exact_inputs() -> String:
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"planks", 10)
	if not Crafting.craft(&"workbench", bp):
		return "верстак из ровно 10 досок не сделался"
	if bp.count_of(&"planks") != 0 or bp.count_of(&"workbench") != 1:
		return "после крафта доски %d" % bp.count_of(&"planks")
	return ""


func test_qa_split_backpack_and_chests() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var wb := o.place(w, &"workbench", Vector2i(10, 9), FAR)
	var c1 := o.place(w, &"chest", Vector2i(13, 9), FAR)
	var c2 := o.place(w, &"chest", Vector2i(6, 9), FAR)
	o.get_obj(c1).inv.add(&"planks", 3)
	o.get_obj(c2).inv.add(&"planks", 3)
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"planks", 3)
	if not Crafting.craft(&"chest", bp, o, wb):
		return "8 досок из рюкзака и двух сундуков не собрались"
	var total: int = bp.count_of(&"planks") + o.get_obj(c1).inv.count_of(&"planks") + o.get_obj(c2).inv.count_of(&"planks")
	if total != 1 or bp.count_of(&"planks") != 0:
		return "осталось досок %d, в рюкзаке %d" % [total, bp.count_of(&"planks")]
	return ""


## Результат не влезает: в рюкзаке нет места, входы только из сундука.
func test_qa_no_room_inputs_from_chest() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var wb := o.place(w, &"workbench", Vector2i(10, 9), FAR)
	var c := o.place(w, &"chest", Vector2i(13, 9), FAR)
	o.get_obj(c).inv.add(&"planks", 8)
	var bp := Inventory.new(1)
	bp.add(&"stone", 99)
	if Crafting.craft(&"chest", bp, o, wb):
		return "сундук сделан в полный рюкзак"
	if o.get_obj(c).inv.count_of(&"planks") != 8:
		return "доски потрачены"
	return ""


## Входы освобождают слот в рюкзаке: результат должен влезть.
func test_qa_inputs_free_slot() -> String:
	var bp := Inventory.new(1)
	bp.add(&"log", 1)
	if not Crafting.craft(&"planks", bp):
		return "доски не сделались, хотя бревно освобождает слот"
	return ""


func test_qa_recipe_above_station_level() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var anvil := o.place(w, &"anvil", Vector2i(10, 9), FAR)
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"iron_ingot", 20)
	if Crafting.craft(&"iron_helmet", bp, o, anvil):
		return "шлем на наковальне 1"
	if bp.count_of(&"iron_ingot") != 20:
		return "слитки потрачены"
	return ""


func test_qa_unknown_recipe() -> String:
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"log", 10)
	if Crafting.craft(&"dragon_sword", bp) or Crafting.craft(&"", bp):
		return "неизвестный рецепт сработал"
	if bp.count_of(&"log") != 10:
		return "бревна потрачены"
	return ""


func test_qa_station_id_of_chest() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var c := o.place(w, &"chest", Vector2i(10, 9), FAR)
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"planks", 20)
	if Crafting.craft(&"chest", bp, o, c):
		return "сундук сработал как верстак"
	return ""


func test_qa_upgrade_wrong_station() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var f := o.place(w, &"furnace", Vector2i(10, 9), FAR)
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"planks", 50)
	bp.add(&"iron_ingot", 50)
	if Crafting.upgrade(f, bp, o) or Crafting.upgrade(999, bp, o):
		return "печь или несуществующий станок улучшились"
	return ""


## Рецепты с одинаковым id не повторяются, у каждого выхода известный предмет.
func test_qa_recipes_consistent() -> String:
	var seen := {}
	for r in Recipes.LIST:
		if seen.has(r.id):
			return "повтор id %s" % r.id
		seen[r.id] = true
		if not Items.exists(r.output):
			return "выход %s не предмет" % r.output
		if r.station != &"" and not Stations.exists(r.station):
			return "станок %s не существует" % r.station
		for i in r.inputs:
			if not Items.exists(i) or r.inputs[i] <= 0:
				return "плохой вход %s" % i
		if r.count > Items.max_stack(r.output):
			return "%s: count %d больше стопки" % [r.id, r.count]
	return ""
