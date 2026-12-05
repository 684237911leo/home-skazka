class_name PixelArt
extends RefCounted
## Вся графика блоков рисуется кодом, без файлов картинок.
## Картинка каждого блока одинакова при каждом запуске (свой seed на id).

const SIZE := 16
## Фоновые стены за выкопанными клетками: земля и камень.
enum Back { DIRT, STONE }

static var _cache := {}


static func block_texture(id: int) -> ImageTexture:
	if not _cache.has(id):
		_cache[id] = ImageTexture.create_from_image(make_block_image(id))
	return _cache[id]


## Атлас для TileSet: строка 0 — блоки по id (колонка = id), строка 1 — фоновые стены.
static func make_atlas() -> Image:
	var count: int = Blocks.Id.size()
	var img := Image.create(SIZE * count, SIZE * 2, false, Image.FORMAT_RGBA8)
	for id in count:
		img.blit_rect(make_block_image(id), Rect2i(0, 0, SIZE, SIZE), Vector2i(id * SIZE, 0))
	for b in Back.size():
		img.blit_rect(make_back_image(b), Rect2i(0, 0, SIZE, SIZE), Vector2i(b * SIZE, SIZE))
	return img


static func make_block_image(id: int) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + id
	match id:
		Blocks.Id.AIR:
			pass  # прозрачная
		Blocks.Id.DIRT:
			_speckle(img, rng, Color(0.50, 0.33, 0.20), 0.08)
			_dots(img, rng, Color(0.38, 0.24, 0.14), 10)
		Blocks.Id.GRASS:
			_speckle(img, rng, Color(0.50, 0.33, 0.20), 0.08)
			_dots(img, rng, Color(0.38, 0.24, 0.14), 6)
			for x in SIZE:
				var h := 3 + rng.randi_range(0, 2)
				for y in h:
					img.set_pixel(x, y, Color(0.30, 0.68, 0.24).darkened(rng.randf() * 0.15))
		Blocks.Id.STONE:
			_stone(img, rng)
		Blocks.Id.COAL:
			_stone(img, rng)
			_ore(img, rng, Color(0.08, 0.08, 0.09))
		Blocks.Id.IRON:
			_stone(img, rng)
			_ore(img, rng, Color(0.86, 0.62, 0.44))
		Blocks.Id.WOOD:
			for y in SIZE:
				for x in SIZE:
					var c := Color(0.45, 0.29, 0.14)
					if x % 4 == 0:
						c = c.darkened(0.3)
					img.set_pixel(x, y, c.darkened(rng.randf() * 0.1))
		Blocks.Id.LEAVES:
			_speckle(img, rng, Color(0.20, 0.50, 0.18), 0.25)
			_dots(img, rng, Color(0.12, 0.34, 0.12), 18)
		Blocks.Id.BEDROCK:
			_speckle(img, rng, Color(0.18, 0.14, 0.22), 0.4)
		_:
			img.fill(Color.MAGENTA)
	return img


## Тёмная стена за выкопанной клеткой, чтобы пещера не светилась небом.
static func make_back_image(kind: int) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2000 + kind
	if kind == Back.DIRT:
		_speckle(img, rng, Color(0.25, 0.17, 0.11), 0.1)
	else:
		_speckle(img, rng, Color(0.20, 0.20, 0.22), 0.12)
	return img


static func _speckle(img: Image, rng: RandomNumberGenerator, base: Color, amount: float) -> void:
	for y in SIZE:
		for x in SIZE:
			var k := (rng.randf() - 0.5) * amount * 2.0
			img.set_pixel(x, y, base.lightened(k) if k > 0 else base.darkened(-k))


static func _dots(img: Image, rng: RandomNumberGenerator, color: Color, n: int) -> void:
	for i in n:
		img.set_pixel(rng.randi_range(0, SIZE - 1), rng.randi_range(0, SIZE - 1), color)


static func _stone(img: Image, rng: RandomNumberGenerator) -> void:
	_speckle(img, rng, Color(0.47, 0.47, 0.50), 0.08)
	# пара трещин
	for i in 2:
		var p := Vector2i(rng.randi_range(1, 14), rng.randi_range(1, 14))
		for s in 4:
			img.set_pixel(clampi(p.x, 0, 15), clampi(p.y, 0, 15), Color(0.34, 0.34, 0.37))
			p += Vector2i(rng.randi_range(-1, 1), 1)


static func _ore(img: Image, rng: RandomNumberGenerator, color: Color) -> void:
	for i in 5:
		var p := Vector2i(rng.randi_range(2, 12), rng.randi_range(2, 12))
		for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			img.set_pixel(p.x + d.x, p.y + d.y, color.darkened(rng.randf() * 0.2))
