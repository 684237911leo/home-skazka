extends Node
## Собирает игру: мир, персонаж, камера, касания.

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


func _ready() -> void:
	RenderingServer.set_default_clear_color(SKY)
	start_world(WorldGenerator.generate(randi() % 1000000), Vector2.INF)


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
