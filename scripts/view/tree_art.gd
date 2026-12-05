class_name TreeArt
extends RefCounted
## Дерево рисуется целиком одной картинкой поверх блоков: толстый ствол с корнями
## и ветками, крона из 3–7 округлых кластеров с контуром, светом сверху слева,
## тенью снизу и просветами неба. Блоки WOOD и LEAVES остаются в данных мира:
## если выкопать листву, на её месте в кроне появится дыра.

const TILE := 16
const MARGIN := 12
const LEAF := PixelArt.LEAF
const TREE_LEAF := [Color("0e2a1a"), Color("18482a"), Color("236b2c"), Color("379230"), Color("5cb438"), Color("8ed24a"), Color("b8e866")]
const BARK := PixelArt.BARK
## Пиксель кроны рисуется, только если рядом есть клетка листвы.
const LEAF_REACH := 18.0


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


## Картинка дерева и её левый верхний угол в мире.
static func render(info: Dictionary, seed: int) -> Dictionary:
	var bbox: Rect2i = info["bbox"]
	var W := bbox.size.x * TILE + MARGIN * 2
	var H := bbox.size.y * TILE + MARGIN * 2
	var origin := Vector2(bbox.position * TILE) - Vector2(MARGIN, MARGIN)
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var kind := PackedByteArray()  # 0 пусто, 1 кора, 2 листва
	kind.resize(W * H)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, info["base"]])
	var trunk: Array = info["trunk"]
	var leaves: Array = info["leaves"]
	var to_local := func(cell: Vector2i) -> Vector2:
		return Vector2(cell * TILE) - origin + Vector2(TILE / 2.0, TILE / 2.0)
	# --- ствол: шире к корню, свет слева
	var base_c: Vector2 = to_local.call(trunk[0])
	var top_c: Vector2 = to_local.call(trunk[-1])
	var ground_y := base_c.y + TILE / 2.0
	for y in range(int(top_c.y - TILE / 2.0), int(ground_y) + 3):
		var from_ground := ground_y - y
		var flare := clampf(1.0 - from_ground / 14.0, 0.0, 1.0)
		var half := 6.0 + flare * flare * 8.0
		var sway := sin(y * 0.09) * 0.8
		var cx := base_c.x + sway
		for x in range(int(cx - half), int(cx + half) + 1):
			if x < 0 or x >= W or y < 0 or y >= H:
				continue
			var u := (x - (cx - half)) / (half * 2.0)  # 0 слева .. 1 справа
			var t := 3.6 - u * 3.2
			# волнистые борозды коры
			var ridge := int(x - cx + 40 + sin(y * 0.35 + x) * 1.2) % 4
			if ridge == 0:
				t -= 1.0
			elif ridge == 1 and u < 0.5:
				t += 0.4
			if (y * 13 + x * 7) % 41 == 0:
				t -= 1.2  # сучок
			_px(img, kind, W, x, y, PixelArt._pal(BARK, t), 1)
	# корни: расходятся от основания и уходят в землю, к концу тоньше
	for side in [-1, 1]:
		for root in 2:
			var p := Vector2(base_c.x + side * (8.0 + root * 2.0), ground_y - 3.0 + root)
			var len := rng.randi_range(9, 14) - root * 3
			for k in len:
				p += Vector2(side * 1.0, 0.25 + root * 0.2)
				var thick := maxi(3 - k * 3 / len, 1)
				for dy in thick:
					var col: Color = BARK[3] if dy == 0 else (BARK[2] if dy == 1 else BARK[1])
					_px(img, kind, W, int(p.x), int(p.y) + dy, col, 1)
	# ветки: в крону и наружу, на концах пучки листвы
	var tips: Array[Vector2] = []
	var low_leaf := top_c.y
	for l in info["leaves"]:
		low_leaf = maxf(low_leaf, to_local.call(l).y)
	# 1–2 ветки ниже кроны, видны целиком, на конце пучок листвы
	var sides := [-1, 1]
	sides.shuffle()
	var count := 2 if ground_y - low_leaf > 70.0 else 1
	for si in count:
		var side: int = sides[si]
		var from_y := low_leaf + rng.randf_range(14.0, 24.0)
		if from_y > ground_y - 24.0:
			continue
		var p := Vector2(base_c.x + side * 4, from_y)
		var len := rng.randi_range(12, 17)
		for k in len:
			p += Vector2(side * 1.0, -0.6)
			var thick := 3 if k < len / 2 else 2
			for dy in thick:
				_px(img, kind, W, int(p.x), int(p.y) + dy, BARK[3] if dy == 0 else (BARK[2] if dy == 1 else BARK[1]), 1)
		tips.append(p + Vector2(side * 2.0, -4.0))
	# --- крона из кластеров
	var pts: Array[Vector2] = []
	for l in leaves:
		pts.append(to_local.call(l))
	if not pts.is_empty():
		var centers := _pick_centers(pts, clampi(pts.size() / 6, 4, 6))
		var radius: Array[float] = []
		var assigned := {}
		for p in pts:
			var best := 0
			for i in centers.size():
				if p.distance_to(centers[i]) < p.distance_to(centers[best]):
					best = i
			assigned[best] = maxf(assigned.get(best, 0.0), p.distance_to(centers[best]))
		for i in centers.size():
			radius.append(clampf(assigned.get(i, 0.0) + 11.0, 13.0, 26.0))
		for tip in tips:
			centers.append(tip)
			radius.append(rng.randf_range(7.5, 9.5))
		var order := range(centers.size())
		order.sort_custom(func(a, b): return centers[a].y > centers[b].y)  # нижние первыми
		var crown_cy := 0.0
		for p in pts:
			crown_cy += p.y
		crown_cy /= pts.size()
		# где можно рисовать листву: рядом с живыми клетками листвы
		var near := PackedByteArray()
		near.resize(W * H)
		var reach := int(LEAF_REACH)
		var near_pts := pts.duplicate()
		for t in trunk.slice(maxi(trunk.size() - 3, 0)):
			near_pts.append(to_local.call(t))
		near_pts.append_array(tips)
		for q in near_pts:
			for y in range(maxi(int(q.y) - reach, 0), mini(int(q.y) + reach, H)):
				for x in range(maxi(int(q.x) - reach, 0), mini(int(q.x) + reach, W)):
					near[y * W + x] = 1
		# шапки: верхние сзади, нижние спереди — светлый верх нижней шапки
		# ложится на тёмный низ верхней
		order.sort_custom(func(a, b): return centers[a].y < centers[b].y)
		var bottom := 0.0
		for i in centers.size():
			bottom = maxf(bottom, centers[i].y + radius[i])
		for i in order:
			_cap(img, kind, W, H, centers[i], radius[i], near, bottom, rng)

	_outline(img, kind, W, H)
	return {"image": img, "origin": origin}


## Центры кластеров: самые далёкие друг от друга точки кроны.
static func _pick_centers(pts: Array[Vector2], k: int) -> Array[Vector2]:
	var mean := Vector2.ZERO
	for p in pts:
		mean += p
	mean /= pts.size()
	var first := pts[0]
	for p in pts:
		if p.distance_to(mean) < first.distance_to(mean):
			first = p
	var out: Array[Vector2] = [first]
	while out.size() < mini(k, pts.size()):
		var far := pts[0]
		var far_d := -1.0
		for p in pts:
			var d := INF
			for c in out:
				d = minf(d, p.distance_to(c))
			if d > far_d:
				far_d = d
				far = p
		out.append(far)
	# стянуть крайние центры чуть внутрь, чтобы кластеры перекрывались
	for i in out.size():
		out[i] = out[i].lerp(mean, 0.3)
	return out


static var _stamp_cache: Array = []


## Пучки листвы из PNG: карты тонов 1–6 (0 — пусто) по цветам TREE_LEAF.
static func _stamps() -> Array:
	if not _stamp_cache.is_empty():
		return _stamp_cache
	var img := (load("res://assets/sprites/leaf_clumps.png") as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	var n := img.get_width() / 12
	for i in n:
		var rows: Array = []
		for y in 10:
			var row := PackedInt32Array()
			for x in 12:
				var c := img.get_pixel(i * 12 + x, y)
				var t := 0
				if c.a > 0.5:
					var best := INF
					for k in range(1, TREE_LEAF.size()):
						var d := Vector3(c.r, c.g, c.b).distance_to(Vector3(TREE_LEAF[k].r, TREE_LEAF[k].g, TREE_LEAF[k].b))
						if d < best:
							best = d
							t = k
				row.append(t)
			rows.append(row)
		_stamp_cache.append(rows)
	return _stamp_cache


## Округлая шапка листвы в 4 тона: блик и свет сверху слева, основа, тень снизу,
## тёмная кромка-контур по краю (видна и поверх шапок сзади). Край волнистый —
## из мелких полукруглых листочков; на светлой стороне пара нарисованных пучков.
static func _cap(img: Image, kind: PackedByteArray, W: int, H: int, c: Vector2, r: float,
		near: PackedByteArray, bottom: float, rng: RandomNumberGenerator) -> void:
	var light := Vector3(-0.55, -0.9, 0.8).normalized()
	var lobes := int(clampf(r * 0.7, 7.0, 14.0))
	var phase := rng.randf() * TAU
	var x0 := maxi(int(c.x - r) - 2, 0)
	var y0 := maxi(int(c.y - r) - 2, 0)
	var x1 := mini(int(c.x + r) + 3, W)
	var y1 := mini(int(c.y + r) + 3, H)
	var tone := {}  # Vector2i -> тон шапки
	for y in range(y0, y1):
		for x in range(x0, x1):
			if near[y * W + x] == 0:
				continue
			var v := Vector2(x + 0.5, y + 0.5) - c
			var d := v.length()
			var rr := r - 1.2 + absf(sin(v.angle() * lobes * 0.5 + phase)) * 2.2
			if d > rr:
				continue
			# шар: нормаль к поверхности, свет сверху слева спереди
			var q := v / r
			var n := Vector3(q.x, q.y, sqrt(maxf(1.0 - q.length_squared(), 0.0)))
			var b := n.dot(light)
			var t := 1
			if b > 0.05:
				t = 2
			if b > 0.4:
				t = 3
			if b > 0.7:
				t = 4
			if b > 0.88:
				t = 5
			if y > bottom - 10.0 and t > 1:
				t -= 1  # низ всей кроны в тени
			if d > rr - 1.0:
				t = 0  # кромка шапки
			tone[Vector2i(x, y)] = t
	# фактура: нарисованные пучки листвы меняют тон на ±1 внутри шапки
	var stamps := _stamps()
	var yy := y0 + rng.randi_range(0, 3)
	var row_i := 0
	while yy < y1:
		var xx := x0 + (4 if row_i % 2 == 1 else 0) + rng.randi_range(0, 2)
		while xx < x1:
			var st: Array = stamps[rng.randi() % stamps.size()]
			for sy in st.size():
				var srow: PackedInt32Array = st[sy]
				for sx in srow.size():
					var k := Vector2i(xx + sx, yy + sy)
					if srow[sx] == 0 or not tone.has(k) or tone[k] == 0:
						continue
					var add := 0
					if srow[sx] >= 6:
						add = 1
					elif srow[sx] <= 2:
						add = -1
					tone[k] = clampi(tone[k] + add, 1, 6)
			xx += 8
		yy += 6
		row_i += 1
	for k: Vector2i in tone:
		img.set_pixel(k.x, k.y, TREE_LEAF[tone[k]])
		kind[k.y * W + k.x] = 2


## Силуэт кластера: круг с волнистым краем, только рядом с живой листвой.
static func _cluster_mask(crown: PackedByteArray, W: int, H: int, c: Vector2, r: float,
		near: PackedByteArray, rng: RandomNumberGenerator, id: int) -> void:
	var phase := rng.randf() * TAU
	var lobes := rng.randi_range(5, 8)
	for y in range(maxi(int(c.y - r) - 2, 0), mini(int(c.y + r) + 3, H)):
		for x in range(maxi(int(c.x - r) - 2, 0), mini(int(c.x + r) + 3, W)):
			var v := Vector2(x + 0.5, y + 0.5) - c
			var rr := r + sin(v.angle() * lobes + phase) * 1.6
			if v.length() <= rr and near[y * W + x] == 1:
				crown[y * W + x] = id


## Листва мелкими пучками: у каждого светлая макушка и тёмный низ,
## нижние пучки ложатся поверх верхних — получается чешуя листьев.
## Общий свет сверху слева, низ и глубина кроны темнее.
static func _clumps(img: Image, kind: PackedByteArray, W: int, H: int, crown: PackedByteArray,
		centers: Array[Vector2], radius: Array[float], rng: RandomNumberGenerator) -> void:
	var lo := Vector2i(W, H)
	var hi := Vector2i(-1, -1)
	for y in H:
		for x in W:
			if crown[y * W + x] > 0:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	if hi.x < 0:
		return
	var mid := Vector2(lo + hi) / 2.0
	var half := maxf(Vector2(hi - lo).length() / 2.0, 1.0)
	var light_dir := Vector2(-0.6, -1.0).normalized()
	var spots: Array[Vector3] = []  # x, y, радиус
	var step := 7
	for gy in range(lo.y, hi.y + 1, step - 2):
		for gx in range(lo.x - 2, hi.x + 3, step):
			var x := gx + rng.randi_range(-1, 1) + (3 if (gy / (step - 2)) % 2 == 1 else 0)
			var y := gy + rng.randi_range(-1, 1)
			if x < 0 or y < 0 or x >= W or y >= H or crown[y * W + x] == 0:
				continue
			spots.append(Vector3(x, y, rng.randf_range(3.0, 4.6)))
	spots.sort_custom(func(a, b): return a.y < b.y)
	for sp in spots:
		var c := Vector2(sp.x, sp.y)
		var k: int = crown[int(c.y) * W + int(c.x)] - 1
		var g_all := (c - mid).dot(light_dir) / half
		var g_own := (c - centers[k]).dot(light_dir) / radius[k]
		var g := clampf(g_all * 0.45 + g_own * 0.85, -1.2, 1.2)  # -1 тень .. 1 свет
		var depth := 0.0
		# глубина: сколько кроны вокруг (внутри темнее)
		for d in [Vector2i(6, 0), Vector2i(-6, 0), Vector2i(0, 6), Vector2i(0, -6)]:
			var q: Vector2i = Vector2i(c) + d
			if q.x >= 0 and q.y >= 0 and q.x < W and q.y < H and crown[q.y * W + q.x] > 0:
				depth += 0.25
		var base := 2.9 + g * 1.4 - depth * 0.5
		var under := clampf((c.y - (hi.y - 14.0)) / 14.0, 0.0, 1.0)
		base -= under * 1.0  # низ кроны в тени
		# нарисованный пучок листвы (assets/sprites/leaf_clumps.png), тон сдвинут светом
		var stamp: Array = _stamps()[rng.randi() % _stamps().size()]
		var shift := int(round(base - 4.0))
		var sh := stamp.size()
		var sw: int = (stamp[0] as PackedInt32Array).size()
		var ox := int(c.x) - sw / 2
		var oy := int(c.y) - sh / 2
		for sy in sh:
			var row: PackedInt32Array = stamp[sy]
			for sx in sw:
				var t := row[sx]
				if t == 0:
					continue
				var x := ox + sx
				var y := oy + sy
				if x < 0 or y < 0 or x >= W or y >= H:
					continue
				img.set_pixel(x, y, TREE_LEAF[clampi(t + shift, 1, TREE_LEAF.size() - 1)])
				kind[y * W + x] = 2


## Просветы неба в кроне, с тёмной каймой.
static func _holes(img: Image, kind: PackedByteArray, W: int, H: int, centers: Array[Vector2],
		radius: Array[float], rng: RandomNumberGenerator) -> void:
	for i in centers.size():
		if rng.randf() < 0.45:
			continue
		var a := rng.randf_range(-PI, PI)
		var p := centers[i] + Vector2(cos(a), sin(a)) * radius[i] * 0.6
		var w := rng.randi_range(2, 3)
		var h := 2
		for dy in h:
			for dx in w:
				var x := int(p.x) + dx
				var y := int(p.y) + dy
				if x >= 0 and y >= 0 and x < W and y < H and kind[y * W + x] == 2:
					img.set_pixel(x, y, Color(0, 0, 0, 0))
					kind[y * W + x] = 0


static func _outline(img: Image, kind: PackedByteArray, W: int, H: int) -> void:
	var src := kind.duplicate()
	for y in H:
		for x in W:
			var k := src[y * W + x]
			if k == 0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x < 0 or q.y < 0 or q.x >= W or q.y >= H or src[q.y * W + q.x] == 0:
					img.set_pixel(x, y, TREE_LEAF[0] if k == 2 else BARK[0])
					break


static func _px(img: Image, kind: PackedByteArray, W: int, x: int, y: int, c: Color, k: int) -> void:
	if x < 0 or y < 0 or x >= W or y >= img.get_height():
		return
	img.set_pixel(x, y, c)
	kind[y * W + x] = k
