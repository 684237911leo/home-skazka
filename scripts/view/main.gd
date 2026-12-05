extends Node
## Стартовый экран, затем игра: мир, персонаж, камера, касания, автосохранение.

const SAVE_PATH := "user://home.save"
const AUTOSAVE_SEC := 30.0
const TILE := 16
const ZOOM := 2.0
const SKY := Color(0.55, 0.75, 0.95)

var world: WorldData
var view: WorldView
var player: Player
var camera: Camera2D
var touch: TouchControls
var _held := false
var _held_cell := Vector2i.ZERO
var _dig_progress := 0.0
var _menu: CanvasLayer
var _saved := {}  # прочитанное при запуске сохранение
var _confirm_replace := false
var _new_btn: Button
var _code_edit: LineEdit
var _autosave: Timer


func _ready() -> void:
	RenderingServer.set_default_clear_color(SKY)
	_show_menu()


# --- стартовый экран ---------------------------------------------------------

func _show_menu() -> void:
	_saved = WorldSave.load_world(SAVE_PATH)
	_menu = CanvasLayer.new()
	add_child(_menu)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	center.add_child(box)
	box.add_child(_label("Worldbound", 64))
	if not _saved.is_empty():
		var cont := _button("Продолжить")
		cont.pressed.connect(_continue)
		box.add_child(cont)
	elif WorldSave.is_newer(SAVE_PATH):
		box.add_child(_label("Мир сохранён более новой версией игры.\nОбновите игру, чтобы продолжить.", 28))
	elif WorldSave.exists(SAVE_PATH):
		box.add_child(_label("Сохранение не читается.", 28))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	_code_edit = LineEdit.new()
	_code_edit.text = str(randi() % 1000000)
	_code_edit.placeholder_text = "Код мира"
	_code_edit.custom_minimum_size = Vector2(260, 90)
	_code_edit.add_theme_font_size_override("font_size", 36)
	_code_edit.text_changed.connect(func(_t: String) -> void: _reset_confirm())
	row.add_child(_code_edit)
	_new_btn = _button("Новый мир")
	_new_btn.pressed.connect(_new_world_pressed)
	row.add_child(_new_btn)
	if WorldSave.is_newer(SAVE_PATH):
		_new_btn.disabled = true


func _label(text: String, fs: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 90)
	b.add_theme_font_size_override("font_size", 36)
	return b


func _continue() -> void:
	var d := _saved
	_close_menu()
	start_world(d["world"], d["player_pos"])


## Новый мир поверх старого — только после второго нажатия.
func _new_world_pressed() -> void:
	if WorldSave.exists(SAVE_PATH) and not _confirm_replace:
		_confirm_replace = true
		_new_btn.text = "Удалить старый мир?\nНажмите ещё раз"
		return
	var code := world_code(_code_edit.text)
	_close_menu()
	var wait := CanvasLayer.new()
	add_child(wait)
	var l := _label("Создаём мир…", 40)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wait.add_child(l)
	await get_tree().process_frame
	await get_tree().process_frame
	var w := WorldGenerator.generate(code)
	wait.queue_free()
	start_world(w, Vector2.INF)
	save_now()


func _reset_confirm() -> void:
	_confirm_replace = false
	_new_btn.text = "Новый мир"


func _close_menu() -> void:
	_menu.queue_free()
	_menu = null
	_saved = {}


## Код мира из текста: число как есть, иначе хэш строки.
static func world_code(text: String) -> int:
	var t := text.strip_edges()
	if t.is_empty():
		return randi() % 1000000
	if t.is_valid_int():
		return absi(t.to_int())
	return hash(t) & 0x7fffffff


# --- игра --------------------------------------------------------------------


func start_world(w: WorldData, player_pos: Vector2) -> void:
	world = w
	view = WorldView.new()
	add_child(view)
	view.setup(w)
	player = Player.new()
	if player_pos == Vector2.INF:
		player_pos = spawn_point()
	player.position = player_pos
	add_child(player)
	camera = Camera2D.new()
	camera.zoom = Vector2(ZOOM, ZOOM)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = w.width * TILE
	camera.limit_bottom = w.height * TILE
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 10.0
	player.add_child(camera)
	camera.make_current()
	view.update_view(player.position, _view_size())
	var hud := CanvasLayer.new()
	add_child(hud)
	touch = TouchControls.new()
	touch.screen_to_cell = screen_to_cell
	hud.add_child(touch)
	touch.jumped.connect(player.jump)
	touch.cell_held.connect(_on_cell_held)
	touch.cell_released.connect(_on_cell_released)
	var code := _label("Код мира: %d" % w.seed, 22)
	code.position = Vector2(16, 12)
	code.modulate = Color(1, 1, 1, 0.7)
	hud.add_child(code)
	_autosave = Timer.new()
	_autosave.wait_time = AUTOSAVE_SEC
	_autosave.autostart = true
	_autosave.timeout.connect(save_now)
	add_child(_autosave)


func save_now() -> bool:
	if world == null or player == null:
		return false
	return WorldSave.save(SAVE_PATH, world, player.position)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, \
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST:
			save_now()


func screen_to_cell(p: Vector2) -> Vector2i:
	var world_px := get_viewport().get_canvas_transform().affine_inverse() * p
	return view.cell_at(world_px)


func spawn_point() -> Vector2:
	var x := (WorldGenerator.SPAWN_FROM + WorldGenerator.SPAWN_TO) / 2
	var y := WorldGenerator.surface_y(world, x)
	return Vector2(x * TILE + TILE / 2.0, y * TILE - Player.H / 2.0 - 1.0)


func _process(delta: float) -> void:
	if player == null:
		return
	var keys := Input.get_axis("ui_left", "ui_right")
	player.move_input = keys if keys != 0.0 else touch.joystick_x()
	if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("ui_up"):
		player.jump()
	view.update_view(camera.get_screen_center_position(), _view_size())
	_work_on_cell(delta)


func _on_cell_held(c: Vector2i) -> void:
	_held = true
	_held_cell = c
	_dig_progress = 0.0


func _on_cell_released() -> void:
	_held = false
	_dig_progress = 0.0
	view.clear_highlight()


## Копание идёт, пока палец держит клетку; стройка — как только клетка свободна.
func _work_on_cell(delta: float) -> void:
	if not _held:
		return
	var body := player.cell_rect()
	var c := _held_cell
	var reach := world.in_bounds(c) and WorldEdit.can_reach(body, c)
	if touch.mode == TouchControls.Mode.PLACE:
		if WorldEdit.place(world, body, c, touch.selected_block):
			view.refresh_cell(c)
		view.set_highlight(c, 0.0, reach and not body.has_point(c))
		return
	var id := world.get_block(c)
	var t := Blocks.dig_time(id)
	if not reach or id == Blocks.Id.AIR or t < 0.0:
		_dig_progress = 0.0
		view.set_highlight(c, 0.0, reach and id == Blocks.Id.AIR)
		return
	_dig_progress += delta
	if _dig_progress >= t:
		_dig_progress = 0.0
		if WorldEdit.dig(world, body, c) != Blocks.Id.AIR:
			view.refresh_cell(c)
	view.set_highlight(c, _dig_progress / t, true)


func _view_size() -> Vector2:
	return get_viewport().get_visible_rect().size / ZOOM
