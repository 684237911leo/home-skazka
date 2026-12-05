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
var _shadow: TileMapLayer
var _edges: TileMapLayer
var _deco: TileMapLayer
var _overhang: TileMapLayer
var _leaves: TileMapLayer
var _props: TileMapLayer
var _cracks: Array[ImageTexture] = []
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
		# порядок слоёв = порядок отрисовки
		_back = _layer(ts, false)
		_shadow = _layer(ts, false)
		_front = _layer(ts, true)
		_edges = _layer(ts, false)
		_overhang = _layer(ts, false)
		_deco = _layer(ts, false)
		_props = _layer(ts, false)
		_leaves = _layer(ts, false)
		for i in 4:
			_cracks.append(ImageTexture.create_from_image(PixelArt.make_crack_image(i)))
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
## Соседи тоже: у них меняются края, тени и украшения.
func refresh_cell(c: Vector2i) -> void:
	if world == null:
		return
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			if world.in_bounds(n) and _loaded.has(Vector2i(n.x / CHUNK, n.y / CHUNK)):
				_draw_cell(n)


## Исходная поверхность колонки (строка первого твёрдого блока при загрузке мира).
func surface_row(x: int) -> int:
	return _surface[clampi(x, 0, _surface.size() - 1)]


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
	var o := Vector2(_highlight_cell * TILE)
	if _highlight_progress > 0.0:
		var stage := clampi(int(_highlight_progress * 4.0), 0, 3)
		draw_texture(_cracks[stage], o)
	# уголки-скобки вокруг клетки
	var col := Color(1, 1, 1, 0.95) if _highlight_ok else Color(1, 0.35, 0.3, 0.95)
	var sh := Color(0, 0, 0, 0.5)
	var a := 4.0
	for pass_i in 2:
		var c := sh if pass_i == 0 else col
		var off := Vector2(0.5, 0.5) if pass_i == 0 else Vector2.ZERO
		var lo := o - Vector2(1, 1) + off
		var hi := o + Vector2(TILE + 1, TILE + 1) + off
		for corner in [[lo, Vector2(1, 1)], [Vector2(hi.x, lo.y), Vector2(-1, 1)],
				[Vector2(lo.x, hi.y), Vector2(1, -1)], [hi, Vector2(-1, -1)]]:
			var p: Vector2 = corner[0]
			var d: Vector2 = corner[1]
			draw_line(p, p + Vector2(d.x * a, 0), c, 1.0)
			draw_line(p, p + Vector2(0, d.y * a), c, 1.0)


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
			var c := Vector2i(x, y)
			for l in [_front, _back, _shadow, _edges, _deco, _overhang, _leaves, _props]:
				l.erase_cell(c)


const LEAF_SOURCE := 1


func _draw_cell(c: Vector2i) -> void:
	var id := world.get_block(c)
	# Сам блок (у земли, камня и дёрна три рисунка вперемешку).
	if id == Blocks.Id.AIR or id == Blocks.Id.LEAVES:
		_front.erase_cell(c)
	else:
		_front.set_cell(c, 0, Vector2i(id, _variant_row(c, id)))
	# Края, открытые в пустоту. У дёрна сверху травинки, а не обводка.
	var edge := 0
	if id != Blocks.Id.AIR and id != Blocks.Id.LEAVES:
		edge = _open_mask(c, id)
		if id == Blocks.Id.GRASS:
			edge &= ~PixelArt.EDGE_UP
	_set_or_erase(_edges, c, edge, PixelArt.ROW_EDGES)
	var hang := edge & (PixelArt.EDGE_LEFT | PixelArt.EDGE_RIGHT) if id == Blocks.Id.GRASS else 0
	_set_or_erase(_overhang, c, hang, PixelArt.ROW_OVERHANG)
	# Крона: листва и ствол внутри кроны рисуются крупными пушистыми шарами.
	var leafy := id == Blocks.Id.LEAVES
	if id == Blocks.Id.WOOD:
		leafy = world.get_block(c + Vector2i.LEFT) == Blocks.Id.LEAVES and world.get_block(c + Vector2i.RIGHT) == Blocks.Id.LEAVES
	if leafy:
		var v := _hash(c) % PixelArt.LEAF_VARIANTS
		_leaves.set_cell(c, LEAF_SOURCE, Vector2i(_open_mask(c, Blocks.Id.LEAVES), v))
	else:
		_leaves.erase_cell(c)
	# Фоновая стена ниже исходной поверхности, где блок её не закрывает.
	var see_back := id == Blocks.Id.AIR or id == Blocks.Id.LEAVES or id == Blocks.Id.WOOD
	if see_back and c.y > _surface[c.x]:
		_back.set_cell(c, 0, Vector2i(_back_kind(c), PixelArt.ROW_BACK))
		_set_or_erase(_shadow, c, _solid_mask(c), PixelArt.ROW_SHADOW)
	else:
		_back.erase_cell(c)
		_shadow.erase_cell(c)
	# Травинки, цветы, кусты и камни над дёрном (только украшение, не блоки).
	_props.erase_cell(c)
	if id == Blocks.Id.AIR and world.get_block(c + Vector2i.DOWN) == Blocks.Id.GRASS:
		var r := _hash(c) % 100
		var prop := _prop_for(c, r)
		if prop >= 0:
			_props.set_cell(c, PROP_SOURCE, Vector2i(prop, 0))
		if r < 16:
			_deco.set_cell(c, 0, Vector2i(5 + r % 5, PixelArt.ROW_DECO))
			return
		if r < 90:
			_deco.set_cell(c, 0, Vector2i(r % 5, PixelArt.ROW_DECO))
			return
	_deco.erase_cell(c)


const PROP_SOURCE := 2


## Крупное украшение для клетки над дёрном или -1. Не ставится вплотную к другому.
func _prop_for(c: Vector2i, r: int) -> int:
	var h := _hash(c + Vector2i(31, 7)) % 100
	if h >= 22:
		return -1
	# у левого соседа уже есть крупное — пропускаем, чтобы не слипались
	var left := c + Vector2i.LEFT
	if world.get_block(left) == Blocks.Id.AIR and world.get_block(left + Vector2i.DOWN) == Blocks.Id.GRASS \
			and _hash(left + Vector2i(31, 7)) % 100 < 22:
		return -1
	if h < 8:
		return PixelArt.Prop.BUSH
	if h < 12:
		return PixelArt.Prop.BUSH_FLOWERS
	if h < 16:
		return PixelArt.Prop.BUSH_SMALL
	if h < 19:
		return PixelArt.Prop.BOULDER
	return PixelArt.Prop.MUSHROOM


func _hash(c: Vector2i) -> int:
	return absi(hash(Vector2i(c.x * 7919 + world.seed, c.y)))


func _variant_row(c: Vector2i, id: int) -> int:
	if id == Blocks.Id.WOOD:
		return PixelArt.ROW_BLOCKS
	return [PixelArt.ROW_BLOCKS, PixelArt.ROW_VARIANT_1, PixelArt.ROW_VARIANT_2][_hash(c) % 3]


func _set_or_erase(layer: TileMapLayer, c: Vector2i, mask: int, row: int) -> void:
	if mask == 0:
		layer.erase_cell(c)
	else:
		layer.set_cell(c, 0, Vector2i(mask, row))


const _DIRS := [[Vector2i.UP, PixelArt.EDGE_UP], [Vector2i.RIGHT, PixelArt.EDGE_RIGHT],
	[Vector2i.DOWN, PixelArt.EDGE_DOWN], [Vector2i.LEFT, PixelArt.EDGE_LEFT]]


## Стороны, где сосед не твёрдый и не того же типа.
func _open_mask(c: Vector2i, id: int) -> int:
	var m := 0
	for d in _DIRS:
		var n := world.get_block(c + d[0])
		var open: bool = n == Blocks.Id.AIR if id == Blocks.Id.LEAVES else n != id and not Blocks.is_solid(n)
		if open:
			m |= d[1]
	return m


func _solid_mask(c: Vector2i) -> int:
	var m := 0
	for d in _DIRS:
		if Blocks.is_solid(world.get_block(c + d[0])):
			m |= d[1]
	return m


func _back_kind(c: Vector2i) -> int:
	if c.y <= _surface[c.x] + BACK_STONE_DEPTH:
		return PixelArt.Back.DIRT
	if c.y >= WorldGenerator.DEEP_FROM:
		return PixelArt.Back.STONE_ABYSS
	if c.y >= WorldGenerator.IRON_FROM:
		return PixelArt.Back.STONE_DEEP
	return PixelArt.Back.STONE


func _layer(ts: TileSet, collide: bool) -> TileMapLayer:
	var l := TileMapLayer.new()
	l.tile_set = ts
	l.collision_enabled = collide
	add_child(l)
	return l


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
	for row in [PixelArt.ROW_BLOCKS, PixelArt.ROW_VARIANT_1, PixelArt.ROW_VARIANT_2]:
		for id in range(1, Blocks.Id.size()):
			var coords := Vector2i(id, row)
			src.create_tile(coords)
			if Blocks.is_solid(id):
				var data := src.get_tile_data(coords, 0)
				data.add_collision_polygon(0)
				data.set_collision_polygon_points(0, 0, square)
	for b in PixelArt.Back.size():
		src.create_tile(Vector2i(b, PixelArt.ROW_BACK))
	for m in range(1, 16):
		src.create_tile(Vector2i(m, PixelArt.ROW_EDGES))
		src.create_tile(Vector2i(m, PixelArt.ROW_SHADOW))
		src.create_tile(Vector2i(m, PixelArt.ROW_OVERHANG))
	for d in PixelArt.DECO_COUNT:
		src.create_tile(Vector2i(d, PixelArt.ROW_DECO))
	# Листва 32×32: картинка больше клетки и рисуется по её центру.
	var leaves := TileSetAtlasSource.new()
	leaves.texture = ImageTexture.create_from_image(PixelArt.make_leaf_atlas())
	leaves.texture_region_size = Vector2i(PixelArt.LEAF_SIZE, PixelArt.LEAF_SIZE)
	ts.add_source(leaves, LEAF_SOURCE)
	for v in PixelArt.LEAF_VARIANTS:
		for m in 16:
			leaves.create_tile(Vector2i(m, v))
	var props := TileSetAtlasSource.new()
	props.texture = ImageTexture.create_from_image(PixelArt.make_prop_atlas())
	props.texture_region_size = Vector2i(PixelArt.PROP_SIZE, PixelArt.PROP_SIZE)
	ts.add_source(props, PROP_SOURCE)
	for k in PixelArt.Prop.size():
		props.create_tile(Vector2i(k, 0))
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
