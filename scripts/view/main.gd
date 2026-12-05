extends Node
## Собирает игру: мир, персонаж, камера.

const TILE := 16
const ZOOM := 2.0
const SKY := Color(0.55, 0.75, 0.95)

var world: WorldData
var view: WorldView
var player: Player
var camera: Camera2D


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


func spawn_point() -> Vector2:
	var x := (WorldGenerator.SPAWN_FROM + WorldGenerator.SPAWN_TO) / 2
	var y := WorldGenerator.surface_y(world, x)
	return Vector2(x * TILE + TILE / 2.0, y * TILE - Player.H / 2.0 - 1.0)


func _process(_delta: float) -> void:
	if player == null:
		return
	player.move_input = Input.get_axis("ui_left", "ui_right")
	if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("ui_up"):
		player.jump()
	view.update_view(camera.get_screen_center_position(), _view_size())


func _view_size() -> Vector2:
	return get_viewport().get_visible_rect().size / ZOOM
