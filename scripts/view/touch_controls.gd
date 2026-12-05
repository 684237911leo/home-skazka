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
	return Rect2(_block_rect(0).position.x - GAP - BTN, GAP, BTN, BTN)


## Полупрозрачная рамка в стиле слотов.
func _ghost_frame(pal: Array, alpha: float) -> StyleBoxTexture:
	var sb := PixelUI.frame_style(pal).duplicate() as StyleBoxTexture
	sb.modulate_color = Color(1, 1, 1, alpha)
	return sb


var _frames := {}


func _frame(pal: Array, alpha: float) -> StyleBoxTexture:
	var key := str(pal) + str(alpha)
	if not _frames.has(key):
		_frames[key] = _ghost_frame(pal, alpha)
	return _frames[key]


func _draw() -> void:
	# джойстик: круглая подложка в стиле слотов и золотая ручка
	var active := _joy_index >= 0
	var base := _joy_origin if active else Vector2(160, size.y - 160)
	var knob := base
	if active:
		knob = _joy_origin + (_joy_pos - _joy_origin).limit_length(JOY_RADIUS)
	_tex_centered(PixelUI.circle_texture(PixelUI.SLATE, 40), base, JOY_RADIUS * 2.0, Color(1, 1, 1, 0.7 if active else 0.5))
	_tex_centered(PixelUI.circle_texture(PixelUI.GOLD, 16), knob, 64.0, Color(1, 1, 1, 0.95 if active else 0.7))
	# прыжок: рамка как у слотов со стрелкой, при нажатии золотая
	var pressed := _jump_index >= 0
	var jr := _jump_rect().grow(-12)
	if pressed:
		jr.position.y += 4
	draw_style_box(_frame(PixelUI.GOLD if pressed else PixelUI.SLATE, 0.85 if pressed else 0.6), jr)
	_tex_centered(PixelUI.icon_texture("up"), jr.get_center(), 64.0, Color(1, 1, 1, 0.9 if pressed else 0.7))
	# режим: только значок (кирка — копать, кирпич — ставить), выбранное в золотой рамке
	var mr := _mode_rect()
	var dig := mode == Mode.DIG
	draw_style_box(PixelUI.frame_style(PixelUI.GOLD if dig else PixelUI.SLATE), mr)
	_tex_centered(PixelUI.icon_texture("pick" if dig else "build"), mr.get_center(), mr.size.y - 32.0)
	# блоки
	for i in PLACEABLE.size():
		var r := _block_rect(i)
		var sel: bool = mode == Mode.PLACE and selected_block == PLACEABLE[i]
		draw_style_box(PixelUI.frame_style(PixelUI.GOLD if sel else PixelUI.SLATE), r)
		var icon: String = {Blocks.Id.DIRT: "dirt", Blocks.Id.STONE: "stone", Blocks.Id.WOOD: "wood"}[PLACEABLE[i]]
		draw_texture_rect(PixelUI.icon_texture(icon), r.grow(-16), false)


func _tex_centered(t: Texture2D, center: Vector2, side: float, mod := Color.WHITE) -> void:
	draw_texture_rect(t, Rect2(center - Vector2(side, side) / 2.0, Vector2(side, side)), false, mod)
