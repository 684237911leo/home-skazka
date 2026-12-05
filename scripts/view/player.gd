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

## Анимации героя — полосы кадров assets/sprites/hero/hero_<имя>.png
## (рисуются скриптом tools/art/hero_v3.py по скелету). Кадр 32×48, ноги на нижней
## строке; у копания кадр 48×56 (место под кирку), у стройки 48×48 (рука вперёд).
## Стоит — лицом к игроку (idle), всё движение и действия — в профиль вправо,
## влево — отражением. Между видами — 3 кадра поворота (turn), обратно — задом наперёд.
const HERO_DIR := "res://assets/sprites/hero/"
## имя: [ширина кадра, высота, кадров в секунду, по кругу]
const ANIMS := {
	"idle": [32, 48, 8.0, true],    # 12 кадров: дыхание, моргание раз в цикл
	"turn": [32, 48, 18.0, false],  # 3 кадра: взгляд вбок, 3/4, профиль; обратно — задом наперёд
	"walk": [32, 48, 14.0, true],   # 12 кадров, 2 шага
	"run": [32, 48, 16.0, true],    # 10 кадров, в каждом шаге кадр полёта
	"jump": [32, 48, 12.0, false],  # 5: присед, глубже, толчок, взлёт, вершина
	"fall": [32, 48, 10.0, true],   # 4
	"land": [32, 48, 14.0, false],  # 4: удар, выпрямление, стойка
	"mine": [48, 56, 12.0, true],   # 10: подъём, замах, взмах, удар 2 кадра, отдача, возврат
	"build": [48, 48, 10.0, false], # 6
}
## Быстрее этого — бег, медленнее — шаг.
const RUN_FROM := 80.0

## -1..1 от джойстика или клавиш.
var move_input := 0.0
## Герой копает: играет взмахи киркой.
var working := false
var _jump_timer := 0.0
var _sprite: AnimatedSprite2D
var _was_on_floor := true
## Вид: false — лицом к игроку, true — в профиль.
var _side := false
## Сколько ещё держать кадр поворота.
var _turn_t := 0.0
## Поворот длится ровно столько, сколько его 3 кадра.
const TURN_TIME := 3.0 / 18.0
## Номера кадров прыжка: толчок и вершина.
const JUMP_PUSH := 2
const JUMP_APEX := 4
## Короткие анимации (приземление, стройка) доигрывают до конца.
var _oneshot := ""


func _init() -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(W, H)
	shape.shape = rect
	add_child(shape)
	floor_snap_length = 4.0
	floor_constant_speed = true
	safe_margin = 0.04
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = _build_frames()
	add_child(_sprite)
	_sprite.animation_finished.connect(func() -> void: _oneshot = "")
	_play("idle")


static func _build_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for name: String in ANIMS:
		var a: Array = ANIMS[name]
		var sheet: Texture2D = load(HERO_DIR + "hero_%s.png" % name)
		sf.add_animation(name)
		sf.set_animation_speed(name, a[2])
		sf.set_animation_loop(name, a[3])
		for i in sheet.get_width() / int(a[0]):
			var t := AtlasTexture.new()
			t.atlas = sheet
			t.region = Rect2(i * int(a[0]), 0, a[0], a[1])
			sf.add_frame(name, t, _frame_duration(name, i))
	return sf


## Длительность кадра в долях: удар киркой держится дольше, моргание короткое.
## Длительность кадра в долях 1/fps. Задержки (замах, удар) нарисованы отдельными
## кадрами, поэтому все кадры равные.
static func _frame_duration(_name: String, _i: int) -> float:
	return 1.0


func _play(name: String, from_frame := -1) -> void:
	if _sprite.animation != name:
		_sprite.play(name)
		if from_frame >= 0:
			_sprite.frame = from_frame
		# низ кадра — низ хитбокса (ноги на верхе блока)
		var h: int = ANIMS[name][1]
		_sprite.offset.y = H / 2.0 - h / 2.0
	elif not _sprite.is_playing() and ANIMS[name][3]:
		_sprite.play(name)


## Картинка кадра анимации (для портрета и меню).
static func frame_image(index: int, anim := "idle") -> Image:
	var a: Array = ANIMS[anim]
	var sheet: Texture2D = load(HERO_DIR + "hero_%s.png" % anim)
	return sheet.get_image().get_region(Rect2i(index * int(a[0]), 0, a[0], a[1]))


## Сыграть движение руки при постройке блока.
func use_hand() -> void:
	_oneshot = "build"
	_sprite.stop()
	_play("build")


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


## Поворот: фронт → профиль вперёд по кадрам, профиль → фронт — те же кадры назад.
func _start_turn(back: bool) -> void:
	if back:
		_sprite.play_backwards("turn")
	else:
		_sprite.play("turn")
	_sprite.speed_scale = 1.0
	_sprite.offset.y = H / 2.0 - ANIMS["turn"][1] / 2.0


func _set_flip(left: bool) -> void:
	_sprite.flip_h = left


func _animate(delta: float) -> void:
	if absf(move_input) > 0.05:
		_set_flip(move_input < 0)
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor and velocity.y >= 0.0:
		_oneshot = "land"
		_sprite.stop()
	_was_on_floor = on_floor
	# в профиль — когда движется, в воздухе или работает; стоит — лицом к игроку
	var want_side := not on_floor or absf(velocity.x) > 5.0 or working or _oneshot != ""
	if want_side != _side:
		_side = want_side
		_turn_t = TURN_TIME if on_floor else 0.0
		if _turn_t > 0.0:
			_start_turn(not want_side)
	if _turn_t > 0.0 and on_floor:
		_turn_t -= delta
		return
	_sprite.speed_scale = 1.0
	if not on_floor:
		_oneshot = ""
		if velocity.y < -60.0:
			# прыжок мгновенный: присед (кадры 0–1) проскакиваем, с толчка до вершины
			_play("jump", JUMP_PUSH)
		elif velocity.y < 60.0:
			_play("jump", JUMP_APEX)
			_sprite.frame = JUMP_APEX
			_sprite.pause()
		else:
			_play("fall")
		return
	if absf(velocity.x) > 5.0:
		_oneshot = ""
		var running := absf(velocity.x) > RUN_FROM
		_play("run" if running else "walk")
		if not running:
			# шаг быстрее при большей скорости, чтобы стопа меньше скользила
			_sprite.speed_scale = clampf(absf(velocity.x) / 60.0, 0.6, 1.3)
	elif working:
		_oneshot = ""
		_play("mine")
	elif _oneshot != "":
		_play(_oneshot)
	else:
		_play("idle")
