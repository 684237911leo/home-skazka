class_name Player
extends CharacterBody2D
## Персонаж 12×28 px. Начало координат — центр тела.
## Кадры собираются кодом: модель в белье, поверх футболка и штаны (см. GDD).

const W := 12
const H := 28
const TILE := 16
const SPEED := 110.0
const ACCEL := 900.0
const GRAVITY := 900.0
## Прыжок на 2 блока с небольшим запасом.
const JUMP_HEIGHT := 2.25 * TILE
const MAX_FALL := 600.0
const JUMP_BUFFER := 0.12

const OUTLINE := Color("1b1420")

## Кадры: 0 стоит, 1..4 шаги, 5 прыжок.
const POSE_IDLE := 0
const POSE_JUMP := 5
const WALK_FRAMES := [1, 2, 3, 4]

## -1..1 от джойстика или клавиш.
var move_input := 0.0
var wear_shirt := true:
	set(v):
		wear_shirt = v
		_build_frames()
var wear_pants := true:
	set(v):
		wear_pants = v
		_build_frames()
var _jump_timer := 0.0
var _walk_t := 0.0
var _sprite: Sprite2D
var _frames: Array[ImageTexture] = []


func _init() -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(W, H)
	shape.shape = rect
	add_child(shape)
	floor_snap_length = 4.0
	floor_constant_speed = true
	safe_margin = 0.04
	_sprite = Sprite2D.new()
	add_child(_sprite)
	_build_frames()


func jump() -> void:
	_jump_timer = JUMP_BUFFER


## Клетки, которые занимает тело.
func cell_rect() -> Rect2i:
	var x0 := floori((position.x - W / 2.0) / TILE)
	var x1 := floori((position.x + W / 2.0 - 0.001) / TILE)
	var y0 := floori((position.y - H / 2.0) / TILE)
	var y1 := floori((position.y + H / 2.0 - 0.001) / TILE)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


func _physics_process(delta: float) -> void:
	var target := clampf(move_input, -1.0, 1.0) * SPEED
	velocity.x = move_toward(velocity.x, target, ACCEL * delta)
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
	if _jump_timer > 0.0:
		_jump_timer -= delta
		if is_on_floor():
			velocity.y = -sqrt(2.0 * GRAVITY * JUMP_HEIGHT)
			_jump_timer = 0.0
	move_and_slide()
	_animate(delta)


func _animate(delta: float) -> void:
	if absf(move_input) > 0.05:
		_sprite.flip_h = move_input < 0
	var pose := POSE_IDLE
	if not is_on_floor():
		pose = POSE_JUMP
		_walk_t = 0.0
	elif absf(velocity.x) > 5.0:
		_walk_t += delta * absf(velocity.x) / 18.0
		pose = WALK_FRAMES[int(_walk_t) % WALK_FRAMES.size()]
	else:
		_walk_t = 0.0
	_sprite.texture = _frames[pose]


# --- кадры -------------------------------------------------------------------
# Пропорции как в референсе: голова около 40% роста, большие глаза, корпус и ноги длиннее.
# Части тела рисуются по символьным картам (смотрит вправо) на поле 18×33,
# одежда перекрашивает тело, у каждой части контур в 1 px — итоговый кадр 22×36.
# Ноги и руки двигаются по позе, тело слегка опускается на широком шаге.

const _HEAD := [
	".....aaa.aaa.....",
	"....abbbabbbaa...",
	"...abbbcbbbcbba..",
	"..abcddcbbccddcba",
	".abbccbbbbbbccbba",
	".abbbbbbcbbbcbbba",
	".abbbbbcbSbbcSbbb",
	".abbbbSkSSSSSSSbb",
	".abbbsSSEESSSEESb",
	".abbbsSSWiSSSWiSs",
	"..abbsSSSSSSSSSSs",
	"..abb.sSSSSSrSSs.",
	"...a...ssSSSSss..",
]
const _TORSO := [
	".......sSSs.......",
	".....yyyTTTTt.....",
	"....yyTTTTTTtt....",
	"....ykTTTTTTtt....",
	"....yTTTTTTTtt....",
	"....yTTTTTTttt....",
	".....yTTTTTtt.....",
	".....yTTTTTtt.....",
	".....LLLGLLLL.....",
	".....QPPPPPPp.....",
]
const _COLORS := {
	"a": Color("24120a"), "b": Color("6e3c1c"), "c": Color("9c5a2a"), "d": Color("c88440"),
	"S": Color("f4c49c"), "s": Color("d8946c"), "k": Color("ffe2c6"), "r": Color("b0584a"),
	"E": Color("241830"), "W": Color("ffffff"), "i": Color("3a6ac0"),
	"T": Color("3a78d0"), "y": Color("6aaef2"), "t": Color("24508c"),
	"L": Color("5a3418"), "G": Color("f2c24a"),
	"Q": Color("6878a8"), "P": Color("46548a"), "p": Color("2c335c"),
	"B": Color("7a4626"), "O": Color("b07442"), "o": Color("32190c"),
	"U": Color("eeeae2"), "u": Color("bdb6ac"),
}
## Без футболки торс телесный; без штанов бёдра в белье, ноги телесные.
const _NO_SHIRT := {"T": "S", "y": "k", "t": "s"}
const _NO_PANTS := {"Q": "U", "P": "U", "p": "u", "L": "U", "G": "U"}
const _BARE_LEG := {"Q": "k", "P": "S", "p": "s"}

## Позы: [шаг передней ноги, задней, подъём передней, задней, опускание тела]
const _POSES := [
	[0, 0, 0, 0, 0],    # стоит
	[2, -2, 0, 0, 1],   # широкий шаг
	[0, 0, 0, 2, 0],    # проход: задняя нога поднята
	[-2, 2, 0, 0, 1],   # широкий шаг другой ногой
	[0, 0, 2, 0, 0],    # проход: передняя поднята
	[2, -1, 2, 0, 0],   # прыжок
]


func _build_frames() -> void:
	_frames.clear()
	for pose in _POSES:
		_frames.append(ImageTexture.create_from_image(make_frame_pose(pose)))
	if _sprite != null:
		_sprite.offset = Vector2(0, -3)
		_sprite.texture = _frames[POSE_IDLE]


## Кадр для тестов и отладки: стоит или прыгает.
func make_frame(_step: int, jumping: bool) -> Image:
	return make_frame_pose(_POSES[POSE_JUMP if jumping else POSE_IDLE])


## Части рисуются слоями, каждый слой со своим контуром: задние рука и нога,
## тело с головой, передняя нога, передняя рука. Так руки отделены от торса.
func make_frame_pose(pose: Array) -> Image:
	var img := Image.create(FRAME_W, FRAME_H, false, Image.FORMAT_RGBA8)
	var bob: int = pose[4]
	var part := Image.create(FRAME_W, FRAME_H, false, Image.FORMAT_RGBA8)
	_leg(part, 5, pose[1], pose[3], true)
	_arm(part, 3, -pose[1] / 2, bob, true)
	_layer(img, part)
	_map(part, _TORSO, 13 + bob)
	_map(part, _HEAD, 0 + bob, 1)
	_layer(img, part)
	_leg(part, 9, pose[0], pose[2], false)
	_layer(img, part)
	_arm(part, 13, -pose[0] / 2, bob, false)
	_layer(img, part)
	return img


const FRAME_W := 22
const FRAME_H := 36


## Положить слой с контуром поверх кадра и очистить слой.
func _layer(img: Image, part: Image) -> void:
	for y in FRAME_H:
		for x in FRAME_W:
			if part.get_pixel(x, y).a > 0.0:
				img.set_pixel(x, y, part.get_pixel(x, y))
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < FRAME_W and q.y < FRAME_H and part.get_pixel(q.x, q.y).a > 0.0:
					img.set_pixel(x, y, OUTLINE)
					break
	part.fill(Color(0, 0, 0, 0))


func _color(ch: String) -> Color:
	if not wear_shirt and _NO_SHIRT.has(ch):
		ch = _NO_SHIRT[ch]
	return _COLORS[ch]


## Карта символов в кадр; строки ниже 20 (пояс, бёдра) — под штанами.
func _map(img: Image, rows: Array, top: int, left := 0) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if ch == ".":
				continue
			if not wear_pants and _NO_PANTS.has(ch):
				ch = _NO_PANTS[ch]
			_put(img, x + left, top + y, _color(ch))


## Нога 3 px в трёх тонах: бедро (23–24), голень со сдвигом step (25–29),
## ботинок 4 px носком вперёд (30–32): светлый отворот, тёмная подошва.
func _leg(img: Image, x: int, step: int, lift: int, is_back: bool) -> void:
	var pal := ["Q", "P", "p"]
	for y in range(23, 30):
		var dx := 0 if y < 25 else (step / 2 if y < 26 else step)
		var yy := y - (lift if y >= 25 else lift / 2)
		for k in 3:
			var ch: String = pal[k]
			if not wear_pants:
				ch = _BARE_LEG[ch]
			var c := _color(ch)
			_put(img, x + k + dx, yy, c.darkened(0.22) if is_back else c)
	var boot := [["O", "O", "B", "B", "."], ["O", "B", "B", "B", "B"], ["o", "o", "o", "o", "o"]]
	for r in 3:
		for k in 5:
			if boot[r][k] == ".":
				continue
			var c: Color = _COLORS[boot[r][k]]
			_put(img, x + k - 1 + step, 30 + r - lift, c.darkened(0.22) if is_back else c)


## Рука: рукав 3 px (14–16), предплечье 2 px со сдвигом swing (17–20), кисть (21).
func _arm(img: Image, x: int, swing: int, bob: int, is_back: bool) -> void:
	for y in range(14, 22):
		var dx := 0 if y < 17 else swing
		var w := 3 if y < 17 else 2
		for k in w:
			var ch: String = ["y", "T", "t"][k]
			if y >= 17:
				ch = "S" if k == 0 else "s"
			if y == 21:
				ch = "k" if k == 0 else "S"
			var c := _color(ch)
			_put(img, x + k + dx, y + bob, c.darkened(0.25) if is_back else c)


func _put(img: Image, x: int, y: int, c: Color) -> void:
	# поле сдвинуто внутрь кадра под контур
	var p := Vector2i(x + 2, y + 2)
	if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
		img.set_pixel(p.x, p.y, c)


## Контур в 1 px вокруг непрозрачных пикселей.
func _outline(img: Image) -> void:
	var src := img.duplicate() as Image
	for y in img.get_height():
		for x in img.get_width():
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and src.get_pixel(q.x, q.y).a > 0.0:
					img.set_pixel(x, y, OUTLINE)
					break
