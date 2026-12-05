class_name Player
extends CharacterBody2D
## Персонаж 12×28 px. Начало координат — центр тела.
## Рисуется слоями: модель в белье, поверх футболка и штаны (см. GDD).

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

const SKIN := Color(0.93, 0.76, 0.6)
const HAIR := Color(0.3, 0.2, 0.12)
const UNDERWEAR := Color(0.92, 0.92, 0.88)
const SHIRT := Color(0.25, 0.45, 0.75)
const PANTS := Color(0.35, 0.28, 0.22)
const SHOES := Color(0.2, 0.15, 0.1)

## -1..1 от джойстика или клавиш.
var move_input := 0.0
var wear_shirt := true
var wear_pants := true
var _jump_timer := 0.0
var _facing := 1
var _walk_t := 0.0


func _init() -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(W, H)
	shape.shape = rect
	add_child(shape)
	floor_snap_length = 4.0
	floor_constant_speed = true
	safe_margin = 0.04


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
	if absf(move_input) > 0.05:
		_facing = 1 if move_input > 0 else -1
	if is_on_floor() and absf(velocity.x) > 5.0:
		_walk_t += delta * absf(velocity.x) / 12.0
	else:
		_walk_t = 0.0
	queue_redraw()


func _draw() -> void:
	var f := _facing
	var step := int(round(sin(_walk_t * 2.0) * 1.5)) if _walk_t > 0.0 else 0
	var lift_l := maxi(step, 0)
	var lift_r := maxi(-step, 0)
	# --- модель в белье ---
	# ноги (y 4..14), при ходьбе по очереди приподнимаются
	_r(-4, 4, 3, 10 - lift_l, SKIN)
	_r(1, 4, 3, 10 - lift_r, SKIN)
	# руки
	_r(-6, -6, 2, 9, SKIN)
	_r(4, -6, 2, 9, SKIN)
	# торс
	_r(-4, -6, 8, 10, SKIN)
	_r(-4, 2, 8, 3, UNDERWEAR)  # бельё
	# голова
	_r(-4, -14, 8, 8, SKIN)
	_r(-4, -14, 8, 2, HAIR)
	_r(-4 if f > 0 else 2, -12, 2, 3, HAIR)
	_r(1 if f > 0 else -2, -11, 1, 1, Color.BLACK)  # глаз
	# --- одежда поверх ---
	if wear_pants:
		_r(-4, 2, 8, 4, PANTS)
		_r(-4, 4, 3, 8 - lift_l, PANTS)
		_r(1, 4, 3, 8 - lift_r, PANTS)
	if wear_shirt:
		_r(-4, -6, 8, 8, SHIRT)
		_r(-6, -6, 2, 4, SHIRT)
		_r(4, -6, 2, 4, SHIRT)
	# обувь
	_r(-4, 12 - lift_l, 3, 2, SHOES)
	_r(1, 12 - lift_r, 3, 2, SHOES)


func _r(x: int, y: int, w: int, h: int, c: Color) -> void:
	draw_rect(Rect2(x, y, w, h), c)
