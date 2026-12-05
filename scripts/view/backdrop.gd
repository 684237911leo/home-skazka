class_name Backdrop
extends Node2D
## Небо с градиентом и солнцем (неподвижно на экране), за ним дальние и ближние
## холмы и облака, которые двигаются медленнее мира (параллакс). Всё рисуется кодом.

const REPEAT := 2048.0
const SKY_TOP := Color("2f63c8")
const SKY_HORIZON := Color("a9dcf7")


## horizon_y — примерная высота поверхности мира в пикселях.
func setup(horizon_y: float, seed: int) -> void:
	for c in get_children():
		c.queue_free()
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -100
	add_child(sky_layer)
	var sky := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, SKY_TOP)
	grad.set_color(1, SKY_HORIZON)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 128
	sky.texture = tex
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(sky)
	var sun := _Sun.new()
	sky_layer.add_child(sun)
	_add_layer(_Clouds.new(seed, horizon_y), Vector2(0.06, 0.5), Vector2(-4, 0))
	_add_layer(_Hills.new(seed, 1, horizon_y - 200.0, 110.0, Color("6f8fc4"), Color("9db6dd"), _Hills.MOUNTAINS), Vector2(0.1, 0.8), Vector2.ZERO)
	_add_layer(_Hills.new(seed, 2, horizon_y - 150.0, 80.0, Color("3f7a6e"), Color("5a9a7d"), _Hills.FOREST), Vector2(0.25, 0.88), Vector2.ZERO)
	_add_layer(_Hills.new(seed, 3, horizon_y - 70.0, 50.0, Color("2f6440"), Color("4a8a4c"), _Hills.FOREST), Vector2(0.45, 0.94), Vector2.ZERO)


func _add_layer(node: Node2D, scale: Vector2, autoscroll: Vector2) -> void:
	var p := Parallax2D.new()
	p.scroll_scale = scale
	p.repeat_size = Vector2(REPEAT, 0)
	p.repeat_times = 3
	p.autoscroll = autoscroll
	p.add_child(node)
	add_child(p)


class _Sun:
	extends Control

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var c := Vector2(size.x * 0.36, size.y * 0.16)
		for i in 3:
			draw_circle(c, 64.0 + i * 22.0, Color(1, 0.97, 0.8, 0.05))
		# пиксельное солнце: ступенчатый круг
		var px := 6.0
		for y in range(-7, 8):
			for x in range(-7, 8):
				var d := Vector2(x, y).length()
				if d <= 7.2:
					var col := Color("fff3b0") if d > 5.5 else Color("fffbe6")
					draw_rect(Rect2(c + Vector2(x, y) * px - Vector2(px, px) / 2, Vector2(px, px)), col)


## Дальний слой из пиксельных столбиков: горы со снегом или холмы с лесом.
class _Hills:
	extends Node2D
	const MOUNTAINS := 0
	const FOREST := 1
	const STEP := 2.0
	var _tops := PackedFloat32Array()
	var _color: Color
	var _rim: Color
	var _style: int
	var _snow_y: float
	var _trees := []  # [x, y, r, сосна?]

	func _init(seed: int, salt: int, base_y: float, amp: float, color: Color, rim: Color, style: int) -> void:
		_color = color
		_rim = rim
		_style = style
		_snow_y = base_y - amp * 0.45
		var n := FastNoiseLite.new()
		n.seed = hash([seed, 100 + salt])
		n.frequency = 1.0 / (260.0 if style == MOUNTAINS else 220.0)
		n.fractal_octaves = 4
		if style == MOUNTAINS:
			n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		var cols := int(Backdrop.REPEAT / STEP)
		var r := Backdrop.REPEAT / TAU
		for i in cols:
			# шум по кругу: повтор через REPEAT без шва
			var a := i * STEP / Backdrop.REPEAT * TAU
			var v := n.get_noise_2d(cos(a) * r, sin(a) * r)
			_tops.append(roundf((base_y - v * amp) / 2.0) * 2.0)
		if style == FOREST:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([seed, 150 + salt])
			var x := 0.0
			while x < Backdrop.REPEAT:
				var top := _tops[int(x / STEP) % cols]
				_trees.append([x, top, rng.randf_range(6, 12), rng.randf() < 0.35])
				x += rng.randf_range(8, 18)

	func _draw() -> void:
		for i in _tops.size():
			var x := i * STEP
			var top := _tops[i]
			draw_rect(Rect2(x, top, STEP, 8000.0), _color)
			if _style == MOUNTAINS:
				# свет слева от гребня, снег на вершинах
				var slope := top - _tops[i - 1] if i > 0 else 0.0
				var c := _rim if slope < 0 else _color.darkened(0.08)
				draw_rect(Rect2(x, top, STEP, 18.0), c)
				if top < _snow_y:
					draw_rect(Rect2(x, top, STEP, minf(_snow_y - top, 14.0)), Color("eef4ff") if slope < 0 else Color("c9d6ee"))
			else:
				draw_rect(Rect2(x, top, STEP, 2.0), _rim)
		for t in _trees:
			var tx: float = t[0]
			var ty: float = t[1]
			var tr: float = t[2]
			if t[3]:  # ель: ступенчатый треугольник
				var h := tr * 3.0
				for k in int(h / 2.0):
					var w := (k + 1) * 2.0 * tr / h * 2.0
					draw_rect(Rect2(tx - w / 2.0, ty - h + k * 2.0, w, 2.0), _color.darkened(0.12))
				draw_rect(Rect2(tx - 1, ty - h, 2, 2), _rim)
			else:  # лиственное: круглая крона
				draw_circle(Vector2(tx, ty - tr * 0.8), tr, _color.darkened(0.05))
				draw_circle(Vector2(tx - tr * 0.3, ty - tr * 1.1), tr * 0.55, _rim)


class _Clouds:
	extends Node2D
	var _clouds := []

	func _init(seed: int, horizon_y: float) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, 200])
		for i in 7:
			var puffs := []
			var w := rng.randi_range(3, 6)
			for k in w:
				puffs.append(Vector2(k * 10 + rng.randi_range(-2, 2), -rng.randi_range(4, 12)))
			_clouds.append({
				"pos": Vector2(rng.randf() * Backdrop.REPEAT, horizon_y - rng.randf_range(260, 460)),
				"puffs": puffs,
			})

	func _draw() -> void:
		var white := Color(1, 1, 1)
		var shade := Color("cfe3f4")
		for c in _clouds:
			var p: Vector2 = c["pos"]
			var n: int = c["puffs"].size()
			for q in c["puffs"]:
				var cp: Vector2 = p + q + Vector2(6, 4)
				var r: float = 7.0 - q.y * 0.4
				draw_circle(cp + Vector2(1, 2), r, shade)
				draw_circle(cp, r, white)
			draw_rect(Rect2(p + Vector2(-2, 2), Vector2(n * 10 + 14, 6)), shade)
			draw_rect(Rect2(p + Vector2(0, 0), Vector2(n * 10 + 10, 5)), white)
