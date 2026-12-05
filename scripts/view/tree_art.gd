class_name TreeArt
extends RefCounted
## Дерево собирается из спрайтов художника (assets/sprites/plants/trees, trees.json):
## основание с корнями, ствол по клеткам снизу вверх в порядке из поля order,
## верх ствола и крона, привязанная якорем к середине верхнего края тайла top.
## Блоки WOOD и LEAVES остаются в данных мира; дерево рисуется поверх них.

const TILE := 16
const DIR := "res://assets/sprites/plants/trees/"
## Доли пород: дуб, сосна, яблоня (GDD: первая версия — дуб, сосна, яблоня).
const KINDS := [["oak", 55], ["pine", 30], ["apple", 15]]

static var _meta := {}
static var _tex := {}


## Найти дерево по клетке ствола у земли. {} — если это не основание ствола.
static func collect(w: WorldData, base: Vector2i) -> Dictionary:
	if w.get_block(base) != Blocks.Id.WOOD or w.get_block(base + Vector2i.UP * -1) == Blocks.Id.WOOD:
		return {}
	var trunk: Array[Vector2i] = []
	var c := base
	while w.get_block(c) == Blocks.Id.WOOD:
		trunk.append(c)
		c += Vector2i.UP
	var top: Vector2i = trunk[-1]
	var leaves: Array[Vector2i] = []
	var seen := {}
	var queue: Array[Vector2i] = []
	for t in trunk.slice(maxi(trunk.size() - 3, 0)):
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			queue.append(t + d)
	while not queue.is_empty():
		var q: Vector2i = queue.pop_back()
		if seen.has(q):
			continue
		seen[q] = true
		if absi(q.x - top.x) > 6 or q.y < top.y - 7 or q.y > top.y + 3:
			continue
		if w.get_block(q) != Blocks.Id.LEAVES:
			continue
		leaves.append(q)
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			queue.append(q + d)
	var cells := trunk + leaves
	var lo := cells[0]
	var hi := cells[0]
	for q in cells:
		lo = Vector2i(mini(lo.x, q.x), mini(lo.y, q.y))
		hi = Vector2i(maxi(hi.x, q.x), maxi(hi.y, q.y))
	var key := hash([trunk, leaves])
	return {"base": base, "trunk": trunk, "leaves": leaves, "bbox": Rect2i(lo, hi - lo + Vector2i.ONE), "key": key}


## Порода дерева по основанию и коду мира.
static func kind_for(base: Vector2i, seed: int) -> String:
	var r := absi(hash([seed, base.x, 17])) % 100
	for k in KINDS:
		if r < k[1]:
			return k[0]
		r -= k[1]
	return "oak"


static func _tree_meta(kind: String) -> Dictionary:
	if _meta.is_empty():
		var f := FileAccess.open(DIR + "trees.json", FileAccess.READ)
		_meta = JSON.parse_string(f.get_as_text())["trees"]
	return _meta[kind]


static func _t(file: String) -> Texture2D:
	if not _tex.has(file):
		_tex[file] = load(DIR + file)
	return _tex[file]


## Имена тайлов ствола снизу вверх для ствола из n клеток.
static func trunk_tiles(kind: String, n: int, rng: RandomNumberGenerator) -> Array[String]:
	var m := _tree_meta(kind)
	var out: Array[String] = []
	if n <= 0:
		return out
	out.append(m["base"])
	if n == 1:
		return out
	var segs: Array = m["segments"]
	var last_branch := -9
	for i in range(1, n - 1):
		var file: String = segs[0] if i == 1 else segs[(i - 1) % segs.size()]
		# сучки только у дуба, не подряд и не под самой кроной
		if kind == "oak" and i >= 2 and i <= n - 3 and i - last_branch > 1 and rng.randf() < 0.45:
			file = m["branch_left"] if rng.randf() < 0.5 else m["branch_right"]
			last_branch = i
		elif kind == "oak" and i >= 2:
			file = segs[1] if rng.randf() < 0.6 else segs[0]
		out.append(file)
	out.append(m["top"])
	return out


## Узел со спрайтами дерева; координаты узла — мир (пиксели).
static func build(info: Dictionary, seed: int) -> Node2D:
	var base: Vector2i = info["base"]
	var trunk: Array = info["trunk"]
	var kind := kind_for(base, seed)
	var m := _tree_meta(kind)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, base, 3])
	var root := Node2D.new()
	root.position = Vector2(base * TILE)
	var tiles := trunk_tiles(kind, trunk.size(), rng)
	for i in tiles.size():
		var tex := _t(tiles[i])
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = false
		# широкие тайлы (48) — клетка ствола в середине
		sp.position = Vector2(-(tex.get_width() - TILE) / 2, -i * TILE)
		root.add_child(sp)
	var crowns: Array = m["crowns"]
	var fruit := rng.randf() < 0.5
	var pick: Array = crowns.filter(func(c): return not c.has("fruit") or c["fruit"] == fruit)
	var crown: Dictionary = pick[rng.randi() % pick.size()]
	var ct := _t(crown["file"])
	var cs := Sprite2D.new()
	cs.texture = ct
	cs.centered = false
	var top_y := -(tiles.size() - 1) * TILE
	cs.position = Vector2(TILE / 2.0 - crown["anchor"][0], top_y - crown["anchor"][1])
	root.add_child(cs)
	return root
