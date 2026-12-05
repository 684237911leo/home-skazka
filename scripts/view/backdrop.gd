class_name Backdrop
extends Node2D
## Небо с градиентом и пиксельным солнцем (неподвижно на экране), за ним слоями:
## облака, горы со снегом, дальний хвойный лес, ближний лиственный лес.
## Слои — картинки, нарисованные кодом попиксельно; двигаются медленнее мира (параллакс).

const REPEAT := 1024
const SKY_TOP := Color("1f4fb8")
const SKY_MID := Color("3d7fdc")
const SKY_HORIZON := Color("9fd6f4")


## Верхний край экрана в мире, при котором слои стоят на своих местах.
var _ref_top := 0.0


## horizon_y — высота поверхности мира у старта в пикселях;
## ref_top — верх экрана в мире, когда камера у старта (0 — без камеры, как в меню).
func setup(horizon_y: float, seed: int, ref_top := 0.0) -> void:
	_ref_top = ref_top
	for c in get_children():
		c.queue_free()
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -100
	add_child(sky_layer)
	var sky := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, SKY_TOP)
	grad.set_color(1, SKY_HORIZON)
	grad.add_point(0.45, SKY_MID)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 256
	sky.texture = tex
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(sky)
	sky_layer.add_child(_Sun.new())
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, 77])
	# Над землёй у старта видно ~190 px мира: горы в середине неба, лес у горизонта.
	_add_layer(_image_sprite(make_clouds(rng), horizon_y - 250), Vector2(0.05, 0.5), Vector2(-5, 0), Color(0, 0, 0, 0))
	_add_layer(_image_sprite(make_mountains(seed), horizon_y - 132), Vector2(0.1, 0.8), Vector2.ZERO, MOUNT_HAZE)
	_add_layer(_image_sprite(make_mist(Color("c4e2f6"), 50), horizon_y - 95), Vector2(0.15, 0.84), Vector2.ZERO, Color(0, 0, 0, 0))
	_add_layer(_image_sprite(make_pines(seed), horizon_y - 128), Vector2(0.22, 0.88), Vector2.ZERO, PINE[0])
	_add_layer(_image_sprite(make_mist(Color("b2d6ea"), 50), horizon_y - 70), Vector2(0.3, 0.9), Vector2.ZERO, Color(0, 0, 0, 0))
	_add_layer(_image_sprite(make_forest(seed), horizon_y - 108), Vector2(0.4, 0.94), Vector2.ZERO, FOREST_DEEP)


func _image_sprite(img: Image, top: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.centered = false
	s.position = Vector2(0, top)
	return s


## fill — цвет заливки под картинкой до низа карты (чтобы снизу не просвечивало небо).
func _add_layer(sprite: Sprite2D, scale: Vector2, autoscroll: Vector2, fill: Color) -> void:
	# Слой с scroll_scale < 1 сдвигается на (1 - scale) от смещения камеры;
	# компенсируем, чтобы у старта он стоял там, где задан.
	sprite.position.y -= _ref_top * (1.0 - scale.y)
	var p := Parallax2D.new()
	p.scroll_scale = scale
	p.repeat_size = Vector2(REPEAT, 0)
	p.repeat_times = 4
	p.autoscroll = autoscroll
	if fill.a > 0.0:
		var under := ColorRect.new()
		under.color = fill
		under.position = sprite.position + Vector2(0, sprite.texture.get_height() - 1)
		under.size = Vector2(REPEAT, 8000)
		under.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(under)
	p.add_child(sprite)
	add_child(p)


# --- картинки слоёв ----------------------------------------------------------

const MOUNT_LIT := [Color("7f8fd0"), Color("9aaae0"), Color("b6c2ec")]
const MOUNT_SHADE := [Color("4c5596"), Color("5e68a8"), Color("707cb8")]
const SNOW_LIT := Color("f4f7ff")
const SNOW_SHADE := Color("b9c5ec")
const MOUNT_HAZE := Color("8fb8e6")
const PINE := [Color("4a7c98"), Color("5588a2"), Color("6c9eb4"), Color("43718e")]
const FOREST := [Color("1f4a2e"), Color("2c6236"), Color("3f8040"), Color("5aa04a"), Color("173a26")]
const FOREST_DEEP := Color("10261a")


## Полоса дымки: прозрачная сверху и снизу, плотнее посередине.
static func make_mist(col: Color, h: int) -> Image:
	var img := Image.create(REPEAT, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var t := 1.0 - absf(y / float(h) - 0.55) / 0.55
		var a := clampf(t, 0.0, 1.0) * 0.42
		for x in REPEAT:
			img.set_pixel(x, y, Color(col, a))
	return img


## Шум по кругу: картинка повторяется по ширине без шва.
static func _loop_noise(n: FastNoiseLite, x: float, width: float) -> float:
	var a := x / width * TAU
	var r := width / TAU
	return n.get_noise_2d(cos(a) * r, sin(a) * r)


## Горы из треугольных вершин: левая грань каждой вершины освещена,
## правая в тени, снег с рваным нижним краем, к подножию дымка.
static func make_mountains(seed: int) -> Image:
	var W := REPEAT
	var H := 220
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, 301])
	var n := FastNoiseLite.new()
	n.seed = hash([seed, 302])
	n.frequency = 1.0 / 14.0
	var peaks: Array = []
	var x := 0.0
	while x < W:
		peaks.append([x, rng.randf_range(45, 105), rng.randf_range(0.9, 1.4)])  # x, высота вершины, крутизна
		x += rng.randf_range(45, 100)
	for px in W:
		var best := INF
		var best_peak: Array = []
		for pk in peaks:
			for wrap in [-W, 0, W]:
				var dx: float = absf(px - (pk[0] + wrap))
				var top: float = pk[1] + dx * pk[2]
				if top < best:
					best = top
					best_peak = [pk[0] + wrap, pk[1], pk[2]]
		var top := best + _loop_noise(n, px, W) * 4.0
		var lit: bool = px <= best_peak[0]
		var peak_h: float = best_peak[1]
		var snow_line := peak_h + 26.0 + absf(fmod(px * 1.7, 9.0) - 4.5) * 1.6
		for y in range(maxi(int(top), 0), H):
			var c: Color
			if y < snow_line and peak_h < 85.0:
				c = SNOW_LIT if lit else SNOW_SHADE
			else:
				var band := clampi(int((y - top) / 22.0), 0, 2)
				c = MOUNT_LIT[2 - band] if lit else MOUNT_SHADE[2 - band]
				# прожилки на гранях
				if int(px + y * (1 if lit else -1)) % 23 == 0:
					c = c.darkened(0.12)
			var haze := clampf((y - 120.0) / 100.0, 0.0, 1.0)
			img.set_pixel(px, y, c.lerp(MOUNT_HAZE, haze * 0.85))
	return img


static func make_pines(seed: int) -> Image:
	var W := REPEAT
	var H := 140
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = hash([seed, 302])
	n.frequency = 1.0 / 160.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, 303])
	for x in W:  # холм под лесом
		var base := int(95.0 + _loop_noise(n, x, W) * 20.0)
		for y in range(base, H):
			img.set_pixel(x, y, PINE[0])
	var x := 0
	while x < W:
		var base := int(95.0 + _loop_noise(n, x, W) * 20.0) + 6
		_pine(img, x, base, rng.randi_range(24, 44))
		x += rng.randi_range(5, 11)
	return img


## Ель ступенями: светлый левый край, тёмный правый.
static func _pine(img: Image, cx: int, base: int, h: int) -> void:
	var W := img.get_width()
	var top := base - h
	for y in range(maxi(top, 0), mini(base, img.get_height())):
		var k := y - top
		var tier := k % 7
		var half := int(1 + k * 0.28 + tier * 0.55)
		for dx in range(-half, half + 1):
			var c: Color = PINE[1]
			if dx <= -half + 1:
				c = PINE[2]
			elif dx >= half - 1 or tier == 6:
				c = PINE[3]
			img.set_pixel(posmod(cx + dx, W), y, c)


static func make_forest(seed: int) -> Image:
	var W := REPEAT
	var H := 130
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = hash([seed, 304])
	n.frequency = 1.0 / 120.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, 305])
	# под кронами: тёмная чаща со стволами, книзу темнее
	for x in W:
		var base := int(96.0 + _loop_noise(n, x, W) * 14.0)
		for y in range(base, H):
			var t := clampf((y - base) / 30.0, 0.0, 1.0)
			var c := FOREST[0].lerp(FOREST_DEEP, t)
			if (x * 13 + 5) % 17 < 2:
				c = Color("24180f").lerp(FOREST_DEEP, t * 0.7)
			img.set_pixel(x, y, c)
	var balls: Array = []
	var x := 0
	while x < W:
		var base := 100.0 + _loop_noise(n, x, W) * 14.0
		var r := rng.randf_range(13, 21)
		var cy := base - rng.randf_range(22, 40)
		for y in range(int(cy), mini(int(base) + 2, H)):  # ствол
			for dx in 3:
				img.set_pixel(posmod(x + dx - 1, W), y, Color("2a1c14") if dx else Color("3e2a1c"))
		for k in rng.randi_range(3, 5):
			balls.append([Vector2(x + rng.randf_range(-r * 0.7, r * 0.7), cy + rng.randf_range(-r * 0.6, r * 0.3)), r * rng.randf_range(0.55, 0.8)])
		x += int(r * rng.randf_range(0.8, 1.2))
	balls.sort_custom(func(a, b): return a[0].y < b[0].y)
	for b in balls:
		_leaf_ball(img, b[0], b[1])
	return img


## Шар листвы: тёмный контур, свет сверху-слева, тень снизу-справа.
static func _leaf_ball(img: Image, c: Vector2, r: float) -> void:
	var W := img.get_width()
	for y in range(maxi(int(c.y - r) - 1, 0), mini(int(c.y + r) + 2, img.get_height())):
		for x in range(int(c.x - r) - 1, int(c.x + r) + 2):
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c)
			if d > r:
				continue
			var lit := (c - p).dot(Vector2(1, 1).normalized()) / r
			var col: Color = FOREST[2]
			if d > r - 1.0:
				col = FOREST[4]
			elif lit > 0.45:
				col = FOREST[3]
			elif lit < -0.3:
				col = FOREST[1]
			# фактура листвы: мелкие светлые и тёмные пятна
			var hsh := (x * 73 + y * 151) % 29
			if d < r - 1.5:
				if hsh == 0:
					col = col.lightened(0.18)
				elif hsh == 7 or hsh == 13:
					col = col.darkened(0.18)
			img.set_pixel(posmod(x, W), y, col)


static func make_clouds(rng: RandomNumberGenerator) -> Image:
	var W := REPEAT
	var H := 200
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var light := Color("e4eefa")
	var mid := Color("bcd2ee")
	var dark := Color("94b2de")
	for i in 7:
		var cx := rng.randf_range(0, W)
		var base := rng.randf_range(60, 180)
		var width := rng.randf_range(50, 110)
		var puffs: Array = []
		var k := 0.0
		while k < width:
			var r := rng.randf_range(9, 20) * (1.0 - absf(k / width - 0.5))
			puffs.append([Vector2(cx + k - width / 2.0, base - r * 0.6), maxf(r, 6.0)])
			k += rng.randf_range(8, 14)
		for y in range(maxi(int(base) - 40, 0), int(base) + 1):
			for x in range(int(cx - width / 2.0 - 25), int(cx + width / 2.0 + 25)):
				var p := Vector2(x + 0.5, y + 0.5)
				if p.y > base:
					continue
				var best := -INF
				for pf in puffs:
					best = maxf(best, pf[1] - p.distance_to(pf[0]))
				if best < 0.0:
					continue
				var from_bottom := base - p.y
				var col := Color.WHITE
				if from_bottom < 2.5:
					col = dark
				elif from_bottom < 6.0:
					col = mid
				elif best < 1.5:
					col = light
				img.set_pixel(posmod(x, W), y, col)
	return img


class _Sun:
	extends Control

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.1)
		var px := 6.0
		_disc(c, 13.0, px, Color(1, 0.95, 0.7, 0.10))  # ореол ступенями
		_disc(c, 10.5, px, Color(1, 0.95, 0.7, 0.14))
		_disc(c, 7.5, px, Color("ffd54a"))
		_disc(c, 6.5, px, Color("ffe680"))
		_disc(c, 4.5, px, Color("fff4c0"))

	func _disc(c: Vector2, r: float, px: float, col: Color) -> void:
		var n := int(ceil(r))
		for y in range(-n, n + 1):
			for x in range(-n, n + 1):
				if Vector2(x, y).length() <= r:
					draw_rect(Rect2(c + Vector2(x, y) * px - Vector2(px, px) / 2, Vector2(px, px)), col)
