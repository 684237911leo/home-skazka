class_name PixelArt
extends RefCounted
## Вся графика рисуется кодом, без файлов картинок.
## Каждая картинка детерминирована: свой seed на id, одинакова при каждом запуске.
## Свет падает сверху слева: светлые края сверху и слева, тень снизу и справа.

const SIZE := 16
## Фоновые стены за выкопанными клетками (строка 1 атласа).
enum Back { DIRT, STONE, STONE_DEEP, STONE_ABYSS }
## Украшения над травой (строка 3 атласа).
const DECO_COUNT := 5

## Строки атласа.
const ROW_BLOCKS := 0
const ROW_BACK := 1
const ROW_EDGES := 2  # 16 вариантов: биты 1 верх, 2 право, 4 низ, 8 лево открыты
const ROW_DECO := 3
const ROW_SHADOW := 4  # 16 вариантов тени на стене от соседних блоков
const ROW_LEAVES := 5  # листва с резным краем, биты как у ROW_EDGES
const EDGE_UP := 1
const EDGE_RIGHT := 2
const EDGE_DOWN := 4
const EDGE_LEFT := 8

const OUTLINE := Color("1b1420")

static var _cache := {}


static func block_texture(id: int) -> ImageTexture:
	if not _cache.has(id):
		_cache[id] = ImageTexture.create_from_image(make_block_image(id))
	return _cache[id]


static func make_atlas() -> Image:
	var img := Image.create(SIZE * 16, SIZE * 6, false, Image.FORMAT_RGBA8)
	for id in Blocks.Id.size():
		_put(img, make_block_image(id), id, ROW_BLOCKS)
	for b in Back.size():
		_put(img, make_back_image(b), b, ROW_BACK)
	for m in 16:
		_put(img, make_edge_image(m), m, ROW_EDGES)
		_put(img, make_shadow_image(m), m, ROW_SHADOW)
		_put(img, make_leaves_image(m), m, ROW_LEAVES)
	for d in DECO_COUNT:
		_put(img, make_deco_image(d), d, ROW_DECO)
	return img


static func _put(atlas: Image, tile: Image, col: int, row: int) -> void:
	atlas.blit_rect(tile, Rect2i(0, 0, SIZE, SIZE), Vector2i(col * SIZE, row * SIZE))


# --- блоки -------------------------------------------------------------------

static func make_block_image(id: int) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + id
	match id:
		Blocks.Id.AIR:
			pass
		Blocks.Id.DIRT:
			_dirt(img, rng)
		Blocks.Id.GRASS:
			_dirt(img, rng)
			_grass_top(img, rng)
		Blocks.Id.STONE:
			_cobble(img, rng, _STONE)
		Blocks.Id.COAL:
			_cobble(img, rng, _STONE)
			_ore(img, rng, [Color("0e0d12"), Color("24232c"), Color("6a6a80")])
		Blocks.Id.IRON:
			_cobble(img, rng, _STONE)
			_ore(img, rng, [Color("9a4e24"), Color("d98a4e"), Color("ffd2a0")])
		Blocks.Id.WOOD:
			_bark(img, rng)
		Blocks.Id.LEAVES:
			_leaves(img, rng)
		Blocks.Id.BEDROCK:
			_cobble(img, rng, _BEDROCK)
		_:
			img.fill(Color.MAGENTA)
	return img


## Палитры от тёмного к светлому.
const _DIRT := [Color("3e2618"), Color("5a3722"), Color("74482b"), Color("8d5b36"), Color("a87446")]
const _STONE := [Color("3c3d47"), Color("54566a"), Color("6a6d80"), Color("80849a"), Color("9a9eb2")]
const _BEDROCK := [Color("15111c"), Color("231c2e"), Color("30283f"), Color("3e3550"), Color("4d4362")]
const _GRASS := [Color("2a5c22"), Color("3d8a2c"), Color("56a834"), Color("7cc843"), Color("a8e060")]
const _BARK := [Color("3a2414"), Color("4e321c"), Color("654226"), Color("7c5430"), Color("93683d")]
const _LEAF := [Color("1e4423"), Color("2a5e2c"), Color("3a7c36"), Color("519d43"), Color("72bb55")]


static func _pal(p: Array, t: float) -> Color:
	return p[clampi(int(round(t)), 0, p.size() - 1)]


## Плавный тайлящийся шум 0..1 на сетке 4×4 (края совпадают с соседним блоком того же типа).
static func _value_noise(rng: RandomNumberGenerator, cells := 4) -> PackedFloat32Array:
	var grid := PackedFloat32Array()
	for i in cells * cells:
		grid.append(rng.randf())
	var out := PackedFloat32Array()
	out.resize(SIZE * SIZE)
	var step := float(SIZE) / cells
	for y in SIZE:
		for x in SIZE:
			var gx := x / step
			var gy := y / step
			var x0 := int(gx) % cells
			var y0 := int(gy) % cells
			var x1 := (x0 + 1) % cells
			var y1 := (y0 + 1) % cells
			var fx := smoothstep(0.0, 1.0, gx - int(gx))
			var fy := smoothstep(0.0, 1.0, gy - int(gy))
			var a := lerpf(grid[y0 * cells + x0], grid[y0 * cells + x1], fx)
			var b := lerpf(grid[y1 * cells + x0], grid[y1 * cells + x1], fx)
			out[y * SIZE + x] = lerpf(a, b, fy)
	return out


static func _dirt(img: Image, rng: RandomNumberGenerator) -> void:
	var n := _value_noise(rng)
	for y in SIZE:
		for x in SIZE:
			var t := 1.4 + n[y * SIZE + x] * 1.2 + (rng.randf() - 0.5) * 0.6
			img.set_pixel(x, y, _pal(_DIRT, t))
	# комья: тёмный низ-право, светлый верх-лево
	for i in 5:
		var p := Vector2i(rng.randi_range(0, 13), rng.randi_range(0, 13))
		var w := rng.randi_range(2, 3)
		var h := rng.randi_range(1, 2)
		for dy in range(-1, h + 1):
			for dx in range(-1, w + 1):
				var q := Vector2i(posmod(p.x + dx, SIZE), posmod(p.y + dy, SIZE))
				var c: Color
				if dy == -1 or dx == -1:
					c = _DIRT[0] if dy == h or dx == w else _DIRT[1]
				elif dy == h or dx == w:
					c = _DIRT[0]
				else:
					c = _DIRT[3] if dy == 0 else _DIRT[2]
				if (dx == -1 or dx == w) and (dy == -1 or dy == h):
					continue
				img.set_pixel(q.x, q.y, c)
	# светлые крупинки
	for i in 5:
		img.set_pixel(rng.randi_range(0, 15), rng.randi_range(0, 15), _DIRT[4])


## Толстый дёрн со свисающими травинками.
static func _grass_top(img: Image, rng: RandomNumberGenerator) -> void:
	for x in SIZE:
		var depth := 5 + rng.randi_range(0, 1)
		if rng.randf() < 0.35:
			depth += rng.randi_range(1, 3)  # свисающая травинка
		for y in depth:
			var t := 3.6 - y * 0.55 + (rng.randf() - 0.5) * 0.6
			if y == depth - 1:
				t = 1.0
			img.set_pixel(x, y, _pal(_GRASS, t))
		img.set_pixel(x, depth, _DIRT[0])  # тень под дёрном
		img.set_pixel(x, 0, _GRASS[4] if rng.randf() < 0.7 else _GRASS[3])
	for i in 3:  # блики
		img.set_pixel(rng.randi_range(0, 15), rng.randi_range(1, 2), _GRASS[4])


## Булыжная кладка: ячейки Вороного, тёмные швы, светлый верх-лево у каждого камня.
static func _cobble(img: Image, rng: RandomNumberGenerator, pal: Array) -> void:
	var pts: Array[Vector2] = []
	var tone: Array[float] = []
	for i in 5:
		pts.append(Vector2(rng.randf() * SIZE, rng.randf() * SIZE))
		tone.append(rng.randf() * 0.8)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x + 0.5, y + 0.5)
			var d1 := INF
			var d2 := INF
			var k := 0
			var center := Vector2.ZERO
			for i in pts.size():
				for oy in [-SIZE, 0, SIZE]:
					for ox in [-SIZE, 0, SIZE]:
						var q := pts[i] + Vector2(ox, oy)
						var d := p.distance_to(q)
						if d < d1:
							d2 = d1
							d1 = d
							k = i
							center = q
						elif d < d2:
							d2 = d
			var c: Color
			if d2 - d1 < 1.1:
				c = pal[0]
			else:
				var lit := (center - p).dot(Vector2(1, 1).normalized()) / 3.5  # верх-лево светлее
				var t := 2.0 + tone[k] + lit + (rng.randf() - 0.5) * 0.5
				if d2 - d1 < 2.2:
					t -= 0.8
				c = _pal(pal, t)
			img.set_pixel(x, y, c)


static func _ore(img: Image, rng: RandomNumberGenerator, pal: Array) -> void:
	var spots := [Vector2i(3, 3), Vector2i(10, 4), Vector2i(5, 10), Vector2i(11, 11)]
	for s in spots:
		var c: Vector2i = s + Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
		var r := rng.randf_range(1.6, 2.4)
		for y in range(-3, 4):
			for x in range(-3, 4):
				var d := Vector2(x, y).length()
				if d > r:
					continue
				var t := 1.0
				if x + y < -1:
					t = 2.0
				elif x + y > 1:
					t = 0.0
				var col: Color = pal[int(t)]
				img.set_pixel(clampi(c.x + x, 0, 15), clampi(c.y + y, 0, 15), col)
		# тень снизу-справа и блик
		img.set_pixel(clampi(c.x + 2, 0, 15), clampi(c.y + 2, 0, 15), Color(0, 0, 0, 0.6).blend(Color(_STONE[0], 0.5)))
		img.set_pixel(clampi(c.x - 1, 0, 15), clampi(c.y - 1, 0, 15), Color.WHITE.lerp(pal[2], 0.3))


static func _bark(img: Image, rng: RandomNumberGenerator) -> void:
	var n := _value_noise(rng, 2)
	for x in SIZE:
		# ствол круглый: середина светлее краёв
		var round_t := 1.0 - absf(x - 6.5) / 8.0
		var ridge := 0.6 if x % 4 == 1 else 0.0
		for y in SIZE:
			var t := 0.6 + round_t * 2.6 - ridge + n[y * SIZE + x] * 0.8 + (rng.randf() - 0.5) * 0.4
			img.set_pixel(x, y, _pal(_BARK, t))
	# трещины коры
	for i in 3:
		var x := rng.randi_range(1, 14)
		var y := rng.randi_range(0, 11)
		for k in rng.randi_range(2, 4):
			img.set_pixel(x, (y + k) % SIZE, _BARK[0])


static func _leaves(img: Image, rng: RandomNumberGenerator) -> void:
	img.fill(_LEAF[0])
	# кучки листьев: светлые сверху-слева
	for i in 14:
		var c := Vector2(rng.randf() * SIZE, rng.randf() * SIZE)
		var r := rng.randf_range(2.0, 3.4)
		for y in range(int(c.y - r) - 1, int(c.y + r) + 2):
			for x in range(int(c.x - r) - 1, int(c.x + r) + 2):
				var p := Vector2(x + 0.5, y + 0.5)
				var d := p.distance_to(c)
				if d > r:
					continue
				var lit := (c - p).dot(Vector2(1, 1).normalized()) / r
				img.set_pixel(posmod(x, SIZE), posmod(y, SIZE), _pal(_LEAF, 2.2 + lit * 1.6))
	# просветы
	for i in 4:
		var p := Vector2i(rng.randi_range(0, 15), rng.randi_range(0, 15))
		img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))


## Листва, у которой открытые стороны обкусаны волной и обведены.
static func make_leaves_image(mask: int) -> Image:
	var img := make_block_image(Blocks.Id.LEAVES)
	var bite := [0, 1, 2, 2, 1, 0, 0, 1, 3, 2, 1, 0, 1, 2, 1, 0]
	for i in SIZE:
		for k in bite[i]:
			if mask & EDGE_UP:
				img.set_pixel(i, k, Color(0, 0, 0, 0))
			if mask & EDGE_DOWN:
				img.set_pixel(SIZE - 1 - i, SIZE - 1 - k, Color(0, 0, 0, 0))
			if mask & EDGE_LEFT:
				img.set_pixel(k, SIZE - 1 - i, Color(0, 0, 0, 0))
			if mask & EDGE_RIGHT:
				img.set_pixel(SIZE - 1 - k, i, Color(0, 0, 0, 0))
	if mask == 0:
		return img
	# контур по краю выреза; сверху-слева светлый
	var src := img.duplicate() as Image
	for y in SIZE:
		for x in SIZE:
			if src.get_pixel(x, y).a == 0.0:
				continue
			var up := y == 0 and mask & EDGE_UP or y > 0 and src.get_pixel(x, y - 1).a == 0.0
			var left := x == 0 and mask & EDGE_LEFT or x > 0 and src.get_pixel(x - 1, y).a == 0.0
			var down := y == SIZE - 1 and mask & EDGE_DOWN or y < SIZE - 1 and src.get_pixel(x, y + 1).a == 0.0
			var right := x == SIZE - 1 and mask & EDGE_RIGHT or x < SIZE - 1 and src.get_pixel(x + 1, y).a == 0.0
			if down or right:
				img.set_pixel(x, y, Color("143018"))
			elif up or left:
				img.set_pixel(x, y, _LEAF[4])
	return img


# --- фон и тени --------------------------------------------------------------

static func make_back_image(kind: int) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2000 + kind
	if kind == Back.DIRT:
		_dirt(img, rng)
		_tint(img, Color("24160f"), 0.5)
	else:
		# гладкая плитняковая стена: фон не спорит с блоками
		var n := _value_noise(rng)
		for y in SIZE:
			for x in SIZE:
				var t := 1.5 + n[y * SIZE + x] * 1.5 + (rng.randf() - 0.5) * 0.4
				if (y % 8 == 7) or ((x + (8 if y >= 8 else 0)) % 16 == 0):
					t = 0.0  # швы кладки
				img.set_pixel(x, y, _pal(_STONE, t))
		var tints := {Back.STONE: [Color("1a1b26"), 0.62], Back.STONE_DEEP: [Color("161427"), 0.66],
			Back.STONE_ABYSS: [Color("1e1030"), 0.7]}
		_tint(img, tints[kind][0], tints[kind][1])
	return img


static func _tint(img: Image, c: Color, amount: float) -> void:
	for y in SIZE:
		for x in SIZE:
			img.set_pixel(x, y, img.get_pixel(x, y).lerp(c, amount))


## Обводка открытых сторон блока: блик сверху и слева, тень снизу и справа.
static func make_edge_image(mask: int) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var dark := Color(OUTLINE, 0.85)
	for i in SIZE:
		if mask & EDGE_UP:
			_blend(img, i, 1, Color(1, 1, 1, 0.22))
		if mask & EDGE_LEFT:
			_blend(img, 1, i, Color(1, 1, 1, 0.12))
		if mask & EDGE_DOWN:
			_blend(img, i, SIZE - 2, Color(0, 0, 0, 0.25))
		if mask & EDGE_RIGHT:
			_blend(img, SIZE - 2, i, Color(0, 0, 0, 0.18))
	for i in SIZE:
		if mask & EDGE_UP:
			img.set_pixel(i, 0, dark)
		if mask & EDGE_DOWN:
			img.set_pixel(i, SIZE - 1, dark)
		if mask & EDGE_LEFT:
			img.set_pixel(0, i, dark)
		if mask & EDGE_RIGHT:
			img.set_pixel(SIZE - 1, i, dark)
	# скруглённые наружные углы
	var corners := [[EDGE_UP | EDGE_LEFT, 0, 0], [EDGE_UP | EDGE_RIGHT, SIZE - 1, 0],
		[EDGE_DOWN | EDGE_LEFT, 0, SIZE - 1], [EDGE_DOWN | EDGE_RIGHT, SIZE - 1, SIZE - 1]]
	for c in corners:
		if mask & c[0] == c[0]:
			img.set_pixel(c[1], c[2], Color(0, 0, 0, 0))
	return img


## Тень на фоновой стене у соседних твёрдых блоков (биты = где сосед твёрдый).
static func make_shadow_image(mask: int) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var a := 0.0
			if mask & EDGE_UP:
				a = maxf(a, 0.6 * (1.0 - y / 6.0))
			if mask & EDGE_LEFT:
				a = maxf(a, 0.45 * (1.0 - x / 5.0))
			if mask & EDGE_RIGHT:
				a = maxf(a, 0.45 * (1.0 - (SIZE - 1 - x) / 5.0))
			if mask & EDGE_DOWN:
				a = maxf(a, 0.3 * (1.0 - (SIZE - 1 - y) / 4.0))
			if a > 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, a))
	return img


static func _blend(img: Image, x: int, y: int, c: Color) -> void:
	img.set_pixel(x, y, img.get_pixel(x, y).blend(c))


# --- украшения ---------------------------------------------------------------

## 0–2: пучки травы, 3: красный цветок, 4: жёлтый цветок. Стоят на клетке над травой.
static func make_deco_image(kind: int) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3000 + kind
	var blades := 5 if kind < 3 else 3
	for i in blades:
		var x := rng.randi_range(1, 14)
		var h := rng.randi_range(2, 4 + kind)
		var lean := rng.randi_range(-1, 1)
		for k in h:
			var px := clampi(x + (lean if k > h / 2 else 0), 0, 15)
			img.set_pixel(px, SIZE - 1 - k, _GRASS[3] if k < h - 1 else _GRASS[4])
		img.set_pixel(x, SIZE - 1, _GRASS[1])
	if kind >= 3:
		var petal := Color("e0484f") if kind == 3 else Color("f2c94c")
		var cx := 7
		for k in 6:
			img.set_pixel(cx, SIZE - 1 - k, _GRASS[2])
		img.set_pixel(cx - 1, SIZE - 4, _GRASS[3])
		var top := SIZE - 8
		for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			img.set_pixel(cx + d.x, top + d.y, petal)
		img.set_pixel(cx, top, Color("fff1b8"))
	return img


## Трещины поверх копаемого блока, stage 0..3.
static func make_crack_image(stage: int) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4000
	var c := Color(0, 0, 0, 0.75)
	var hl := Color(1, 1, 1, 0.25)
	var lines := 2 + stage * 2
	for i in lines:
		var p := Vector2i(7 + rng.randi_range(-1, 1), 7 + rng.randi_range(-1, 1))
		var dir := Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
		if dir == Vector2i.ZERO:
			dir = Vector2i(1, 1)
		for k in 2 + stage * 2:
			if p.x < 0 or p.y < 0 or p.x >= SIZE or p.y >= SIZE:
				break
			img.set_pixel(p.x, p.y, c)
			if p.y + 1 < SIZE:
				_blend(img, p.x, p.y + 1, hl)
			p += dir
			if rng.randf() < 0.4:
				p += Vector2i(rng.randi_range(-1, 1), 0)
	return img
