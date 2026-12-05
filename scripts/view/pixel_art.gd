class_name PixelArt
extends RefCounted
## Вся графика мира рисуется кодом, без файлов картинок.
## Каждая картинка детерминирована (свой seed), одинакова при каждом запуске.
## Свет сверху слева: светлые края сверху и слева, тень снизу и справа.
## Палитры с тёплыми светами и холодными тенями.

const SIZE := 16
## Фоновые стены за выкопанными клетками (строка ROW_BACK атласа).
enum Back { DIRT, STONE, STONE_DEEP, STONE_ABYSS }

## Строки атласа 16×16 (источник 0).
const ROW_BLOCKS := 0
const ROW_BACK := 1
const ROW_EDGES := 2  # 16 вариантов: биты 1 верх, 2 право, 4 низ, 8 лево открыты
const ROW_DECO := 3
const ROW_SHADOW := 4  # 16 вариантов тени на стене от соседних блоков
const ROW_OVERHANG := 5  # трава, свисающая с боков дёрна
const ROW_VARIANT_1 := 6  # другие рисунки тех же блоков, чтобы земля не шла узором
const ROW_VARIANT_2 := 7
const ATLAS_ROWS := 8
## Листва (источник 1): клетки 32×32, рисуются по центру клетки и выходят за неё.
const LEAF_SIZE := 32
const LEAF_VARIANTS := 6
const DECO_COUNT := 10
## Крупные украшения 32×32 (источник 2): низ картинки на строке 24 = низ клетки.
enum Prop { BUSH, BUSH_FLOWERS, BOULDER, MUSHROOM, BUSH_SMALL }
const PROP_SIZE := 32

const EDGE_UP := 1
const EDGE_RIGHT := 2
const EDGE_DOWN := 4
const EDGE_LEFT := 8

## Палитры от тёмного к светлому.
const GRASS := [Color("24541c"), Color("3f8a1e"), Color("62b02a"), Color("8cd236"), Color("bfee5c")]
const DIRT := [Color("2a1409"), Color("4a2812"), Color("6e4020"), Color("8e5a2c"), Color("b07a3e")]
const STONE := [Color("2c2c3c"), Color("4a4d62"), Color("676c86"), Color("868ca6"), Color("aeb4ca")]
const BEDROCK := [Color("0f0b16"), Color("1d1629"), Color("2d2440"), Color("3f3458"), Color("54486e")]
const BARK := [Color("26140c"), Color("432414"), Color("643a1e"), Color("845026"), Color("a46a34")]
const LEAF := [Color("10301c"), Color("1d5a2a"), Color("2c7a2e"), Color("4a9e36"), Color("7cc44a")]
const OUTLINE := Color("1a1220")

static var _cache := {}


static func block_texture(id: int) -> ImageTexture:
	if not _cache.has(id):
		_cache[id] = ImageTexture.create_from_image(make_block_image(id))
	return _cache[id]


static func make_atlas() -> Image:
	var img := Image.create(SIZE * 16, SIZE * ATLAS_ROWS, false, Image.FORMAT_RGBA8)
	for id in Blocks.Id.size():
		_put(img, make_block_image(id), id, ROW_BLOCKS)
		_put(img, make_block_image(id, 1), id, ROW_VARIANT_1)
		_put(img, make_block_image(id, 2), id, ROW_VARIANT_2)
	for b in Back.size():
		_put(img, make_back_image(b), b, ROW_BACK)
	for m in 16:
		_put(img, make_edge_image(m), m, ROW_EDGES)
		_put(img, make_shadow_image(m), m, ROW_SHADOW)
		_put(img, make_overhang_image(m), m, ROW_OVERHANG)
	for d in DECO_COUNT:
		_put(img, make_deco_image(d), d, ROW_DECO)
	return img


static func make_leaf_atlas() -> Image:
	var img := Image.create(LEAF_SIZE * 16, LEAF_SIZE * LEAF_VARIANTS, false, Image.FORMAT_RGBA8)
	for v in LEAF_VARIANTS:
		for m in 16:
			img.blit_rect(make_leaves_image(m, v), Rect2i(0, 0, LEAF_SIZE, LEAF_SIZE), Vector2i(m * LEAF_SIZE, v * LEAF_SIZE))
	return img


static func _put(atlas: Image, tile: Image, col: int, row: int) -> void:
	atlas.blit_rect(tile, Rect2i(0, 0, SIZE, SIZE), Vector2i(col * SIZE, row * SIZE))


static func _pal(p: Array, t: float) -> Color:
	return p[clampi(int(round(t)), 0, p.size() - 1)]


static func _rng(salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	return rng


# --- блоки -------------------------------------------------------------------

static func make_block_image(id: int, variant := 0) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := _rng(1000 + id * 10 + variant)
	match id:
		Blocks.Id.AIR:
			pass
		Blocks.Id.DIRT:
			_dirt(img, rng)
			_bevel(img, 0)
		Blocks.Id.GRASS:
			_dirt(img, rng)
			_bevel(img, 0)
			_grass_top(img, rng)
		Blocks.Id.STONE:
			_rocks(img, rng, STONE, 3)
			_bevel(img, 0)
		Blocks.Id.COAL:
			_rocks(img, rng, STONE, 3)
			_ore(img, rng, [Color("0b0a10"), Color("1e1d28"), Color("3a3a4e"), Color("9aa0c0")])
		Blocks.Id.IRON:
			_rocks(img, rng, STONE, 3)
			_ore(img, rng, [Color("6e3218"), Color("b8652e"), Color("e8a060"), Color("ffe0b8")])
		Blocks.Id.WOOD:
			_bark(img, rng)
		Blocks.Id.LEAVES:
			# значок для кнопок; в мире листва рисуется крупными кронами (make_leaves_image)
			img.blit_rect(make_leaves_image(0, 0), Rect2i(8, 8, SIZE, SIZE), Vector2i.ZERO)
		Blocks.Id.BEDROCK:
			_rocks(img, rng, BEDROCK, 4)
		_:
			img.fill(Color.MAGENTA)
	return img


## Плавный тайлящийся шум 0..1 (края совпадают с соседним блоком того же типа).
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


## Земля из комков: округлые комья с тёмными щелями между ними,
## у каждого светлый верх и тёмный низ.
static func _dirt(img: Image, rng: RandomNumberGenerator) -> void:
	img.fill(DIRT[0])
	var pts: Array[Vector2] = []
	for i in 8:
		pts.append(Vector2(rng.randf() * SIZE, rng.randf() * SIZE))
	var tone: Array[float] = []
	for i in pts.size():
		tone.append(rng.randf_range(-0.4, 0.4))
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
			if d2 - d1 < 0.9:
				img.set_pixel(x, y, DIRT[1] if (x + y) % 3 else DIRT[0])
				continue
			var up := (center.y - p.y)  # >0 — верх комка
			var t := 1.9 + tone[k]
			if up > 1.5:
				t += 0.8
			elif up < -1.5:
				t -= 0.7
			img.set_pixel(x, y, _pal(DIRT, t))
	for i in 3:  # искорки-песчинки
		var q := Vector2i(rng.randi_range(0, 15), rng.randi_range(0, 15))
		if img.get_pixel(q.x, q.y) != DIRT[0]:
			img.set_pixel(q.x, q.y, DIRT[4])


## Еле заметная граница блока: светлый верх-лево, тёмный низ-право.
## from_y — с какой строки начинать (у дёрна сверху трава).
static func _bevel(img: Image, from_y: int) -> void:
	for i in SIZE:
		if i >= from_y:
			_blend(img, 0, i, Color(1, 0.9, 0.7, 0.10))
			_blend(img, SIZE - 1, i, Color(0.05, 0.0, 0.05, 0.28))
		_blend(img, i, SIZE - 1, Color(0.05, 0.0, 0.05, 0.32))
		if from_y == 0:
			_blend(img, i, 0, Color(1, 0.9, 0.7, 0.12))


## Толстый яркий дёрн с подтёками травы вниз по земле.
static func _grass_top(img: Image, rng: RandomNumberGenerator) -> void:
	var x := 0
	while x < SIZE:
		var w := rng.randi_range(1, 3)
		var drip := rng.randi_range(0, 2) if rng.randf() < 0.55 else rng.randi_range(3, 6)
		for k in w:
			if x + k >= SIZE:
				break
			var d := 6 + drip - (1 if k == 0 or k == w - 1 else 0)
			for y in d:
				var t := 3.3 - y * 0.32
				if y == 0:
					t = 4.0
				elif y == 1 and (x + k) % 2 == 0:
					t = 4.0
				if (x + k + y) % 5 == 0:
					t -= 0.7
				img.set_pixel(x + k, y, _pal(GRASS, t))
			img.set_pixel(x + k, d - 1, GRASS[1])
			img.set_pixel(x + k, d, GRASS[0])
		x += w
	for i in 4:  # блики-травинки
		var q := Vector2i(rng.randi_range(0, 15), rng.randi_range(1, 3))
		img.set_pixel(q.x, q.y, GRASS[4])
		img.set_pixel(q.x, q.y + 1, GRASS[3])


## Камень: округлые камни с тёмными швами, светлым краем сверху-слева и бликом.
static func _rocks(img: Image, rng: RandomNumberGenerator, pal: Array, count: int) -> void:
	var pts: Array[Vector2] = []
	var tone: Array[float] = []
	for i in count:
		pts.append(Vector2(rng.randf() * SIZE, rng.randf() * SIZE))
		tone.append(rng.randf_range(-0.4, 0.4))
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
			var edge := d2 - d1
			var c: Color
			if edge < 1.0:
				c = pal[0]
			else:
				var dir := (p - center).normalized()
				var lit := -dir.dot(Vector2(1, 1).normalized())  # >0: сторона к свету
				var t := 2.2 + tone[k]
				if edge < 2.6:
					t += 1.2 if lit > 0.2 else (-1.0 if lit < -0.2 else 0.0)
				else:
					t += lit * 0.4
				t += (rng.randf() - 0.5) * 0.15
				c = _pal(pal, t)
			img.set_pixel(x, y, c)
	for i in pts.size():  # блики
		var q := Vector2i(posmod(int(pts[i].x) - 1, SIZE), posmod(int(pts[i].y) - 1, SIZE))
		img.set_pixel(q.x, q.y, pal[4])


## Самородки: обведённые, с бликом. pal: [контур, тень, цвет, блик].
static func _ore(img: Image, rng: RandomNumberGenerator, pal: Array) -> void:
	var spots := [Vector2i(4, 4), Vector2i(11, 5), Vector2i(6, 11), Vector2i(12, 12)]
	var skip := rng.randi_range(0, 3)
	for si in spots.size():
		if si == skip:
			continue
		var c: Vector2i = spots[si] + Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
		var r := rng.randf_range(1.8, 2.6)
		var shape := {}
		for y in range(-3, 4):
			for x in range(-3, 4):
				if Vector2(x, y).length() <= r:
					shape[Vector2i(x, y)] = true
		for q in shape:
			var p: Vector2i = c + q
			if p.x < 0 or p.y < 0 or p.x >= SIZE or p.y >= SIZE:
				continue
			var t: Color = pal[2]
			if q.x + q.y >= 2:
				t = pal[1]
			elif q.x + q.y <= -2:
				t = pal[3]
			var border := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not shape.has(q + d):
					border = true
			if border and q.x + q.y > -2:
				t = pal[0]
			img.set_pixel(p.x, p.y, t)


static func _bark(img: Image, rng: RandomNumberGenerator) -> void:
	var n := _value_noise(rng, 2)
	for x in SIZE:
		var round_t := 1.0 - absf(x - 6.0) / 8.0  # ствол круглый, свет слева
		var groove := 1.0 if x % 5 == 2 else 0.0
		for y in SIZE:
			var t := 0.8 + round_t * 2.8 - groove * 1.2 + n[y * SIZE + x] * 0.6 + (rng.randf() - 0.5) * 0.3
			img.set_pixel(x, y, _pal(BARK, t))
	for i in 2:  # сучки
		var x := rng.randi_range(3, 11)
		var y := rng.randi_range(2, 12)
		img.set_pixel(x, y, BARK[0])
		img.set_pixel(x + 1, y, BARK[1])
		img.set_pixel(x, y - 1, BARK[3])
	img.set_pixel(0, rng.randi_range(0, 15), BARK[1])


# --- листва ------------------------------------------------------------------

## Клетка листвы — пушистый шар радиусом ~12 px на картинке 32×32 с клеткой посередине.
## Соседние шары перекрываются, и крона получается круглой, из комков, без ступенек.
## Тёмный контур только в сторону открытых соседей (mask): внутри кроны его нет.
static func make_leaves_image(mask: int, variant: int) -> Image:
	var S := LEAF_SIZE
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var rng := _rng(5000 + mask * 7 + variant * 131)
	var c: Vector2 = [Vector2(16, 16), Vector2(17, 15), Vector2(15, 17), Vector2(17, 17), Vector2(15, 15), Vector2(16, 17)][variant % 6]
	var phase := rng.randf() * TAU
	var lobes := 4 + variant % 4
	var shade_down := 0.6 if mask & EDGE_DOWN else 0.0
	var light_up := 0.4 if mask & EDGE_UP else 0.0
	for y in S:
		for x in S:
			var p := Vector2(x + 0.5, y + 0.5)
			var v := p - c
			var d := v.length()
			var dir := v / maxf(d, 0.001)
			var R := 12.6 + sin(dir.angle() * lobes + phase) * 1.4
			if d > R:
				continue
			var open := (dir.y < -0.38 and mask & EDGE_UP) or (dir.x > 0.38 and mask & EDGE_RIGHT) \
				or (dir.y > 0.38 and mask & EDGE_DOWN) or (dir.x < -0.38 and mask & EDGE_LEFT)
			var lit := -dir.dot(Vector2(1, 1).normalized())
			var t := 2.0 + light_up
			if lit > 0.3 and d > R * 0.35:
				t = 3.0 + light_up
			if lit > 0.72 and d > R * 0.62:
				t = 4.0
			if lit < -0.4 and d > R * 0.5:
				t = 1.0
			if dir.y > 0.2:
				t -= shade_down
			var col := _pal(LEAF, t)
			if R - d < 1.2 and (open or lit < -0.55):
				col = LEAF[0]
			img.set_pixel(x, y, col)
	# листочки-искры для фактуры
	for i in 7:
		var q := Vector2i(rng.randi_range(7, 24), rng.randi_range(7, 24))
		if img.get_pixel(q.x, q.y).a > 0.0 and img.get_pixel(q.x + 1, q.y).a > 0.0:
			var light := rng.randf() < 0.6
			img.set_pixel(q.x, q.y, LEAF[4] if light else LEAF[1])
			if light:
				img.set_pixel(q.x + 1, q.y, LEAF[3])
	return img


# --- фон и тени --------------------------------------------------------------

static func make_back_image(kind: int) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := _rng(2000 + kind)
	if kind == Back.DIRT:
		_dirt(img, rng)
		_tint(img, Color("1c0e10"), 0.55)
	else:
		_rocks(img, rng, STONE, 3)
		var tints := {Back.STONE: [Color("15142a"), 0.6], Back.STONE_DEEP: [Color("17112e"), 0.64],
			Back.STONE_ABYSS: [Color("1e0d36"), 0.68]}
		_tint(img, tints[kind][0], tints[kind][1])
	return img


static func _tint(img: Image, c: Color, amount: float) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			if p.a > 0.0:
				img.set_pixel(x, y, p.lerp(c, amount))


## Обводка открытых сторон блока: тёмный край, блик сверху и слева, тень снизу и справа.
static func make_edge_image(mask: int) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var dark := Color(OUTLINE, 0.7)
	for i in SIZE:
		if mask & EDGE_UP:
			_blend(img, i, 1, Color(1, 0.95, 0.8, 0.28))
		if mask & EDGE_LEFT:
			_blend(img, 1, i, Color(1, 0.95, 0.8, 0.14))
		if mask & EDGE_DOWN:
			_blend(img, i, SIZE - 2, Color(0.05, 0, 0.1, 0.3))
			_blend(img, i, SIZE - 3, Color(0.05, 0, 0.1, 0.12))
		if mask & EDGE_RIGHT:
			_blend(img, SIZE - 2, i, Color(0.05, 0, 0.1, 0.22))
	for i in SIZE:
		if mask & EDGE_UP:
			img.set_pixel(i, 0, dark)
		if mask & EDGE_DOWN:
			img.set_pixel(i, SIZE - 1, dark)
		if mask & EDGE_LEFT:
			img.set_pixel(0, i, dark)
		if mask & EDGE_RIGHT:
			img.set_pixel(SIZE - 1, i, dark)
	for c in [[EDGE_UP | EDGE_LEFT, 0, 0], [EDGE_UP | EDGE_RIGHT, SIZE - 1, 0],
			[EDGE_DOWN | EDGE_LEFT, 0, SIZE - 1], [EDGE_DOWN | EDGE_RIGHT, SIZE - 1, SIZE - 1]]:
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
				a = maxf(a, 0.65 * (1.0 - y / 7.0))
			if mask & EDGE_LEFT:
				a = maxf(a, 0.45 * (1.0 - x / 5.0))
			if mask & EDGE_RIGHT:
				a = maxf(a, 0.45 * (1.0 - (SIZE - 1 - x) / 5.0))
			if mask & EDGE_DOWN:
				a = maxf(a, 0.3 * (1.0 - (SIZE - 1 - y) / 4.0))
			if a > 0.0:
				img.set_pixel(x, y, Color(0.03, 0.0, 0.08, a))
	return img


## Трава свисает по открытым бокам дёрна (используются биты лево/право).
static func make_overhang_image(mask: int) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := _rng(6000 + mask)
	for side in [EDGE_LEFT, EDGE_RIGHT]:
		if not mask & side:
			continue
		for k in 3:
			var x: int = k if side == EDGE_LEFT else SIZE - 1 - k
			var len := 9 - k * 2 + rng.randi_range(-1, 2)
			for y in len:
				var c: Color = GRASS[3] if k > 0 or side == EDGE_LEFT else GRASS[2]
				if y >= len - 1:
					c = GRASS[1]
				img.set_pixel(x, y, c)
			img.set_pixel(x, len, Color(OUTLINE, 0.6))
	return img


static func _blend(img: Image, x: int, y: int, c: Color) -> void:
	img.set_pixel(x, y, img.get_pixel(x, y).blend(c))


# --- украшения ---------------------------------------------------------------

static func make_prop_atlas() -> Image:
	var img := Image.create(PROP_SIZE * Prop.size(), PROP_SIZE, false, Image.FORMAT_RGBA8)
	for k in Prop.size():
		img.blit_rect(make_prop_image(k), Rect2i(0, 0, PROP_SIZE, PROP_SIZE), Vector2i(k * PROP_SIZE, 0))
	return img


static func make_prop_image(kind: int) -> Image:
	var img := Image.create(PROP_SIZE, PROP_SIZE, false, Image.FORMAT_RGBA8)
	var rng := _rng(7000 + kind)
	match kind:
		Prop.BUSH, Prop.BUSH_FLOWERS, Prop.BUSH_SMALL:
			var big := kind != Prop.BUSH_SMALL
			var balls := []
			var n := 9 if big else 4
			for i in n:
				var x := rng.randf_range(7, 25) if big else rng.randf_range(11, 21)
				var r := rng.randf_range(4.0, 6.5) if big else rng.randf_range(3.5, 5.0)
				var lift := rng.randf_range(0.9, 2.4) if big else rng.randf_range(0.8, 1.6)
				balls.append([Vector2(x, 24.5 - r * lift), r])
			balls.sort_custom(func(a, b): return a[0].y < b[0].y)
			for b in balls:
				_ball(img, b[0], b[1], LEAF, 24)
			for i in 14:  # листочки
				var q := Vector2i(rng.randi_range(4, 27), rng.randi_range(6, 23))
				if img.get_pixel(q.x, q.y).a > 0.0:
					img.set_pixel(q.x, q.y, LEAF[4] if i % 2 == 0 else LEAF[1])
			_outline_img(img, LEAF[0])
			if kind == Prop.BUSH_FLOWERS:
				for i in 5:
					var q := Vector2i(rng.randi_range(9, 22), rng.randi_range(12, 21))
					if img.get_pixel(q.x, q.y).a > 0.0:
						var col: Color = [Color("f07ab8"), Color("e03a4a"), Color("f6c33a")][i % 3]
						img.set_pixel(q.x, q.y, col)
						img.set_pixel(q.x + 1, q.y, col.darkened(0.3))
						img.set_pixel(q.x, q.y - 1, col.lightened(0.3))
		Prop.BOULDER:
			var pal := STONE
			for y in range(12, 25):
				for x in range(7, 26):
					var p := Vector2(x + 0.5, y + 0.5)
					var v := (p - Vector2(16, 24)) / Vector2(9, 11)
					if v.length() > 1.0:
						continue
					var lit := -(p - Vector2(14, 17)).normalized().dot(Vector2(1, 1).normalized())
					var t := 2.0 + (1.2 if lit > 0.35 else (-0.9 if lit < -0.4 else 0.0))
					img.set_pixel(x, y, _pal(pal, t))
			for i in 3:  # трещинки и мох
				var q := Vector2i(rng.randi_range(11, 21), rng.randi_range(16, 22))
				img.set_pixel(q.x, q.y, pal[0])
				img.set_pixel(q.x + 1, q.y + 1, pal[0])
			for x in range(10, 19):
				if rng.randf() < 0.7:
					img.set_pixel(x, 13 + absi(x - 14) / 2, GRASS[2])
			_outline_img(img, OUTLINE)
		Prop.MUSHROOM:
			for y in range(18, 25):
				for x in range(14, 18):
					img.set_pixel(x, y, Color("f2e6d0") if x < 17 else Color("c8b89c"))
			for y in range(12, 19):
				for x in range(10, 22):
					var v := Vector2(x + 0.5 - 16, (y + 0.5 - 18) * 1.6)
					if v.length() <= 6.2 and y < 18:
						var c := Color("d8303c")
						if v.x < -1 and y < 15:
							c = Color("f05a5a")
						if v.x > 3 or y == 17:
							c = Color("9c1c2c")
						img.set_pixel(x, y, c)
			for q in [Vector2i(13, 14), Vector2i(17, 13), Vector2i(19, 16), Vector2i(15, 16)]:
				img.set_pixel(q.x, q.y, Color("fff4e8"))
			_outline_img(img, OUTLINE)
	return img


## Шар: свет сверху-слева, тень снизу-справа; не ниже строки floor_y.
static func _ball(img: Image, c: Vector2, r: float, pal: Array, floor_y: int) -> void:
	for y in range(int(c.y - r) - 1, mini(int(c.y + r) + 2, floor_y + 1)):
		for x in range(int(c.x - r) - 1, int(c.x + r) + 2):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c)
			if d > r:
				continue
			var lit := (c - p).dot(Vector2(1, 1).normalized()) / r
			var t := 2.0
			if lit > 0.3:
				t = 3.0
			if lit > 0.7 and d > r * 0.5:
				t = 4.0
			if lit < -0.45:
				t = 1.0
			img.set_pixel(x, y, _pal(pal, t))


## Контур в 1 px снаружи непрозрачных пикселей.
static func _outline_img(img: Image, col: Color) -> void:
	var src := img.duplicate() as Image
	for y in img.get_height():
		for x in img.get_width():
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and src.get_pixel(q.x, q.y).a > 0.0:
					img.set_pixel(x, y, col)
					break


## 0–4: пучки травы разной высоты, 5–9: цветы (красный, жёлтый, розовый, сиреневый, белый).
## Стоят на клетке над травой, низ картинки касается дёрна.
static func make_deco_image(kind: int) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := _rng(3000 + kind)
	var blades := 7 if kind < 5 else 4
	var tall := 3 + (kind % 5) if kind < 5 else 4
	for i in blades:
		var x := rng.randi_range(0, 15)
		var h := rng.randi_range(2, tall + 1)
		var lean := rng.randi_range(-1, 1)
		for k in h:
			var px := clampi(x + (lean if k >= h - 2 and h > 2 else 0), 0, 15)
			var c: Color = GRASS[2] if k < h / 2 else GRASS[3]
			if k == h - 1:
				c = GRASS[4]
			img.set_pixel(px, SIZE - 1 - k, c)
		img.set_pixel(x, SIZE - 1, GRASS[1])
	if kind >= 5:
		var petals := [Color("e03a4a"), Color("f6c33a"), Color("f07ab8"), Color("a070e0"), Color("f4f0e8")]
		var dark := [Color("8c1c30"), Color("b07a14"), Color("a83c7c"), Color("5c3a9a"), Color("b0aca8")]
		var petal: Color = petals[kind - 5]
		var shade: Color = dark[kind - 5]
		var cx := 6 + rng.randi_range(0, 3)
		var stem := rng.randi_range(5, 8)
		for k in stem:
			img.set_pixel(cx, SIZE - 1 - k, GRASS[1] if k % 3 else GRASS[2])
		img.set_pixel(cx + 1, SIZE - 3, GRASS[3])
		img.set_pixel(cx + 2, SIZE - 4, GRASS[3])
		var top := SIZE - 1 - stem
		for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			img.set_pixel(cx + d.x, top + d.y, petal)
		for d in [Vector2i(1, 1), Vector2i(-1, 1)]:
			img.set_pixel(cx + d.x, top + d.y, shade)
		img.set_pixel(cx - 1, top - 1, petal.lightened(0.3))
		img.set_pixel(cx, top, Color("ffe680") if kind != 6 else Color("c0601a"))
	return img


## Трещины поверх копаемого блока, stage 0..3.
static func make_crack_image(stage: int) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := _rng(4000)
	var c := Color(0.05, 0.02, 0.08, 0.8)
	var hl := Color(1, 1, 1, 0.25)
	for i in 2 + stage * 2:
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
