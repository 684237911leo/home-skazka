class_name Backdrop
extends Node2D
## Глубокий фон из картинок художника (assets/sprites/bg/, см. LAYERS.md там же):
## небо и солнце неподвижно на экране, за ними слоями облака, дальние и ближние горы,
## дальний и ближний лес. Слои двигаются медленнее мира (параллакс) и повторяются по X.

const BG_DIR := "res://assets/sprites/bg/"
const BLOCK_DIR := "res://assets/sprites/blocks/"
const Blob := preload("res://scripts/view/blob47.gd")
## Экран в пикселях мира при камере ZOOM 3: картинки неба и солнца увеличиваются так же.
const SKY_SCALE := 3.0
const SUN_POS := Vector2(292, 10)
## Слои: файл, ширина повтора, параллакс по X и Y, низ слоя относительно верха травы
## у старта (минус — выше), автопрокрутка по X.
const LAYERS := [
	["mountains_far", 1024, 0.10, 0.76, -24, 0.0],
	["mountains_near", 1024, 0.25, 0.82, -14, 0.0],
	["forest_far", 512, 0.45, 0.9, 2, 0.0],
	["forest_near", 512, 0.65, 0.94, 14, 0.0],
]
const CLOUDS := ["clouds", 1024, 0.05, 0.5, -5.0]
## Облака: верх ленты на столько пикселей ниже верха экрана у старта.
const CLOUDS_TOP := 6.0

## Верхний край экрана в мире, при котором слои стоят на своих местах.
var _ref_top := 0.0


## horizon_y — высота поверхности мира у старта в пикселях;
## ref_top — верх экрана в мире, когда камера у старта (0 — без камеры, как в меню).
func setup(horizon_y: float, _seed: int, ref_top := 0.0) -> void:
	_ref_top = ref_top
	for c in get_children():
		c.queue_free()
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -100
	add_child(sky_layer)
	var sky := TextureRect.new()
	sky.texture = load(BG_DIR + "sky.png")
	sky.stretch_mode = TextureRect.STRETCH_TILE
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sky.scale = Vector2(SKY_SCALE, SKY_SCALE)
	sky.size = Vector2(1280.0 / SKY_SCALE + 64.0, 240.0)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(sky)
	var sun := Sprite2D.new()
	sun.texture = load(BG_DIR + "sun.png")
	sun.centered = false
	sun.scale = Vector2(SKY_SCALE, SKY_SCALE)
	sun.position = SUN_POS * SKY_SCALE
	sky_layer.add_child(sun)
	var cl: Array = CLOUDS
	_add_layer(cl[0], ref_top + CLOUDS_TOP, cl[1], Vector2(cl[2], cl[3]), Vector2(cl[4], 0), false)
	for l: Array in LAYERS:
		var tex: Texture2D = load(BG_DIR + l[0] + ".png")
		_add_layer(l[0], horizon_y + l[4] - tex.get_height(), l[1], Vector2(l[2], l[3]), Vector2(l[5], 0), true)


## Полоса земли с дёрном под пейзажем в меню (из атласов блоков художника).
func add_ground(top: float, width: float) -> void:
	var w := (int(width) / 16 + 2) * 16
	var rows := 3
	var img := Image.create(w, rows * 16, false, Image.FORMAT_RGBA8)
	var grass: Image = (load(BLOCK_DIR + "grass.png") as Texture2D).get_image()
	var dirt: Image = (load(BLOCK_DIR + "dirt.png") as Texture2D).get_image()
	# верхний ряд: сверху воздух, по бокам и снизу земля; ниже — земля со всех сторон
	var top_mask := Blob.E | Blob.W | Blob.S | Blob.SE | Blob.SW
	for cy in rows:
		for cx in w / 16:
			var src := grass if cy == 0 else dirt
			var at := Blob.coords(Vector2i(cx, cy), top_mask if cy == 0 else 255)
			img.blit_rect(src, Rect2i(at * 16, Vector2i(16, 16)), Vector2i(cx * 16, cy * 16))
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.centered = false
	s.position = Vector2(0, top)
	add_child(s)


## Слой параллакса: картинка с повтором по X; under — под картинкой до низа карты
## тянется её нижний ряд, чтобы снизу не просвечивало небо.
func _add_layer(file: String, top: float, repeat: int, scroll: Vector2, autoscroll: Vector2, under: bool) -> void:
	var tex: Texture2D = load(BG_DIR + file + ".png")
	# Слой с scroll_scale < 1 сдвигается на (1 - scale) от смещения камеры;
	# компенсируем, чтобы у старта он стоял там, где задан.
	var y := top - _ref_top * (1.0 - scroll.y)
	var p := Parallax2D.new()
	p.scroll_scale = scroll
	p.repeat_size = Vector2(repeat, 0)
	p.repeat_times = maxi(3, ceili(2048.0 / repeat))
	p.autoscroll = autoscroll
	if under:
		var fill := Sprite2D.new()
		fill.texture = tex
		fill.centered = false
		fill.region_enabled = true
		fill.region_rect = Rect2(0, tex.get_height() - 1, tex.get_width(), 1)
		fill.position = Vector2(0, y + tex.get_height() - 1)
		fill.scale = Vector2(1, 8000)
		p.add_child(fill)
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = Vector2(0, y)
	p.add_child(s)
	add_child(p)
