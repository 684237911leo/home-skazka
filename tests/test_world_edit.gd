extends RefCounted

## Персонаж занимает клетки x=10, y=4..5.
const PLAYER := Rect2i(10, 4, 1, 2)


func _world() -> WorldData:
	var w := WorldData.new(40, 20, 1)
	for x in 40:
		for y in range(6, 20):
			w.set_block(Vector2i(x, y), Blocks.Id.DIRT)
	return w


func test_far_cell_untouched() -> String:
	var w := _world()
	var far := Vector2i(16, 6)  # 6 клеток вправо
	if WorldEdit.can_reach(PLAYER, far):
		return "дальняя клетка считается доступной"
	if WorldEdit.dig(w, PLAYER, far) != Blocks.Id.AIR or w.get_block(far) != Blocks.Id.DIRT:
		return "дальнюю клетку выкопали"
	if WorldEdit.place(w, PLAYER, Vector2i(16, 2), Blocks.Id.STONE):
		return "поставили блок далеко"
	var near := Vector2i(14, 6)  # 4 клетки
	if not WorldEdit.can_reach(PLAYER, near):
		return "клетка в 4 шагах недоступна"
	if WorldEdit.dig(w, PLAYER, near) != Blocks.Id.DIRT or w.get_block(near) != Blocks.Id.AIR:
		return "ближнюю клетку не выкопали"
	return ""


func test_outside_map_untouched() -> String:
	var w := _world()
	var edge := Rect2i(0, 4, 1, 2)
	var before := w.cells.duplicate()
	if WorldEdit.dig(w, edge, Vector2i(-1, 6)) != Blocks.Id.AIR:
		return "выкопали за краем"
	if WorldEdit.place(w, edge, Vector2i(-1, 3), Blocks.Id.DIRT):
		return "поставили за краем"
	if WorldEdit.place(w, Rect2i(10, 0, 1, 2), Vector2i(10, -1), Blocks.Id.DIRT):
		return "поставили над картой"
	if w.cells != before:
		return "мир изменился"
	return ""


func test_bedrock_not_dug() -> String:
	var w := _world()
	var c := Vector2i(11, 6)
	w.set_block(c, Blocks.Id.BEDROCK)
	if WorldEdit.dig(w, PLAYER, c) != Blocks.Id.AIR or w.get_block(c) != Blocks.Id.BEDROCK:
		return "BEDROCK выкопан"
	return ""


func test_no_place_inside_player() -> String:
	var w := _world()
	for c in [Vector2i(10, 4), Vector2i(10, 5)]:
		if WorldEdit.place(w, PLAYER, c, Blocks.Id.STONE):
			return "блок поставлен внутрь персонажа в %s" % c
	if not WorldEdit.place(w, PLAYER, Vector2i(11, 5), Blocks.Id.STONE):
		return "не ставится рядом с персонажем"
	return ""


func test_no_place_on_occupied() -> String:
	var w := _world()
	if WorldEdit.place(w, PLAYER, Vector2i(11, 6), Blocks.Id.STONE):
		return "поставили поверх земли"
	if w.get_block(Vector2i(11, 6)) != Blocks.Id.DIRT:
		return "земля заменена"
	if WorldEdit.place(w, PLAYER, Vector2i(11, 5), Blocks.Id.AIR):
		return "поставили воздух"
	return ""


func test_second_finger_keeps_joystick() -> String:
	var tc := TouchControls.new()
	tc.size = Vector2(1280, 720)
	tc.screen_to_cell = func(p: Vector2) -> Vector2i: return Vector2i(p / 32.0)
	var moves: Array[float] = []
	var cells: Array[Vector2i] = []
	var released := [0]
	tc.moved.connect(func(x: float) -> void: moves.append(x))
	tc.cell_held.connect(func(c: Vector2i) -> void: cells.append(c))
	tc.cell_released.connect(func() -> void: released[0] += 1)
	# палец 0: джойстик слева внизу, тянем вправо
	tc.handle_input(_touch(0, Vector2(150, 600), true))
	tc.handle_input(_drag(0, Vector2(230, 600)))
	# палец 1: блок в центре экрана
	tc.handle_input(_touch(1, Vector2(640, 360), true))
	# палец 0 всё ещё ведёт джойстик
	tc.handle_input(_drag(0, Vector2(240, 600)))
	tc.handle_input(_touch(1, Vector2(640, 360), false))
	var joy_still := tc.joystick_x()
	tc.handle_input(_touch(0, Vector2(240, 600), false))
	var joy_after := tc.joystick_x()
	tc.free()
	if moves.is_empty() or moves.max() <= 0.5:
		return "джойстик не дал движение вправо: %s" % [moves]
	if cells != [Vector2i(20, 11)]:
		return "блок под вторым пальцем: %s" % [cells]
	if released[0] != 1:
		return "отпускание блока: %d" % released[0]
	if joy_still <= 0.5:
		return "второй палец сбил джойстик: %f" % joy_still
	if joy_after != 0.0 or moves[-1] != 0.0:
		return "джойстик не обнулился после отпускания"
	return ""


func _touch(i: int, p: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = pressed
	return e


func _drag(i: int, p: Vector2) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	return e
