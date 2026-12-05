class_name TouchControls
extends Control
## Касания: джойстик слева, прыжок справа внизу, сверху справа «копать/ставить»
## и выбор блока. Остальной экран — касание по клетке мира.
## Пальцы различаются по InputEventScreenTouch.index, поэтому джойстик
## и палец на блоке работают одновременно.

signal moved(x: float)
signal jumped
signal cell_held(c: Vector2i)
signal cell_released

enum Mode { DIG, PLACE }

const JOY_RADIUS := 80.0
const JOY_DEAD := 0.15
const JUMP_RADIUS := 80.0
const BTN := 96.0
const GAP := 12.0
const PLACEABLE := [Blocks.Id.DIRT, Blocks.Id.STONE, Blocks.Id.WOOD]

## Экранная точка → клетка мира. Задаёт main (зависит от камеры).
var screen_to_cell: Callable
var mode := Mode.DIG
var selected_block: int = Blocks.Id.DIRT

var _joy_index := -1
var _joy_origin := Vector2.ZERO
var _joy_pos := Vector2.ZERO
var _cell_index := -1
var _cell_pos := Vector2.ZERO
var _cell := Vector2i.ZERO
var _jump_index := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_fit_screen)
	_fit_screen()


func _fit_screen() -> void:
	position = Vector2.ZERO
	size = get_viewport().get_visible_rect().size
	queue_redraw()


func _input(event: InputEvent) -> void:
	if handle_input(event):
		get_viewport().set_input_as_handled()


## Положение джойстика -1..1 по горизонтали (0, если палец не на нём).
func joystick_x() -> float:
	if _joy_index < 0:
		return 0.0
	var x := clampf((_joy_pos.x - _joy_origin.x) / JOY_RADIUS, -1.0, 1.0)
	return 0.0 if absf(x) < JOY_DEAD else x


func is_holding_cell() -> bool:
	return _cell_index >= 0


func handle_input(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return _on_touch(event)
	if event is InputEventScreenDrag:
		return _on_drag(event)
	return false


func _on_touch(e: InputEventScreenTouch) -> bool:
	if e.pressed:
		if _jump_rect().has_point(e.position) and _jump_index < 0:
			_jump_index = e.index
			jumped.emit()
			queue_redraw()
			return true
		if _mode_rect().has_point(e.position):
			mode = Mode.PLACE if mode == Mode.DIG else Mode.DIG
			queue_redraw()
			return true
		for i in PLACEABLE.size():
			if _block_rect(i).has_point(e.position):
				selected_block = PLACEABLE[i]
				mode = Mode.PLACE
				queue_redraw()
				return true
		if _joy_index < 0 and _joy_zone().has_point(e.position):
			_joy_index = e.index
			_joy_origin = e.position
			_joy_pos = e.position
			moved.emit(0.0)
			queue_redraw()
			return true
		if _cell_index < 0 and screen_to_cell.is_valid():
			_cell_index = e.index
			_cell_pos = e.position
			_cell = screen_to_cell.call(e.position)
			cell_held.emit(_cell)
			return true
		return false
	# отпускание
	if e.index == _joy_index:
		_joy_index = -1
		moved.emit(0.0)
		queue_redraw()
		return true
	if e.index == _cell_index:
		_cell_index = -1
		cell_released.emit()
		return true
	if e.index == _jump_index:
		_jump_index = -1
		queue_redraw()
		return true
	return false


func _on_drag(e: InputEventScreenDrag) -> bool:
	if e.index == _joy_index:
		_joy_pos = e.position
		moved.emit(joystick_x())
		queue_redraw()
		return true
	if e.index == _cell_index:
		_cell_pos = e.position
		_update_cell()
		return true
	return false


## Камера двигается под неподвижным пальцем: клетку под ним пересчитываем каждый кадр.
func _process(_delta: float) -> void:
	if _cell_index >= 0:
		_update_cell()


func _update_cell() -> void:
	var c: Vector2i = screen_to_cell.call(_cell_pos)
	if c != _cell:
		_cell = c
		cell_held.emit(c)


func _joy_zone() -> Rect2:
	return Rect2(0, size.y * 0.35, size.x * 0.3, size.y * 0.65)


func _jump_rect() -> Rect2:
	var c := Vector2(size.x - JUMP_RADIUS - 40, size.y - JUMP_RADIUS - 40)
	return Rect2(c - Vector2(JUMP_RADIUS, JUMP_RADIUS), Vector2(JUMP_RADIUS, JUMP_RADIUS) * 2)


func _block_rect(i: int) -> Rect2:
	var x := size.x - (PLACEABLE.size() - i) * (BTN + GAP)
	return Rect2(x, GAP, BTN, BTN)


func _mode_rect() -> Rect2:
	var w := BTN * 1.6
	return Rect2(_block_rect(0).position.x - GAP - w, GAP, w, BTN)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	# джойстик: кольцо и ручка
	var base := _joy_origin if _joy_index >= 0 else Vector2(160, size.y - 160)
	var knob := base
	if _joy_index >= 0:
		knob = _joy_origin + (_joy_pos - _joy_origin).limit_length(JOY_RADIUS)
	draw_circle(base, JOY_RADIUS, Color(0.08, 0.07, 0.12, 0.35))
	draw_arc(base, JOY_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0, true)
	draw_circle(knob + Vector2(0, 4), 38, Color(0, 0, 0, 0.3))
	draw_circle(knob, 38, Color(0.95, 0.92, 0.85, 0.85 if _joy_index >= 0 else 0.55))
	draw_arc(knob, 38, 0, TAU, 40, Color(0.3, 0.25, 0.2, 0.6), 3.0, true)
	# прыжок: круглая кнопка со стрелкой
	var jc := _jump_rect().get_center()
	var pressed := _jump_index >= 0
	draw_circle(jc + Vector2(0, 6), JUMP_RADIUS, Color(0, 0, 0, 0.3))
	draw_circle(jc + (Vector2(0, 4) if pressed else Vector2.ZERO), JUMP_RADIUS, Color(0.24, 0.55, 0.32, 0.9))
	draw_arc(jc + (Vector2(0, 4) if pressed else Vector2.ZERO), JUMP_RADIUS - 2, 0, TAU, 48, Color(0.6, 0.9, 0.55, 0.9), 4.0, true)
	var a := jc + Vector2(0, -22 + (4 if pressed else 0))
	draw_colored_polygon(PackedVector2Array([a + Vector2(0, -22), a + Vector2(26, 6), a + Vector2(-26, 6)]), Color.WHITE)
	draw_rect(Rect2(a + Vector2(-9, 6), Vector2(18, 22)), Color.WHITE)
	_text(font, "Прыжок", jc + Vector2(0, 46), 20)
	# режим
	var mr := _mode_rect()
	var dig := mode == Mode.DIG
	_panel(mr, Color(0.55, 0.32, 0.16, 0.92) if dig else Color(0.22, 0.48, 0.3, 0.92), Color(1, 0.85, 0.6) if dig else Color(0.7, 1, 0.7))
	_text(font, "Копать" if dig else "Ставить", mr.get_center(), 30)
	# блоки
	for i in PLACEABLE.size():
		var r := _block_rect(i)
		var sel: bool = mode == Mode.PLACE and selected_block == PLACEABLE[i]
		_panel(r, Color(0.1, 0.09, 0.14, 0.75), Color(1, 0.9, 0.5) if sel else Color(1, 1, 1, 0.35), 5.0 if sel else 2.0)
		draw_texture_rect(PixelArt.block_texture(PLACEABLE[i]), r.grow(-20), false)


func _panel(r: Rect2, fill: Color, border: Color, bw := 3.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(int(bw))
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 4)
	draw_style_box(sb, r)


func _text(font: Font, s: String, center: Vector2, fs: int) -> void:
	var sz := font.get_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
	var p := center + Vector2(-sz.x / 2, sz.y / 4)
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.1, 0.07, 0.1, 0.8))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
