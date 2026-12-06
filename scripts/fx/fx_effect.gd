class_name FxEffect
extends Node2D
## Один эффект из fx.json (тред 1-15): полосы кадров, частицы, свечение, цифры.
## Создаётся через FX.spawn, сам удаляется, когда всё отыграло.
##
## Частицы свои, а не CPUParticles2D: позиции каждой частицы округляются до пикселя
## (пиксель-арт без дрожания и размытия), кадр частицы выбирается по виду или возрасту,
## поведение одинаково на любом рендерере и проверяется headless через advance().

signal finished

@export var fx_name: StringName
var params: Dictionary = {}
var time := 0.0
## Сколько секунд эффект испускает/крутится; < 0 — пока не вызвали stop().
var duration := 0.0

var _layers: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _ready_done := false
var _done := false


func _ready() -> void:
	setup()


func _process(delta: float) -> void:
	advance(delta)


## Прочитать описание из fx.json и подготовить слои (вызывается в _ready).
func setup() -> void:
	if _ready_done:
		return
	_ready_done = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = position.round()
	var cfg := FX.config(fx_name)
	if cfg.is_empty():
		push_warning("FxEffect: нет описания %s" % fx_name)
		_finish()
		return
	duration = float(cfg.get("duration", 0.5))
	if params.has("duration") and float(params.duration) != 0.0:
		duration = float(params.duration)
	if params.has("seed"):
		_rng.seed = int(params.seed)
	else:
		_rng.randomize()
	if params.has("tint"):
		modulate = params.tint
	if bool(params.get("flip", false)):
		scale = Vector2(-1, 1)
	for l in cfg.get("layers", []):
		_layers.append(_make_layer(l))


## Перестать испускать: частицы долетают, полосы кадров обрываются, затем узел удаляется.
func stop() -> void:
	duration = minf(time, duration) if duration >= 0.0 else time


func is_done() -> bool:
	return _done


## Живые частицы во всех слоях (для тестов и отладки).
func particle_count() -> int:
	var n := 0
	for L in _layers:
		if L.type == "particles":
			n += (L.parts as Array).size()
	return n


## Шаг времени. Вызывается из _process; тесты зовут вручную.
func advance(delta: float) -> void:
	if _done or not _ready_done:
		return
	time += delta
	var emitting := duration < 0.0 or time < duration
	var alive := false
	for L in _layers:
		match L.type:
			"anim":
				alive = _tick_anim(L, emitting) or alive
			"particles":
				alive = _tick_particles(L, delta, emitting) or alive
			"glow":
				_tick_glow(L, emitting)
			"number":
				alive = emitting or alive
	queue_redraw()
	if not emitting and not alive:
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	queue_free()


# --- слои -----------------------------------------------------------------------

func _make_layer(c: Dictionary) -> Dictionary:
	var L := {type = String(c.get("type", "")), cfg = c}
	if c.has("tex"):
		L.tex = FX.texture(String(c.tex))
		L.w = int(c.get("w", 1))
		L.h = int(c.get("h", 1))
		L.frames = int(c.get("frames", 1))
	match L.type:
		"anim":
			L.frame = 0
			L.offset = _vec(c.get("offset", [0, 0]))
		"particles":
			L.parts = []
			L.acc = 0.0
			L.burst_done = false
		"glow":
			var s := Sprite2D.new()
			s.texture = L.tex
			s.centered = true
			s.position = _vec(c.get("center", [0, 0]))
			s.scale = Vector2.ONE * float(c.get("scale", 1))
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var m := CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			s.material = m
			s.show_behind_parent = true
			add_child(s)
			L.sprite = s
			L.step = -1
		"number":
			var kind := StringName(params.get("kind", &"normal"))
			L.text = FX.number_text(int(params.get("value", 0)), kind)
			var kinds: Array = c.get("kinds", ["normal"])
			L.row = maxi(0, kinds.find(String(kind)))
			L.crit = kind == &"crit"
			L.drift = _rng.randi_range(-4, 4)
	return L


func _tick_anim(L: Dictionary, emitting: bool) -> bool:
	var c: Dictionary = L.cfg
	var f := int(time * float(c.get("fps", 12)))
	if bool(c.get("loop", false)):
		L.frame = f % int(L.frames)
		return emitting
	L.frame = mini(f, int(L.frames) - 1)
	return f < int(L.frames)


func _tick_glow(L: Dictionary, emitting: bool) -> void:
	var c: Dictionary = L.cfg
	var s: Sprite2D = L.sprite
	s.visible = emitting
	if bool(c.get("fade", false)) and duration > 0.0:
		# ступенями по 4, без плавного «мыла»
		s.modulate.a = clampf(ceilf((1.0 - time / duration) * 4.0) / 4.0, 0.0, 1.0)
	var fl := float(c.get("flicker", 0.0))
	if fl > 0.0:
		var step := int(time * float(c.get("fps", 10)))
		if step != int(L.step):
			L.step = step
			s.modulate.a = 1.0 - fl * _rng.randf()


func _tick_particles(L: Dictionary, delta: float, emitting: bool) -> bool:
	var c: Dictionary = L.cfg
	var parts: Array = L.parts
	if not L.burst_done:
		L.burst_done = true
		for i in int(c.get("burst", 0)):
			parts.append(_new_particle(L))
	var rate := float(c.get("rate", 0.0))
	if emitting and rate > 0.0:
		L.acc += rate * delta
		while L.acc >= 1.0:
			L.acc -= 1.0
			parts.append(_new_particle(L))
	var g := _vec(c.get("gravity", [0, 0]))
	var damp := float(c.get("damping", 0.0))
	var i := parts.size() - 1
	while i >= 0:
		var p: Dictionary = parts[i]
		p.age += delta
		if p.age >= p.life:
			parts.remove_at(i)
		else:
			p.v += g * delta
			if damp > 0.0:
				p.v *= maxf(0.0, 1.0 - damp * delta)
			p.p += p.v * delta
		i -= 1
	return not parts.is_empty()


func _new_particle(L: Dictionary) -> Dictionary:
	var c: Dictionary = L.cfg
	var area := _vec(c.get("area", [0, 0]))
	var ang := deg_to_rad(_rand_range(c.get("angle", [-90, -90])))
	var spd := _rand_range(c.get("speed", [0, 0]))
	var p := {
		p = _vec(c.get("offset", [0, 0])) + Vector2(
			_rng.randf_range(-area.x, area.x) * 0.5, _rng.randf_range(-area.y, area.y) * 0.5),
		v = Vector2(cos(ang), sin(ang)) * spd,
		age = 0.0,
		life = maxf(0.05, _rand_range(c.get("lifetime", [0.5, 0.5]))),
		ph = _rng.randf() * TAU,
		kind = 0,
	}
	var frames := int(L.frames)
	match String(c.get("frame_mode", "random")):
		"random":
			p.kind = _rng.randi_range(0, frames - 1)
		"flip":
			p.kind = _rng.randi_range(0, maxi(1, frames / 2) - 1)
	return p


# --- отрисовка ------------------------------------------------------------------

func _draw() -> void:
	for L in _layers:
		match L.type:
			"anim":
				_draw_anim(L)
			"particles":
				_draw_particles(L)
			"number":
				_draw_number(L)


func _draw_anim(L: Dictionary) -> void:
	var w := float(L.w)
	var h := float(L.h)
	draw_texture_rect_region(L.tex, Rect2(L.offset, Vector2(w, h)),
			Rect2(int(L.frame) * w, 0, w, h))


func _draw_particles(L: Dictionary) -> void:
	var c: Dictionary = L.cfg
	var w := float(L.w)
	var h := float(L.h)
	var frames := int(L.frames)
	var mode := String(c.get("frame_mode", "random"))
	var sway: Array = c.get("sway", [0, 0])
	var blink := float(c.get("blink", 0.0))
	for p in L.parts:
		var t: float = p.age / p.life
		if blink > 0.0 and t > 1.0 - blink and int(p.age * 30.0) % 2 == 1:
			continue
		var sx := 0.0
		var swing := 0.0
		if float(sway[0]) != 0.0:
			var a: float = p.age * float(sway[1]) * TAU + p.ph
			sx = sin(a) * float(sway[0]) * 0.5
			swing = cos(a)
		var f := 0
		match mode:
			"random":
				f = p.kind
			"life":
				f = mini(frames - 1, int(t * frames))
			"flip":
				f = int(p.kind) * 2 + (1 if swing < 0.0 else 0)
		var pos: Vector2 = (p.p + Vector2(sx, 0) - Vector2(w, h) * 0.5).round()
		draw_texture_rect_region(L.tex, Rect2(pos, Vector2(w, h)), Rect2(f * w, 0, w, h))


func _draw_number(L: Dictionary) -> void:
	var c: Dictionary = L.cfg
	var glyphs := String(c.get("glyphs", "0123456789"))
	var w := float(L.w)
	var h := float(L.h)
	var rise_t := float(c.get("rise_time", 0.6))
	var k := clampf(time / rise_t, 0.0, 1.0)
	k = 1.0 - (1.0 - k) * (1.0 - k)
	var blink := float(c.get("blink", 0.25))
	if time > duration - blink and int(time * 30.0) % 2 == 1:
		return
	var sc := 2.0 if L.crit and time < float(c.get("crit_pop", 0.12)) else 1.0
	var text: String = L.text
	var adv := (w - 1.0) * sc  # контуры соседних цифр перекрываются на 1 px
	var total := adv * text.length() + sc
	var origin := Vector2(float(L.drift) - total * 0.5, -float(c.get("rise", 14)) * k - h * sc).round()
	for i in text.length():
		var gi := glyphs.find(text[i])
		if gi < 0:
			continue
		draw_texture_rect_region(L.tex, Rect2(origin + Vector2(adv * i, 0), Vector2(w, h) * sc),
				Rect2(gi * w, int(L.row) * h, w, h))


# --- мелочи ---------------------------------------------------------------------

func _vec(a) -> Vector2:
	if a is Array and (a as Array).size() >= 2:
		return Vector2(float(a[0]), float(a[1]))
	return Vector2.ZERO


func _rand_range(a) -> float:
	if a is Array and (a as Array).size() >= 2:
		return _rng.randf_range(float(a[0]), float(a[1]))
	return float(a)
