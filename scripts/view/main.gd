extends Node
## Стартовый экран, затем игра: мир, персонаж, камера, касания, автосохранение.

const SAVE_PATH := "user://home.save"
const AUTOSAVE_SEC := 30.0
const TILE := 16
const ZOOM := 3.0
## Камера чуть выше персонажа: над землёй видно больше неба, как в референсе.
const CAM_OFFSET_Y := -30.0
const SKY := Color(0.55, 0.75, 0.95)

var world: WorldData
var view: WorldView
var player: Player
var camera: Camera2D
var backdrop: Backdrop
var _shade: CanvasModulate
var _lamp: PointLight2D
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
	backdrop = Backdrop.new()
	add_child(backdrop)
	# в меню камеры нет: пейзаж увеличен, как в игре, и стоит на полосе земли
	backdrop.scale = Vector2(ZOOM, ZOOM)
	var horizon := 720.0 / ZOOM - 20.0
	backdrop.setup(horizon, 1)
	backdrop.add_ground(horizon, 1280.0 / ZOOM)
	# герой стоит на земле в меню
	var frame := Player.frame_image(0)
	var hs := Sprite2D.new()
	hs.texture = ImageTexture.create_from_image(frame)
	hs.centered = false
	hs.position = Vector2(round(1280.0 / ZOOM * 0.24), horizon - frame.get_height() + 1)
	backdrop.add_child(hs)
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
	var title := _label("Worldbound", 80)
	title.add_theme_color_override("font_color", Color("ffe9b0"))
	box.add_child(title)
	if not _saved.is_empty():
		var cont := _button("Продолжить")
		cont.pressed.connect(_continue)
		box.add_child(cont)
	elif WorldSave.is_newer(SAVE_PATH):
		box.add_child(_label("Мир сохранён более новой версией игры.\nОбновите игру, чтобы продолжить.", 20))
	elif WorldSave.exists(SAVE_PATH):
		box.add_child(_label("Сохранение не читается.", 20))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	# поле кода: подпись и цифры в одной рамке в стиле слотов
	var code_box := PanelContainer.new()
	var csb := PixelUI.frame_style(PixelUI.SLATE).duplicate() as StyleBoxTexture
	csb.set_content_margin_all(12)
	csb.content_margin_left = 18
	code_box.add_theme_stylebox_override("panel", csb)
	row.add_child(code_box)
	var code_col := VBoxContainer.new()
	code_col.add_theme_constant_override("separation", 2)
	code_box.add_child(code_col)
	var hint := _label("Код мира", 20)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint.add_theme_color_override("font_color", Color("f2c24a"))
	code_col.add_child(hint)
	_code_edit = LineEdit.new()
	_code_edit.text = str(randi() % 1000000)
	_code_edit.placeholder_text = "123456"
	_code_edit.custom_minimum_size = Vector2(240, 44)
	_code_edit.add_theme_font_override("font", PixelUI.font())
	_code_edit.add_theme_font_size_override("font_size", 30)
	_code_edit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_code_edit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_code_edit.text_changed.connect(func(_t: String) -> void: _reset_confirm())
	code_col.add_child(_code_edit)
	_new_btn = _button("Новый мир")
	_new_btn.pressed.connect(_new_world_pressed)
	row.add_child(_new_btn)
	if WorldSave.is_newer(SAVE_PATH):
		_new_btn.disabled = true


func _label(text: String, fs: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", PixelUI.font())
	l.add_theme_font_size_override("font_size", fs)
	return l


static func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(16)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 5)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	return sb


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 90)
	b.add_theme_font_override("font", PixelUI.font())
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_stylebox_override("normal", PixelUI.frame_style(PixelUI.WOOD))
	b.add_theme_stylebox_override("hover", PixelUI.frame_style(PixelUI.WOOD))
	b.add_theme_stylebox_override("pressed", PixelUI.frame_style(PixelUI.GOLD))
	b.add_theme_stylebox_override("disabled", PixelUI.frame_style(PixelUI.SLATE))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color("fff3dc"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color("ffe0a0"))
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
	var sx := (WorldGenerator.SPAWN_FROM + WorldGenerator.SPAWN_TO) / 2
	var ground := WorldGenerator.surface_y(w, sx) * TILE
	backdrop.scale = Vector2.ONE
	# верх экрана для параллакса считается как у Parallax2D: центр камеры минус половина окна без масштаба
	backdrop.setup(ground, w.seed, ground - Player.H / 2.0 + CAM_OFFSET_Y - get_viewport().get_visible_rect().size.y / 2.0)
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
	camera.offset = Vector2(0, CAM_OFFSET_Y)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = w.width * TILE
	camera.limit_bottom = w.height * TILE
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 10.0
	player.add_child(camera)
	camera.make_current()
	_add_lighting()
	view.update_view(player.position, _view_size())
	var hud := CanvasLayer.new()
	hud.layer = 5
	add_child(hud)
	touch = TouchControls.new()
	touch.screen_to_cell = screen_to_cell
	hud.add_child(touch)
	touch.jumped.connect(player.jump)
	touch.cell_held.connect(_on_cell_held)
	touch.cell_released.connect(_on_cell_released)
	_add_portrait(hud, w.seed)
	_autosave = Timer.new()
	_autosave.wait_time = AUTOSAVE_SEC
	_autosave.autostart = true
	_autosave.timeout.connect(save_now)
	add_child(_autosave)


## Портрет персонажа в пиксельной рамке и код мира, слева сверху.
func _add_portrait(hud: CanvasLayer, seed: int) -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(14, 12)
	row.add_theme_constant_override("separation", 12)
	hud.add_child(row)
	var frame := PanelContainer.new()
	var sb := PixelUI.frame_style(PixelUI.SLATE).duplicate() as StyleBoxTexture
	sb.set_content_margin_all(14)
	frame.add_theme_stylebox_override("panel", sb)
	row.add_child(frame)
	var face := TextureRect.new()
	var head := Player.frame_image(0).get_region(Rect2i(6, 1, 20, 20))
	head.resize(head.get_width() * 4, head.get_height() * 4, Image.INTERPOLATE_NEAREST)
	face.texture = ImageTexture.create_from_image(head)
	frame.add_child(face)
	# код мира в рамке того же стиля, что слоты
	var plate := PanelContainer.new()
	var psb := PixelUI.frame_style(PixelUI.SLATE).duplicate() as StyleBoxTexture
	psb.set_content_margin_all(14)
	psb.content_margin_left = 18
	psb.content_margin_right = 18
	psb.modulate_color = Color(1, 1, 1, 0.85)
	plate.add_theme_stylebox_override("panel", psb)
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var code := _label("Код мира\n%d" % seed, 20)
	code.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	plate.add_child(code)
	row.add_child(plate)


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


## Под землёй темнеет, вокруг персонажа тёплый свет.
func _add_lighting() -> void:
	_shade = CanvasModulate.new()
	add_child(_shade)
	_lamp = PointLight2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.25, Color(1, 1, 1, 0.92))
	g.add_point(0.55, Color(1, 1, 1, 0.45))
	g.add_point(0.8, Color(1, 1, 1, 0.12))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	_lamp.texture = tex
	_lamp.texture_scale = 1.4
	# тёплый, но почти белый: герой не перекрашивается
	_lamp.color = Color(1.0, 0.9, 0.76)
	player.add_child(_lamp)
	_update_lighting()


func _update_lighting() -> void:
	var c := camera.get_screen_center_position() if camera.is_inside_tree() else player.position
	var depth := c.y / TILE - view.surface_row(int(c.x / TILE))
	var dark := clampf((depth - 3.0) / 30.0, 0.0, 1.0)
	_shade.color = Color.WHITE.lerp(Color(0.09, 0.08, 0.13), dark)
	_lamp.energy = dark * 1.0
	_lamp.visible = dark > 0.01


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
	_update_lighting()
	_work_on_cell(delta)


func _on_cell_held(c: Vector2i) -> void:
	_held = true
	_held_cell = c
	_dig_progress = 0.0


func _on_cell_released() -> void:
	_held = false
	player.working = false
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
			player.face_toward(c.x * TILE + TILE / 2.0)
			player.use_hand()
		view.set_highlight(c, 0.0, reach and not body.has_point(c))
		return
	var id := world.get_block(c)
	var t := Blocks.dig_time(id)
	player.working = reach and id != Blocks.Id.AIR and t >= 0.0
	if player.working:
		player.face_toward(c.x * TILE + TILE / 2.0)
	if not reach or id == Blocks.Id.AIR or t < 0.0:
		_dig_progress = 0.0
		view.set_highlight(c, 0.0, reach and id == Blocks.Id.AIR)
		return
	if _dig_progress == 0.0:
		player.begin_mine(_mine_dir(body, c), t)
	_dig_progress += delta
	if _dig_progress >= t:
		_dig_progress = 0.0
		if WorldEdit.dig(world, body, c) != Blocks.Id.AIR:
			view.refresh_cell(c)
	view.set_highlight(c, _dig_progress / t, true)


## Где цель по высоте относительно героя (3 клетки роста): на уровне головы и выше —
## удар снизу вверх, на уровне груди — вперёд, у ног и ниже — вниз.
func _mine_dir(body: Rect2i, c: Vector2i) -> String:
	if c.y <= body.position.y:
		return "up"
	if c.y == body.position.y + 1:
		return "fwd"
	return "down"


func _view_size() -> Vector2:
	return get_viewport().get_visible_rect().size / ZOOM
