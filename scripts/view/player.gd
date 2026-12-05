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
# Чиби-пропорции: крупная голова, лохматые волосы, глаза в 3/4. Кадр рисуется
# по символьным картам 14×28 (смотрит вправо), одежда перекрашивает части тела,
# затем добавляется контур в 1 px — итог 16×30.

const _HEAD := [
	"....jjHHH.....",
	"..jjHHHHHHh...",
	".jHHHHHHHHHh..",
	".HHHHjHHHHHHh.",
	"HHHHHHHHHHHHh.",
	"HHhHSSHHSHHHh.",
	"HhHkSSSSSSSHh.",
	"HhSkSWESSWESh.",
	"HhSSSWESSWESs.",
	".hSSSSSSSSSSs.",
	"..hSSSSSmmSs..",
	"...sSSSSSSs...",
]
const _BODY := [
	".....sSSs.....",
	"...kSSSSSSs...",
	"..kSSSSSSSSs..",
	"..SSSSSSSSSs..",
	"..SsSSSSSSsS..",
	"..SsSSSSSSsS..",
	"..SsUUUUUUsS..",
	"..ssUUUUUUss..",
	"....UUUuUU....",
]
const _LEGS := {
	"idle": [
		"....SSs.SSs...",
		"....SSs.SSs...",
		"....SSs.SSs...",
		"....SSs.SSs...",
		"....SSs.SSs...",
		"...BBBb.BBBb..",
		"...bbbb.bbbb..",
	],
	"stride": [
		"....SSs.SSs...",
		"....SSs..SSs..",
		"...SSs...SSs..",
		"...SSs....SSs.",
		"..SSs.....SSs.",
		".BBBb.....BBBb",
		".bbbb.....bbbb",
	],
	"pass": [
		"....SSs.SSs...",
		".....SSsSs....",
		".....SSsSs....",
		".....SSSs.....",
		".....SSSs.....",
		"....BBBBBb....",
		"....bbbbbb....",
	],
	"jump": [
		"....SSs.SSs...",
		"....SSs..SSs..",
		"...SSs....SSs.",
		"...SSs....BBBb",
		"..BBBb....bbbb",
		"..bbbb........",
		"..............",
	],
}
const _PAL := {
	"H": Color("6b3f22"), "h": Color("4a2a16"), "j": Color("94603a"),
	"S": Color("f0bf98"), "s": Color("d39470"), "k": Color("ffdcbd"), "m": Color("b8705a"),
	"E": Color("2a1c2e"), "W": Color("ffffff"),
	"U": Color("e8e8ee"), "u": Color("b8b8c6"),
	"B": Color("5a3a22"), "b": Color("3a2414"),
}
const _SHIRT := {"S": Color("3d6fb8"), "k": Color("5b8fd6"), "s": Color("2c4f8a")}
const _PANTS := {"S": Color("4a4f6e"), "s": Color("343852"), "U": Color("4a4f6e"), "u": Color("343852")}
const _BELT := Color("3a2414")
const _BUCKLE := Color("e0b050")


func _build_frames() -> void:
	_frames.clear()
	for legs in ["idle", "stride", "pass", "stride", "pass", "jump"]:
		_frames.append(ImageTexture.create_from_image(make_frame_named(legs)))
	if _sprite != null:
		_sprite.texture = _frames[POSE_IDLE]


## Для отладки и тестов: кадр по номеру позы.
func make_frame(_step: int, jumping: bool) -> Image:
	return make_frame_named("jump" if jumping else "idle")


func make_frame_named(legs: String) -> Image:
	var rows: Array = _HEAD + _BODY + _LEGS[legs]
	var img := Image.create(16, 30, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if ch == ".":
				continue
			var c: Color = _PAL[ch]
			# футболка: торс и короткие рукава
			if wear_shirt and y >= 13 and y <= 17 and (x >= 3 and x <= 10 or y <= 15):
				c = _SHIRT.get(ch, c)
			# штаны: бельё и ноги до ботинок
			if wear_pants and y >= 18 and y <= 25 and _PANTS.has(ch) and not (y <= 19 and (x <= 3 or x >= 10)):
				c = _PANTS[ch]
			img.set_pixel(x + 1, y + 1, c)
	if wear_pants:
		for x in range(5, 11):
			img.set_pixel(x, 19, _BELT)
		img.set_pixel(8, 19, _BUCKLE)
	if wear_shirt:
		img.set_pixel(7, 14, Color("2c4f8a"))  # ворот
		img.set_pixel(8, 14, Color("2c4f8a"))
	_outline(img)
	return img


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
