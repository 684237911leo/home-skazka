class_name WorldView
extends Node2D
## Показывает WorldData. В сцене держит только чанки вокруг камеры
## (видимые плюс один по краю). Твёрдые блоки получают коллизию через TileSet.

const TILE := 16
const CHUNK := 32
const CHUNK_PX := TILE * CHUNK
## Фоновая стена из камня глубже стольких клеток под исходной поверхностью.
const BACK_STONE_DEPTH := 6

var world: WorldData
var _front: TileMapLayer
var _back: TileMapLayer
var _loaded := {}  # Vector2i -> true
## Исходная поверхность по колонкам: выше неё за пустой клеткой небо, ниже — стена.
var _surface := PackedInt32Array()
var _highlight_cell := Vector2i(-1, -1)
var _highlight_progress := 0.0
var _highlight_ok := false
var _edge_body: StaticBody2D


func setup(w: WorldData) -> void:
	world = w
	for c in _loaded.keys():
		_unload_chunk(c)
	_loaded.clear()
	if _front == null:
		var ts := _make_tileset()
		_back = TileMapLayer.new()
		_back.tile_set = ts
		_back.collision_enabled = false
		_back.z_index = -1
		add_child(_back)
		_front = TileMapLayer.new()
		_front.tile_set = ts
		add_child(_front)
	_place_edge_walls()
	_surface.resize(w.width)
	for x in w.width:
		_surface[x] = _first_solid(x)


## Чанки, которые надо держать в сцене для камеры в center_px с экраном size_px.
func visible_chunks(center_px: Vector2, size_px: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if world == null:
		return out
	var max_cx := ceili(world.width / float(CHUNK)) - 1
	var max_cy := ceili(world.height / float(CHUNK)) - 1
	var half := size_px / 2.0
	var x0 := clampi(floori((center_px.x - half.x) / CHUNK_PX) - 1, 0, max_cx)
	var x1 := clampi(floori((center_px.x + half.x) / CHUNK_PX) + 1, 0, max_cx)
	var y0 := clampi(floori((center_px.y - half.y) / CHUNK_PX) - 1, 0, max_cy)
	var y1 := clampi(floori((center_px.y + half.y) / CHUNK_PX) + 1, 0, max_cy)
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			out.append(Vector2i(cx, cy))
	return out


## Подгружает нужные чанки и выгружает остальные. Зовётся каждый кадр.
func update_view(center_px: Vector2, size_px: Vector2) -> void:
	var need := visible_chunks(center_px, size_px)
	var keep := {}
	for c in need:
		keep[c] = true
		if not _loaded.has(c):
			_load_chunk(c)
	for c in _loaded.keys():
		if not keep.has(c):
			_unload_chunk(c)


## Клетка изменилась в данных: перерисовать, если её чанк в сцене.
func refresh_cell(c: Vector2i) -> void:
	if world == null or not world.in_bounds(c):
		return
	if _loaded.has(Vector2i(c.x / CHUNK, c.y / CHUNK)):
		_draw_cell(c)


func cell_at(world_px: Vector2) -> Vector2i:
	return Vector2i(floori(world_px.x / TILE), floori(world_px.y / TILE))


## Рамка и полоска прогресса над клеткой под пальцем. ok=false — красная рамка.
func set_highlight(c: Vector2i, progress: float, ok: bool) -> void:
	_highlight_cell = c
	_highlight_progress = progress
	_highlight_ok = ok
	queue_redraw()


func clear_highlight() -> void:
	set_highlight(Vector2i(-1, -1), 0.0, false)


func _draw() -> void:
	if _highlight_cell.x < 0:
		return
	var r := Rect2(Vector2(_highlight_cell * TILE), Vector2(TILE, TILE))
	var col := Color(1, 1, 1, 0.9) if _highlight_ok else Color(1, 0.3, 0.3, 0.9)
	draw_rect(r, col, false, 1.0)
	if _highlight_progress > 0.0:
		var p := Rect2(r.position + Vector2(1, TILE - 3), Vector2((TILE - 2) * _highlight_progress, 2))
		draw_rect(p, Color(1, 0.9, 0.3))


func _load_chunk(ch: Vector2i) -> void:
	_loaded[ch] = true
	var x0 := ch.x * CHUNK
	var y0 := ch.y * CHUNK
	for y in range(y0, mini(y0 + CHUNK, world.height)):
		for x in range(x0, mini(x0 + CHUNK, world.width)):
			_draw_cell(Vector2i(x, y))


func _unload_chunk(ch: Vector2i) -> void:
	_loaded.erase(ch)
	var x0 := ch.x * CHUNK
	var y0 := ch.y * CHUNK
	for y in range(y0, y0 + CHUNK):
		for x in range(x0, x0 + CHUNK):
			_front.erase_cell(Vector2i(x, y))
			_back.erase_cell(Vector2i(x, y))


func _draw_cell(c: Vector2i) -> void:
	var id := world.get_block(c)
	if id == Blocks.Id.AIR:
		_front.erase_cell(c)
	else:
		_front.set_cell(c, 0, Vector2i(id, 0))
	# Стена нужна только там, где блок не закрывает её целиком.
	if (id == Blocks.Id.AIR or id == Blocks.Id.LEAVES or id == Blocks.Id.WOOD) and c.y > _surface[c.x]:
		var kind := PixelArt.Back.STONE if c.y > _surface[c.x] + BACK_STONE_DEPTH else PixelArt.Back.DIRT
		_back.set_cell(c, 0, Vector2i(kind, 1))
	else:
		_back.erase_cell(c)


func _first_solid(x: int) -> int:
	for y in world.height:
		if Blocks.is_solid(world.get_block(Vector2i(x, y))):
			return y
	return world.height


func _make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	var src := TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(PixelArt.make_atlas())
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)
	var h := TILE / 2.0
	var square := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	for id in range(1, Blocks.Id.size()):
		var coords := Vector2i(id, 0)
		src.create_tile(coords)
		if Blocks.is_solid(id):
			var data := src.get_tile_data(coords, 0)
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, square)
	for b in PixelArt.Back.size():
		src.create_tile(Vector2i(b, 1))
	return ts


## Невидимые стены по бокам карты: за край не уйти.
func _place_edge_walls() -> void:
	if _edge_body == null:
		_edge_body = StaticBody2D.new()
		add_child(_edge_body)
		for i in 2:
			var shape := CollisionShape2D.new()
			shape.shape = RectangleShape2D.new()
			_edge_body.add_child(shape)
	var size := Vector2(TILE, world.height * TILE * 2)
	var xs := [-TILE / 2.0, world.width * TILE + TILE / 2.0]
	for i in 2:
		var s: CollisionShape2D = _edge_body.get_child(i)
		(s.shape as RectangleShape2D).size = size
		s.position = Vector2(xs[i], world.height * TILE / 2.0)
