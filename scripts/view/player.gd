class_name Player
extends CharacterBody2D
## Персонаж 14×44 px — 3 блока роста, как в Terraria (решение пользователя).
## Начало координат — центр тела. Кадры берутся из листа assets/sprites/hero.png
## (рисуется по картам пикселей скриптом tools/art/hero.py).

const W := 14
const H := 44
const TILE := 16
const SPEED := 110.0
const ACCEL := 900.0
const GRAVITY := 900.0
## Прыжок на 2 блока с небольшим запасом.
const JUMP_HEIGHT := 2.25 * TILE
const MAX_FALL := 600.0
const JUMP_BUFFER := 0.12

const SHEET := "res://assets/sprites/hero.png"
const FRAME := Vector2i(44, 56)
## Порядок кадров в листе (как POSES в tools/art/hero.py).
const IDLE := [0, 1]
const WALK := [2, 3, 4, 5, 6, 7]
const JUMP := 8
const FALL := 9
const DIG := [10, 11, 12]

## -1..1 от джойстика или клавиш.
var move_input := 0.0
## Герой копает: играет взмахи киркой.
var working := false
var _jump_timer := 0.0
var _anim_t := 0.0
var _sprite: Sprite2D
var _frames: Array[AtlasTexture] = []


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
	var sheet: Texture2D = load(SHEET)
	for i in sheet.get_width() / FRAME.x:
		var a := AtlasTexture.new()
		a.atlas = sheet
		a.region = Rect2(i * FRAME.x, 0, FRAME.x, FRAME.y)
		_frames.append(a)
	# низ ботинок на низу хитбокса
	# +1: нижняя строка кадра пустая, ботинки ставим ровно на верх блока
	_sprite.offset = Vector2(1, H / 2.0 - FRAME.y / 2.0 + 1.0)
	_sprite.texture = _frames[IDLE[0]]


## Картинка кадра (для портрета и меню).
static func frame_image(index: int) -> Image:
	var sheet: Texture2D = load(SHEET)
	return sheet.get_image().get_region(Rect2i(index * FRAME.x, 0, FRAME.x, FRAME.y))


func jump() -> void:
	_jump_timer = JUMP_BUFFER


## Повернуться лицом к точке мира по x.
func face_toward(x: float) -> void:
	if absf(x - position.x) > 2.0:
		_set_flip(x < position.x)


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


func _set_flip(left: bool) -> void:
	_sprite.flip_h = left
	# тело в кадре чуть левее центра: при развороте сдвиг зеркалится
	_sprite.offset.x = -1.0 if left else 1.0


func _animate(delta: float) -> void:
	if absf(move_input) > 0.05:
		_set_flip(move_input < 0)
	_anim_t += delta
	var f: int
	if not is_on_floor():
		f = JUMP if velocity.y < 0.0 else FALL
	elif absf(velocity.x) > 5.0:
		f = WALK[int(_anim_t * absf(velocity.x) / 14.0) % WALK.size()]
	elif working:
		# замах, над головой, удар — удар держится дольше
		f = DIG[mini(int(fmod(_anim_t, 0.5) * 8.0), 2)]
	else:
		f = IDLE[int(_anim_t * 1.6) % IDLE.size()]
	_sprite.texture = _frames[f]
