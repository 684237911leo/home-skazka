extends RefCounted

const FAR := Rect2i(0, 7, 1, 3)


func _world() -> WorldData:
	var w := WorldData.new(60, 20, 1)
	for x in 60:
		for y in range(10, 20):
			w.set_block(Vector2i(x, y), Blocks.Id.STONE)
	return w


func test_hand_recipes_without_station() -> String:
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"log", 3)
	if not Crafting.craft(&"planks", bp):
		return "доски руками не сделались"
	if bp.count_of(&"planks") != 4 or bp.count_of(&"log") != 2:
		return "после досок %d/%d" % [bp.count_of(&"planks"), bp.count_of(&"log")]
	bp.add(&"planks", 20)
	if Crafting.craft(&"chest", bp):
		return "сундук без верстака"
	if not Crafting.craft(&"workbench", bp):
		return "верстак руками не сделался"
	return ""


func test_station_level_gate() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var wb := o.place(w, &"workbench", Vector2i(10, 9), FAR)
	var furnace := o.place(w, &"furnace", Vector2i(13, 9), FAR)
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"planks", 50)
	bp.add(&"iron_ingot", 10)
	if Crafting.craft(&"big_chest", bp, o, wb):
		return "большой сундук на верстаке 1"
	if Crafting.craft(&"chest", bp, o, furnace):
		return "сундук на печи"
	o.get_obj(wb).level = 2
	if not Crafting.craft(&"big_chest", bp, o, wb):
		return "большой сундук на верстаке 2 не сделался"
	if not Crafting.craft(&"chest", bp, o, wb):
		return "уровень 2 потерял рецепты уровня 1"
	return ""


func test_uses_backpack_then_chest() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var furnace := o.place(w, &"furnace", Vector2i(10, 9), FAR)
	var chest := o.place(w, &"chest", Vector2i(14, 9), FAR)
	var store: Inventory = o.get_obj(chest).inv
	store.add(&"coal", 5)
	store.add(&"iron_ore", 5)
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"coal", 1)
	if not Crafting.craft(&"iron_ingot", bp, o, furnace):
		return "слиток не сделался"
	if bp.count_of(&"coal") != 0 or store.count_of(&"coal") != 5:
		return "уголь взят не из рюкзака первым"
	if store.count_of(&"iron_ore") != 4 or bp.count_of(&"iron_ingot") != 1:
		return "руда не из сундука или слиток не в рюкзаке"
	return ""


func test_far_chest_ignored() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var furnace := o.place(w, &"furnace", Vector2i(10, 9), FAR)
	var chest := o.place(w, &"chest", Vector2i(30, 9), FAR)
	o.get_obj(chest).inv.add(&"iron_ore", 5)
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"coal", 5)
	if Crafting.craft(&"iron_ingot", bp, o, furnace):
		return "взята руда из дальнего сундука"
	return ""


func test_hand_craft_ignores_chests() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var chest := o.place(w, &"chest", Vector2i(10, 9), FAR)
	o.get_obj(chest).inv.add(&"log", 5)
	var bp := Inventory.new(Inventory.BACKPACK)
	if Crafting.craft(&"planks", bp, o, -1):
		return "руками взято из сундука"
	return ""


func test_no_room_no_spend() -> String:
	var bp := Inventory.new(2)
	bp.add(&"log", 1)
	bp.add(&"stone", 99)
	# Бревно уйдёт, слот освободится: доски влезут.
	if not Crafting.craft(&"planks", bp):
		return "доски не сделались, хотя место освобождается"
	bp = Inventory.new(2)
	bp.add(&"log", 2)
	bp.add(&"stone", 99)
	if Crafting.craft(&"planks", bp):
		return "доски сделались без места"
	if bp.count_of(&"log") != 2:
		return "бревно потрачено впустую"
	return ""


func test_missing_input_no_spend() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var wb := o.place(w, &"workbench", Vector2i(10, 9), FAR)
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"planks", 3)
	bp.add(&"stick", 1)
	if Crafting.craft(&"wood_pickaxe", bp, o, wb):
		return "кирка без второй палки"
	if bp.count_of(&"planks") != 3 or bp.count_of(&"stick") != 1:
		return "что-то потрачено"
	return ""


func test_upgrade_raises_level_and_spends() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var wb := o.place(w, &"workbench", Vector2i(10, 9), FAR)
	var chest := o.place(w, &"chest", Vector2i(13, 9), FAR)
	o.get_obj(chest).inv.add(&"iron_ingot", 2)
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"planks", 19)
	if Crafting.upgrade(wb, bp, o):
		return "улучшение без 20 досок"
	bp.add(&"planks", 1)
	if not Crafting.upgrade(wb, bp, o):
		return "улучшение не прошло"
	if o.get_obj(wb).level != 2 or bp.count_of(&"planks") != 0 or o.get_obj(chest).inv.count_of(&"iron_ingot") != 0:
		return "уровень или траты неверны"
	return ""


func test_upgrade_max_level_refused() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var furnace := o.place(w, &"furnace", Vector2i(10, 9), FAR)
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"iron_ingot", 99)
	if Crafting.upgrade(furnace, bp, o):
		return "печь улучшилась выше максимума"
	return ""


func test_every_recipe_reachable() -> String:
	# Каждый вход добывается из блока или делается по рецепту, станок рецепта делается.
	var obtainable := {}
	for b in Blocks.Id.values():
		var d := Mining.drop(b)
		if d != &"":
			obtainable[d] = true
		for e in Mining.extra(b):
			obtainable[e[0]] = true
	# Дикие растения дают свой урожай; посаженное семя даёт урожай.
	for t in Plants.WILD_SURFACE.keys() + Plants.WILD_CAVE.keys():
		for y in Plants.get_data(t).crop:
			obtainable[y[0]] = true
	for t in Creatures.DATA:
		for l in Creatures.DATA[t].loot:
			obtainable[l[0]] = true
	var changed := true
	while changed:
		changed = false
		for r in Recipes.LIST:
			if obtainable.has(r.output):
				continue
			var ok: bool = r.station == &"" or obtainable.has(r.station)
			for item in r.inputs:
				ok = ok and obtainable.has(item)
			if ok:
				obtainable[r.output] = true
				changed = true
		for t in Plants.DATA:
			if obtainable.has(Plants.DATA[t].seed):
				for y in Plants.DATA[t].crop:
					if not obtainable.has(y[0]):
						obtainable[y[0]] = true
						changed = true
	for r in Recipes.LIST:
		if not obtainable.has(r.output):
			return "не получить %s" % r.output
		if not Items.exists(r.output):
			return "рецепт %s делает неизвестный предмет" % r.id
		if r.station != &"" and not Stations.exists(r.station):
			return "рецепт %s на неизвестном станке" % r.id
	for t in Stations.DATA:
		for lvl in range(2, Stations.max_level(t) + 1):
			for item in Stations.upgrade_cost(t, lvl):
				if not obtainable.has(item):
					return "улучшение %s требует недобываемый %s" % [t, item]
	return ""
