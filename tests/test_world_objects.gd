extends RefCounted
## Мир 40×20: пол из камня на y=10, выше воздух. Герой стоит далеко слева.

const FAR_PLAYER := Rect2i(0, 7, 1, 3)


func _world() -> WorldData:
	var w := WorldData.new(40, 20, 1)
	for x in 40:
		for y in range(10, 20):
			w.set_block(Vector2i(x, y), Blocks.Id.STONE)
	return w


func test_needs_floor() -> String:
	var w := _world()
	var o := WorldObjects.new()
	if not o.can_place(w, &"workbench", Vector2i(10, 9), FAR_PLAYER):
		return "на полу не ставится"
	if o.can_place(w, &"workbench", Vector2i(10, 5), FAR_PLAYER):
		return "ставится в воздухе"
	w.set_block(Vector2i(11, 10), Blocks.Id.AIR)
	if o.can_place(w, &"workbench", Vector2i(10, 9), FAR_PLAYER):
		return "ставится наполовину над ямой"
	return ""


func test_needs_air() -> String:
	var w := _world()
	var o := WorldObjects.new()
	w.set_block(Vector2i(11, 8), Blocks.Id.DIRT)
	if o.can_place(w, &"furnace", Vector2i(10, 9), FAR_PLAYER):
		return "печь 2×2 встала в землю"
	if o.can_place(w, &"chest", Vector2i(38, 9) + Vector2i(1, 0), FAR_PLAYER):
		return "сундук за краем карты"
	if o.can_place(w, &"nope", Vector2i(10, 9), FAR_PLAYER):
		return "неизвестный тип"
	return ""


func test_not_inside_player() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var player := Rect2i(11, 7, 1, 3)  # герой ростом 3 блока стоит на полу
	if o.can_place(w, &"chest", Vector2i(10, 9), player):
		return "сундук в герое"
	if o.place(w, &"chest", Vector2i(10, 9), player) != -1:
		return "place в герое"
	return ""


func test_no_overlap() -> String:
	var w := _world()
	var o := WorldObjects.new()
	if o.place(w, &"chest", Vector2i(10, 9), FAR_PLAYER) == -1:
		return "первый не встал"
	if o.can_place(w, &"chest", Vector2i(11, 9), FAR_PLAYER):
		return "второй встал поверх"
	if o.place(w, &"chest", Vector2i(12, 9), FAR_PLAYER) == -1:
		return "рядом не встал"
	return ""


func test_occupies_whole_footprint() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var id := o.place(w, &"furnace", Vector2i(10, 9), FAR_PLAYER)
	for c in [Vector2i(10, 9), Vector2i(11, 9), Vector2i(10, 8), Vector2i(11, 8)]:
		if o.at(c) != id or not o.occupies(c):
			return "клетка %s не занята" % c
	if o.occupies(Vector2i(12, 9)) or o.occupies(Vector2i(10, 7)):
		return "занято лишнее"
	return ""


func test_full_chest_not_removed() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var id := o.place(w, &"chest", Vector2i(10, 9), FAR_PLAYER)
	var inv: Inventory = o.get_obj(id).inv
	if inv == null or inv.size() != 24:
		return "у сундука нет 24 слотов"
	inv.add(&"coal", 5)
	if o.remove(id) != &"":
		return "сундук с вещами забрали"
	if o.at(Vector2i(10, 9)) != id or inv.count_of(&"coal") != 5:
		return "вещи пропали"
	return ""


func test_empty_chest_returns_item() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var id := o.place(w, &"big_chest", Vector2i(10, 9), FAR_PLAYER)
	if o.get_obj(id).inv.size() != 48:
		return "большой сундук не 48"
	if o.remove(id) != &"big_chest":
		return "пустой сундук не вернулся"
	if o.occupies(Vector2i(10, 9)) or o.get_obj(id) != {}:
		return "после снятия клетка занята"
	return ""


func test_station_has_level_no_inv() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var id := o.place(w, &"workbench", Vector2i(10, 9), FAR_PLAYER)
	var obj := o.get_obj(id)
	if obj.level != 1 or obj.inv != null:
		return "верстак %s" % str(obj)
	return ""


func test_chests_near_radius() -> String:
	var w := _world()
	var o := WorldObjects.new()
	var near := o.place(w, &"chest", Vector2i(16, 9), FAR_PLAYER)  # 6 клеток
	o.place(w, &"chest", Vector2i(30, 9), FAR_PLAYER)  # далеко
	o.place(w, &"workbench", Vector2i(20, 9), FAR_PLAYER)  # не сундук
	var found := o.chests_near(Vector2i(10, 9), Stations.CHEST_RADIUS)
	if found.size() != 1 or found[0] != o.get_obj(near).inv:
		return "найдено %d" % found.size()
	return ""
