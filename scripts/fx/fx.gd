class_name FX
extends RefCounted
## Помощник эффектов и частиц (тред 1-15). Ничего не знает о логике игры.
##
##   FX.spawn(&"block_break", world_layer, cell_center)
##   FX.spawn(&"dig_chips_stone", world_layer, hit_point, {flip = true})
##   FX.damage(world_layer, head_pos, 7, &"crit")
##   var fire := FX.spawn(&"campfire", layer, pos, {duration = -1})  # бесконечно; fire.stop()
##   FX.flash($Sprite2D)                                              # белая вспышка при уроне
##
## params (все необязательны):
##   duration — сколько секунд эффект крутится/испускает; -1 = пока не вызвали stop();
##   flip     — зеркально по X (пыль шага позади героя, струя лейки влево);
##   tint     — Color, множитель цвета;
##   seed     — целое, для повторяемого разлёта частиц;
##   value, kind — для damage_numbers: число и вид &"normal" | &"crit" | &"heal".

const JSON_PATH := "res://assets/sprites/fx/fx.json"
const SCENE_DIR := "res://scenes/fx/"

static var _data: Dictionary = {}
static var _scenes: Dictionary = {}
static var _textures: Dictionary = {}
static var _flash_shader: Shader


## Весь fx.json (читается один раз).
static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(JSON_PATH, FileAccess.READ)
		if f == null:
			push_error("FX: нет %s" % JSON_PATH)
			return {}
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			_data = parsed
	return _data


## Имена всех эффектов.
static func names() -> PackedStringArray:
	var out := PackedStringArray()
	for k in data().get("effects", {}).keys():
		out.append(String(k))
	out.sort()
	return out


## Описание одного эффекта из fx.json ({} если нет такого).
static func config(fx_name: StringName) -> Dictionary:
	return data().get("effects", {}).get(String(fx_name), {})


static func has(fx_name: StringName) -> bool:
	return not config(fx_name).is_empty()


## Создать эффект в точке pos (координаты родителя) и вернуть его. Сам удаляется по окончании.
static func spawn(fx_name: StringName, parent: Node, pos: Vector2, params := {}) -> FxEffect:
	if parent == null or not has(fx_name):
		push_warning("FX: нет эффекта %s" % fx_name)
		return null
	var ps: PackedScene = _scenes.get(fx_name)
	if ps == null:
		var path := SCENE_DIR + String(fx_name) + ".tscn"
		ps = load(path) if ResourceLoader.exists(path) else null
		if ps == null:
			push_warning("FX: нет сцены %s" % path)
			return null
		_scenes[fx_name] = ps
	var fx := ps.instantiate() as FxEffect
	fx.params = params
	fx.position = pos.round()
	fx.setup()  # до add_child: эффект готов и вне дерева (headless-тесты)
	parent.add_child(fx)
	return fx


## Всплывающее число урона/лечения. kind: &"normal", &"crit", &"heal".
static func damage(parent: Node, pos: Vector2, value: int, kind: StringName = &"normal") -> FxEffect:
	return spawn(&"damage_numbers", parent, pos, {value = value, kind = kind})


## Текст, который рисует damage_numbers: лечение с «+», крит с «!».
static func number_text(value: int, kind: StringName) -> String:
	var s := str(absi(value))
	if kind == &"heal":
		return "+" + s
	if kind == &"crit":
		return s + "!"
	return s


## Текстура по пути с кэшем.
static func texture(path: String) -> Texture2D:
	var t: Texture2D = _textures.get(path)
	if t == null:
		t = load(path) as Texture2D
		_textures[path] = t
	return t


static func flash_shader() -> Shader:
	if _flash_shader == null:
		_flash_shader = load(String(data().get("shaders", {}).get("hit_flash",
				"res://assets/shaders/hit_flash.gdshader"))) as Shader
	return _flash_shader


## Белая вспышка спрайта при уроне: time/2 сплошной цвет, затем спад; потом прежний материал.
## Повторный вызов во время вспышки начинает её заново. Вернёт null, если узел не в дереве.
static func flash(item: CanvasItem, time := 0.12, color := Color.WHITE) -> Tween:
	if item == null:
		return null
	var mat := item.material as ShaderMaterial
	if mat == null or mat.shader != flash_shader():
		item.set_meta(&"fx_prev_material", item.material)
		mat = ShaderMaterial.new()
		mat.shader = flash_shader()
		item.material = mat
	mat.set_shader_parameter(&"amount", 1.0)
	mat.set_shader_parameter(&"flash_color", color)
	if item.has_meta(&"fx_flash_tween"):
		var old = item.get_meta(&"fx_flash_tween")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	if not item.is_inside_tree():
		return null
	var tw := item.create_tween()
	item.set_meta(&"fx_flash_tween", tw)
	tw.tween_interval(time * 0.5)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"amount", v), 1.0, 0.0, time * 0.5)
	tw.tween_callback(func() -> void: unflash(item))
	return tw


## Снять вспышку сразу и вернуть прежний материал.
static func unflash(item: CanvasItem) -> void:
	if item == null:
		return
	if item.has_meta(&"fx_prev_material"):
		item.material = item.get_meta(&"fx_prev_material")
		item.remove_meta(&"fx_prev_material")
	if item.has_meta(&"fx_flash_tween"):
		item.remove_meta(&"fx_flash_tween")
