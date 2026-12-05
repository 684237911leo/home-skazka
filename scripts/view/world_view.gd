class_name WorldView
extends Node2D
## Показывает WorldData. В сцене держит только чанки вокруг камеры
## (видимые плюс один по краю). Твёрдые блоки получают коллизию через TileSet.

const TILE := 16
const CHUNK := 32
const CHUNK_PX := TILE * CHUNK
## Фоновая стена из камня глубже стольких клеток под исходной поверхностью.
const BACK_STONE_DEPTH := 6

## Рисунки блоков — атласы художника (tools/art/blocks_terrain.py), автотайл 47-blob.
const Blob := preload("res://scripts/view/blob47.gd")
const BLOCK_DIR := "res://assets/sprites/blocks/"
## Атласы 47-blob: имя файла -> номер источника в TileSet.
const ART_SOURCES := {"grass": 10, "dirt": 11, "stone": 12, "sand": 13, "planks": 14, "cave_wall": 15}
const ORE_SOURCE := 16
## Какой атлас рисует блок. Руда — камень плюс слой самородков (строка ORE_ROW).
const BLOCK_ART := {
	Blocks.Id.GRASS: "grass", Blocks.Id.DIRT: "dirt", Blocks.Id.STONE: "stone",
	Blocks.Id.COAL: "stone", Blocks.Id.IRON: "stone",
}
const ORE_ROW := {Blocks.Id.COAL: 0, Blocks.Id.IRON: 1}
const ORE_VARIANTS := 4

var world: WorldData
## Коллизия твёрдых блоков (сам не виден, рисует _blocks).
var _front: TileMapLayer
var _blocks: TileMapLayer
var _back: TileMapLayer
var _edges: TileMapLayer
var _deco: TileMapLayer
var _leaves: TileMapLayer
var _props: TileMapLayer
var _ore: TileMapLayer
var _shade: TileMapLayer
## Слабое свечение руды: копия рудного слоя в своём слое холста, где нет затемнения глубины.
var _ore_glow: TileMapLayer
var _cracks: Array[ImageTexture] = []
var _loaded := {}  # Vector2i -> true
## Исходная поверхность по колонкам: выше неё за пустой клеткой небо, ниже — стена.
var _surface := PackedInt32Array()
var _highlight_cell := Vector2i(-1, -1)
var _highlight_progress := 0.0
var _highlight_ok := false
var _edge_body: StaticBody2D
## Деревья целиком: основание ствола -> {"sprite", "info"}.
var _trees := {}
## Клетки (ствол и листва), которые рисует дерево, -> основание.
var _tree_cells := {}
var _tree_queue: Array[Vector2i] = []
var _tree_layer: Node2D


func setup(w: WorldData) -> void:
	world = w
	for c in _loaded.keys():
		_unload_chunk(c)
	_loaded.clear()
	for b in _trees.keys():
		_remove_tree(b, false)
	_tree_queue.clear()
	if _front == null:
		var ts := _make_tileset()
		# порядок слоёв = порядок отрисовки
		_back = _layer(ts, false)
		_front = _layer(ts, true)
		_front.self_modulate = Color(1, 1, 1, 0)
		_blocks = _layer(ts, false)
		_shade = _layer(ts, false)
		_ore = _layer(ts, false)
		_edges = _layer(ts, false)
		_deco = _layer(ts, false)
		_props = _layer(ts, false)
		_leaves = _layer(ts, false)
		_tree_layer = Node2D.new()
		add_child(_tree_layer)
		var glow_canvas := CanvasLayer.new()
		glow_canvas.layer = 1
		glow_canvas.follow_viewport_enabled = true
		add_child(glow_canvas)
		_ore_glow = TileMapLayer.new()
		_ore_glow.tile_set = ts
		_ore_glow.modulate = Color(1, 1, 1, 0.3)
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_ore_glow.material = mat
		glow_canvas.add_child(_ore_glow)
		var cracks: Image = (load(BLOCK_DIR + "cracks.png") as Texture2D).get_image()
		for i in 4:
			_cracks.append(ImageTexture.create_from_image(cracks.get_region(Rect2i(i * TILE, 0, TILE, TILE))))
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
	# одно дерево за кадр, чтобы не было рывков
	while not _tree_queue.is_empty():
		var b: Vector2i = _tree_queue.pop_front()
		if _loaded.has(_chunk_of(b)) and not _trees.has(b):
			_build_tree(b)
			break


## Построить все деревья из очереди сразу (для снимков и тестов).
func flush_trees() -> void:
	while not _tree_queue.is_empty():
		var b: Vector2i = _tree_queue.pop_front()
		if _loaded.has(_chunk_of(b)) and not _trees.has(b):
			_build_tree(b)


func tree_count() -> int:
	return _trees.size()


## Клетка изменилась в данных: перерисовать, если её чанк в сцене.
## Соседи тоже: у них меняются края, тени и украшения.
func refresh_cell(c: Vector2i) -> void:
	if world == null:
		return
	# деревья, задетые правкой, перестраиваются целиком
	var touched: Array[Vector2i] = []
	for b in _trees.keys():
		var info: Dictionary = _trees[b]["info"]
		if (info["bbox"] as Rect2i).grow(1).has_point(c):
			touched.append(b)
	for b in touched:
		_remove_tree(b, true)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			if world.in_bounds(n) and _loaded.has(_chunk_of(n)):
				_draw_cell(n)
	_update_shade(Rect2i(c - Vector2i(SHADE_REACH, SHADE_REACH), Vector2i.ONE * (SHADE_REACH * 2 + 1)))
	# основания стволов рядом: старые, новые (если выкопали низ ствола)
	for b in touched:
		_try_tree(b)
	for dy in range(-2, 3):
		for dx in range(-1, 2):
			_try_tree(c + Vector2i(dx, dy))
	flush_trees()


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
			var c := Vector2i(x, y)
			_draw_cell(c)
			if world.get_block(c) == Blocks.Id.WOOD and world.get_block(c + Vector2i.DOWN) != Blocks.Id.WOOD:
				_tree_queue.append(c)
	_update_shade(Rect2i(x0, y0, CHUNK, CHUNK))


func _unload_chunk(ch: Vector2i) -> void:
	_loaded.erase(ch)
	for b in _trees.keys():
		if _chunk_of(b) == ch:
			_remove_tree(b, true)
	var x0 := ch.x * CHUNK
	var y0 := ch.y * CHUNK
	for y in range(y0, y0 + CHUNK):
		for x in range(x0, x0 + CHUNK):
			var c := Vector2i(x, y)
			for l in [_front, _blocks, _back, _edges, _deco, _leaves, _props, _ore, _shade, _ore_glow]:
				l.erase_cell(c)


const LEAF_SOURCE := 1


func _chunk_of(c: Vector2i) -> Vector2i:
	return Vector2i(floori(c.x / float(CHUNK)), floori(c.y / float(CHUNK)))


func _try_tree(b: Vector2i) -> void:
	if world.in_bounds(b) and not _trees.has(b) and _loaded.has(_chunk_of(b)) \
			and world.get_block(b) == Blocks.Id.WOOD and world.get_block(b + Vector2i.DOWN) != Blocks.Id.WOOD:
		if not _tree_queue.has(b):
			_tree_queue.append(b)


func _build_tree(b: Vector2i) -> void:
	var info := TreeArt.collect(world, b)
	if info.is_empty() or (info["leaves"] as Array).is_empty():
		return  # голый столб из брёвен остаётся блоками
	var sp := TreeArt.build(info, world.seed)
	_tree_layer.add_child(sp)
	_trees[b] = {"sprite": sp, "info": info}
	for q in info["trunk"] + info["leaves"]:
		_tree_cells[q] = b
		if _loaded.has(_chunk_of(q)):
			_draw_cell(q)


func _remove_tree(b: Vector2i, redraw: bool) -> void:
	var t: Dictionary = _trees.get(b, {})
	if t.is_empty():
		return
	_trees.erase(b)
	(t["sprite"] as Node).queue_free()
	var info: Dictionary = t["info"]
	for q in info["trunk"] + info["leaves"]:
		if _tree_cells.get(q) == b:
			_tree_cells.erase(q)
			if redraw and _loaded.has(_chunk_of(q)):
				_draw_cell(q)


func _draw_cell(c: Vector2i) -> void:
	var id := world.get_block(c)
	var art: String = BLOCK_ART.get(id, "")
	# Коллизия — у всех твёрдых; рисунок — атлас художника или старый атлас.
	if Blocks.is_solid(id):
		_front.set_cell(c, 0, Vector2i(id, PixelArt.ROW_BLOCKS))
	else:
		_front.erase_cell(c)
	if id == Blocks.Id.AIR or id == Blocks.Id.LEAVES or (id == Blocks.Id.WOOD and _tree_cells.has(c)):
		# ствол дерева рисует само дерево (брёвна не твёрдые, коллизии у них нет)
		_blocks.erase_cell(c)
	elif art != "":
		_blocks.set_cell(c, ART_SOURCES[art], Blob.coords(c, _blob_mask(c)))
	else:
		_blocks.set_cell(c, _src_for(id), _front_coords(c, id))
	if ORE_ROW.has(id):
		var oc := Vector2i(_hash(c) % ORE_VARIANTS, ORE_ROW[id])
		_ore.set_cell(c, ORE_SOURCE, oc)
		_ore_glow.set_cell(c, ORE_SOURCE, oc)
	else:
		_ore.erase_cell(c)
		_ore_glow.erase_cell(c)
	# Края в пустоту — только у блоков без атласа художника (у атласа грани свои).
	var edge := 0
	if art == "" and id != Blocks.Id.AIR and id != Blocks.Id.LEAVES and not _tree_cells.has(c):
		edge = _open_mask(c, id)
	_set_or_erase(_edges, c, edge, PixelArt.ROW_EDGES)
	# Крона: листва и ствол внутри кроны рисуются крупными пушистыми шарами.
	var leafy := id == Blocks.Id.LEAVES
	if id == Blocks.Id.WOOD:
		leafy = world.get_block(c + Vector2i.LEFT) == Blocks.Id.LEAVES and world.get_block(c + Vector2i.RIGHT) == Blocks.Id.LEAVES
	if leafy and not _tree_cells.has(c):
		var v := _hash(c) % PixelArt.LEAF_VARIANTS
		_leaves.set_cell(c, LEAF_SOURCE, Vector2i(_open_mask(c, Blocks.Id.LEAVES), v))
	else:
		_leaves.erase_cell(c)
	# Фоновая стена ниже исходной поверхности, где блок её не закрывает.
	var see_back := id == Blocks.Id.AIR or id == Blocks.Id.LEAVES or id == Blocks.Id.WOOD
	if see_back and c.y > _surface[c.x]:
		# стена пещеры: маска — твёрдые соседи перед стеной, от них на неё падает тень
		_back.set_cell(c, ART_SOURCES["cave_wall"], Blob.coords(c, _blob_mask(c)))
	else:
		_back.erase_cell(c)
	# Травинки, цветы, кусты и грибы над дёрном (спрайты художника, только украшение).
	_props.erase_cell(c)
	_deco.erase_cell(c)
	if id == Blocks.Id.AIR and world.get_block(c + Vector2i.DOWN) == Blocks.Id.GRASS:
		var k := _small_for(c)
		if k >= 0:
			_props.set_cell(c, SMALL_SOURCE + k, Vector2i.ZERO)


const TERRAIN_SOURCE := 3
const BACK_SOURCE := 4
## Насколько далеко от пустоты темнеет толща блоков.
const SHADE_REACH := 4


func _src_for(id: int) -> int:
	return TERRAIN_SOURCE if id in [Blocks.Id.DIRT, Blocks.Id.GRASS, Blocks.Id.STONE, Blocks.Id.COAL, Blocks.Id.IRON] else 0


func _front_coords(c: Vector2i, id: int) -> Vector2i:
	var t := PixelArt.TERRAIN
	match id:
		Blocks.Id.DIRT, Blocks.Id.GRASS:
			return Vector2i(posmod(c.x, t), posmod(c.y, t))
		Blocks.Id.STONE, Blocks.Id.COAL, Blocks.Id.IRON:
			return Vector2i(t + posmod(c.x, t), posmod(c.y, t))
	return Vector2i(id, _variant_row(c, id))


## Затемнение толщи: чем дальше блок от пустоты и чем глубже под поверхностью,
## тем темнее. Расстояние до пустоты считается двумя проходами по области с запасом.
func _update_shade(r: Rect2i) -> void:
	var m := SHADE_REACH
	var big := r.grow(m)
	var w := big.size.x
	var h := big.size.y
	var dist := PackedInt32Array()
	dist.resize(w * h)
	for y in h:
		for x in w:
			var c := big.position + Vector2i(x, y)
			var solid := Blocks.is_solid(world.get_block(c)) if world.in_bounds(c) else true
			dist[y * w + x] = m if solid else 0
	for y in h:
		for x in w:
			var i := y * w + x
			if x > 0:
				dist[i] = mini(dist[i], dist[i - 1] + 1)
			if y > 0:
				dist[i] = mini(dist[i], dist[i - w] + 1)
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			if x < w - 1:
				dist[i] = mini(dist[i], dist[i + 1] + 1)
			if y < h - 1:
				dist[i] = mini(dist[i], dist[i + w] + 1)
	for y in range(m, h - m):
		for x in range(m, w - m):
			var c := big.position + Vector2i(x, y)
			if not world.in_bounds(c) or not _loaded.has(_chunk_of(c)):
				continue
			var d := dist[y * w + x]
			if d <= 0:
				_shade.erase_cell(c)
				continue
			var depth := c.y - _surface[c.x]
			# под дёрном за 2–3 блока заметно темнеет, дальше вглубь ещё немного
			var a: float = [0.0, 0.0, 0.12, 0.24, 0.36][mini(d, 4)] \
				+ (clampf((depth - 1) / 3.0, 0.0, 1.0) * 0.18 + clampf((depth - 4) / 40.0, 0.0, 1.0) * 0.18) * (0.5 if d <= 1 else 1.0)
			var k := clampi(int(round(a / PixelArt.SHADE_MAX * (PixelArt.SHADE_LEVELS - 1))), 0, PixelArt.SHADE_LEVELS - 1)
			if k == 0:
				_shade.erase_cell(c)
			else:
				_shade.set_cell(c, 0, Vector2i(k, PixelArt.ROW_SHADE))


## Мелкие растения художника: имя файла и есть ли кадры покачивания (_sway1/_sway2).
const SMALL_DIR := "res://assets/sprites/plants/small/"
const SMALL := [
	["grass_1", true], ["grass_2", true], ["grass_3", true], ["grass_4", true], ["grass_5", true], ["grass_6", true],
	["flower_red", true], ["flower_yellow", true], ["flower_white", true], ["flower_purple", true],
	["bush_small", false], ["bush_wide", false], ["berry_bush_full", false],
	["mushroom_red", false], ["mushroom_brown", false], ["mushroom_red_group", false], ["mushroom_brown_group", false],
]
const SMALL_SOURCE := 20
const SWAY_FRAME := 0.45


## Какое мелкое растение стоит в клетке над дёрном: индекс в SMALL или -1.
func _small_for(c: Vector2i) -> int:
	var h := _hash(c + Vector2i(31, 7)) % 100
	var v := _hash(c + Vector2i(5, 3))
	if h < 12:
		# крупное: не вплотную к крупному слева
		var left := c + Vector2i.LEFT
		if world.get_block(left) == Blocks.Id.AIR and world.get_block(left + Vector2i.DOWN) == Blocks.Id.GRASS \
				and _hash(left + Vector2i(31, 7)) % 100 < 12:
			return 6 + v % 6  # рядом с кустом — цветок или трава
		if h < 7:
			var right := c + Vector2i.RIGHT
			var wide_ok := world.get_block(right) == Blocks.Id.AIR and world.get_block(left) == Blocks.Id.AIR
			return 11 if wide_ok and v % 2 == 0 else 10
		if h < 9:
			return 12
		return 13 + v % 4
	if h < 26:
		return 6 + v % 4
	if h < 75:
		return v % 6
	return -1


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


## Маска 47-blob: какие из 8 соседей твёрдые (за краем карты — твёрдо).
func _blob_mask(c: Vector2i) -> int:
	var m := 0
	for d in Blob.DIRS:
		var n: Vector2i = c + d[0]
		if not world.in_bounds(n) or Blocks.is_solid(world.get_block(n)):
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
	for v in 6:
		src.create_tile(Vector2i(v, PixelArt.ROW_ORE))
	for v in PixelArt.CAP_VARIANTS:
		src.create_tile(Vector2i(v, PixelArt.ROW_CAP))
	for k in PixelArt.SHADE_LEVELS:
		src.create_tile(Vector2i(k, PixelArt.ROW_SHADE))
	var terrain := TileSetAtlasSource.new()
	terrain.texture = ImageTexture.create_from_image(PixelArt.make_terrain_atlas())
	terrain.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(terrain, TERRAIN_SOURCE)
	for y in PixelArt.TERRAIN:
		for x in PixelArt.TERRAIN * 2:
			terrain.create_tile(Vector2i(x, y))
			var data := terrain.get_tile_data(Vector2i(x, y), 0)
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, square)
	var back := TileSetAtlasSource.new()
	back.texture = ImageTexture.create_from_image(PixelArt.make_back_terrain_atlas())
	back.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(back, BACK_SOURCE)
	for y in PixelArt.TERRAIN:
		for x in PixelArt.TERRAIN * PixelArt.Back.size():
			back.create_tile(Vector2i(x, y))
	# Атласы блоков художника: 64 места в поле 8×8 × 47 масок, без коллизии.
	for art: String in ART_SOURCES:
		var a := TileSetAtlasSource.new()
		a.texture = load(BLOCK_DIR + art + ".png")
		a.texture_region_size = Vector2i(TILE, TILE)
		ts.add_source(a, ART_SOURCES[art])
		for y in Blob.ROWS:
			for x in Blob.COLS:
				a.create_tile(Vector2i(x, y))
	var ores := TileSetAtlasSource.new()
	ores.texture = load(BLOCK_DIR + "ores.png")
	ores.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(ores, ORE_SOURCE)
	for y in 5:
		for x in ORE_VARIANTS:
			ores.create_tile(Vector2i(x, y))
	# Листва 32×32: картинка больше клетки и рисуется по её центру.
	var leaves := TileSetAtlasSource.new()
	leaves.texture = ImageTexture.create_from_image(PixelArt.make_leaf_atlas())
	leaves.texture_region_size = Vector2i(PixelArt.LEAF_SIZE, PixelArt.LEAF_SIZE)
	ts.add_source(leaves, LEAF_SOURCE)
	for v in PixelArt.LEAF_VARIANTS:
		for m in 16:
			leaves.create_tile(Vector2i(m, v))
	# Мелкие растения: по источнику на спрайт, покачивание — анимация тайла
	# (кадры: основной, sway1, основной, sway2) со случайным стартом.
	for k in SMALL.size():
		var name: String = SMALL[k][0]
		var img: Image = (load(SMALL_DIR + name + ".png") as Texture2D).get_image()
		var frames: Array[Image] = [img]
		if SMALL[k][1]:
			var s1: Image = (load(SMALL_DIR + name + "_sway1.png") as Texture2D).get_image()
			var s2: Image = (load(SMALL_DIR + name + "_sway2.png") as Texture2D).get_image()
			frames = [img, s1, img, s2]
		var fw := img.get_width()
		var fh := img.get_height()
		var strip := Image.create(fw * frames.size(), fh, false, Image.FORMAT_RGBA8)
		for f in frames.size():
			var fr := frames[f]
			fr.convert(Image.FORMAT_RGBA8)
			strip.blit_rect(fr, Rect2i(0, 0, fw, fh), Vector2i(f * fw, 0))
		var a := TileSetAtlasSource.new()
		a.texture = ImageTexture.create_from_image(strip)
		a.texture_region_size = Vector2i(TILE, TILE)
		ts.add_source(a, SMALL_SOURCE + k)
		a.create_tile(Vector2i.ZERO, Vector2i(fw / TILE, fh / TILE))
		if frames.size() > 1:
			a.set_tile_animation_columns(Vector2i.ZERO, frames.size())
			a.set_tile_animation_frames_count(Vector2i.ZERO, frames.size())
			a.set_tile_animation_mode(Vector2i.ZERO, TileSetAtlasSource.TILE_ANIMATION_MODE_RANDOM_START_TIMES)
			for f in frames.size():
				a.set_tile_animation_frame_duration(Vector2i.ZERO, f, SWAY_FRAME * (1.6 if f % 2 == 0 else 1.0))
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
