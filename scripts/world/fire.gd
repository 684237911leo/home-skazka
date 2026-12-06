class_name Fire
extends RefCounted
## Слой горения поверх мира: горящие клетки, распространение, тушение, урон.
## Только логика: не знает про узлы и сцены. Числа — в FireData.
##
## Ключ горящей клетки — клетка блока или растения; у объекта — его origin.
## Запись: {t — сколько ещё гореть, power — сила, kind — &"block"/&"object"/&"plant"}.
##
## Провайдеры (Callable, по умолчанию пустые — «нет»):
##   has_water(c) -> bool      — вода в клетке (слой жидкостей 1-17);
##   is_raining_at(c) -> bool  — дождь над клеткой (погода этапа 4);
##   plant_at(c) -> bool       — в клетке растение Farm;
##   burn_plant(c)             — растение сгорело, убрать из Farm;
##   block_changed(c)          — блок сменился (Farm.on_block_changed, вид);
##   entities() -> Array       — [{id, rect: Rect2i}] существ и героя для урона.

## Список [{id, damage}] тех, кто стоит в огне, каждый тик огня.
signal burning_entities(list: Array)

const _NEIGHBOURS: Array[Vector2i] = [
	Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1),
	Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1),
]

var world: WorldData
var objects: WorldObjects
var rng := RandomNumberGenerator.new()
var burning := {}  # Vector2i -> {t, power, kind}
var deferred := {}  # Vector2i -> power; ждут места под лимитом (порядок вставки)

var has_water := Callable()
var is_raining_at := Callable()
var plant_at := Callable()
var burn_plant := Callable()
var block_changed := Callable()
var entities := Callable()

var _acc := 0.0
var _drops: Array = []  # [{id, count, dur, cell}]
var _events: Array = []  # [{type, cell}]: ignite, smoke, ash, burned, out


func _init(w: WorldData, objs: WorldObjects = null) -> void:
	world = w
	objects = objs if objs != null else WorldObjects.new()


# --- запросы ---

func count() -> int:
	return burning.size()


func deferred_count() -> int:
	return deferred.size()


## Горит ли клетка (для объекта — любая его клетка).
func is_burning(c: Vector2i) -> bool:
	if burning.has(c):
		return true
	var id := objects.at(c)
	return id != -1 and burning.has(objects.get_obj(id).origin)


## Клетки, которые светят (для отрисовки), радиус — FireData.LIGHT_RADIUS.
func light_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in burning:
		out.append(c)
	return out


## Может ли загореться прямо сейчас (горючее и сухое).
func can_burn(c: Vector2i) -> bool:
	return _kind_at(c) != &"" and not _wet(c)


## Забрать выпавшие из сгоревших сундуков вещи: [{id, count, dur, cell}].
func take_drops() -> Array:
	var out := _drops
	_drops = []
	return out


## Забрать события для эффектов: [{type, cell}].
func take_events() -> Array:
	var out := _events
	_events = []
	return out


# --- действия ---

## Поджечь клетку. source — ключ FireData.SOURCES (факел не поджигает).
## true, если клетка горит или встала в очередь под лимитом.
func ignite(c: Vector2i, source: StringName) -> bool:
	var power := FireData.source_power(source)
	if power <= 0.0:
		return false
	return _ignite(c, power)


## Для загрузки: поджечь с заданной силой (лимит соблюдается).
func ignite_restored(c: Vector2i, power: float) -> bool:
	return _ignite(c, power) and burning.has(_key(c))


## Ключ записи: у объекта — его origin, иначе сама клетка.
func key_of(c: Vector2i) -> Vector2i:
	return _key(c)


## Потушить клетку (лейка, ведро). true, если там горело.
func extinguish(c: Vector2i) -> bool:
	var key := _key(c)
	deferred.erase(key)
	if not burning.has(key):
		return false
	burning.erase(key)
	_event(&"out", key)
	return true


func tick(delta: float) -> void:
	_acc += delta
	while _acc >= FireData.TICK:
		_acc -= FireData.TICK
		_step()


# --- внутреннее ---

func _key(c: Vector2i) -> Vector2i:
	var id := objects.at(c)
	return objects.get_obj(id).origin if id != -1 else c


## &"object", &"block", &"plant" или &"" (не горит).
func _kind_at(c: Vector2i) -> StringName:
	var id := objects.at(c)
	if id != -1:
		return &"object" if FireData.OBJECTS.has(objects.get_obj(id).type) else &""
	if FireData.is_flammable_block(world.get_block(c)):
		return &"block"
	if plant_at.is_valid() and plant_at.call(c):
		return &"plant"
	return &""


func _data(c: Vector2i, kind: StringName) -> Dictionary:
	match kind:
		&"block":
			return FireData.block_burn(world.get_block(c))
		&"object":
			return FireData.object_burn(objects.get_obj(objects.at(c)).type)
		&"plant":
			return FireData.PLANT
	return {}


func _wet(c: Vector2i) -> bool:
	return (has_water.is_valid() and has_water.call(c)) \
		or (is_raining_at.is_valid() and is_raining_at.call(c))


func _ignite(c: Vector2i, power: float) -> bool:
	var key := _key(c)
	if burning.has(key):
		return true
	var kind := _kind_at(key)
	if kind == &"" or _wet(key):
		return false
	if burning.size() >= FireData.MAX_BURNING:
		if deferred.has(key):
			return true
		if deferred.size() >= FireData.MAX_DEFERRED:
			return false
		deferred[key] = power
		return true
	deferred.erase(key)
	burning[key] = {t = _data(key, kind).time, power = power, kind = kind}
	_event(&"ignite", key)
	return true


func _event(type: StringName, c: Vector2i) -> void:
	if _events.size() < FireData.MAX_EVENTS:
		_events.append({type = type, cell = c})


## Соседи горящей записи: у объекта — клетки вокруг его прямоугольника.
func _around(key: Vector2i, kind: StringName) -> Array[Vector2i]:
	if kind != &"object":
		var out: Array[Vector2i] = []
		for d in _NEIGHBOURS:
			out.append(key + d)
		return out
	var r := objects.rect_of(objects.at(key))
	var cells: Array[Vector2i] = []
	for x in range(r.position.x - 1, r.end.x + 1):
		cells.append(Vector2i(x, r.position.y - 1))
		cells.append(Vector2i(x, r.end.y))
	for y in range(r.position.y, r.end.y):
		cells.append(Vector2i(r.position.x - 1, y))
		cells.append(Vector2i(r.end.x, y))
	return cells


func _step() -> void:
	var dt := FireData.TICK
	var keys := burning.keys()
	var to_light: Array[Vector2i] = []
	var hot: Array[Rect2i] = []
	var want_hot := entities.is_valid()
	var check_wet := has_water.is_valid() or is_raining_at.is_valid()
	var smoke_p := FireData.SMOKE_PER_SEC * dt
	for key: Vector2i in keys:
		var b: Dictionary = burning[key]
		var kind: StringName = b.kind
		var d: Dictionary
		if kind == &"block":
			d = FireData.block_burn(world.get_block(key))
			if d.is_empty() or objects.occupies(key):
				burning.erase(key)  # горючее убрали (выкопали, заменили)
				continue
		elif _kind_at(key) != kind:
			burning.erase(key)
			continue
		else:
			d = _data(key, kind)
		if check_wet and _wet(key):
			burning.erase(key)
			_event(&"out", key)
			continue
		var chance: float = d.spread * b.power * dt
		var up := chance * FireData.SPREAD_UP_MULT
		if kind == &"object":
			for n in _around(key, kind):
				if rng.randf() < (up if n.y < key.y else chance):
					to_light.append(n)
		else:
			for i in 6:
				if rng.randf() < (chance if i < 3 else up):
					to_light.append(key + _NEIGHBOURS[i])
		if rng.randf() < smoke_p:
			_event(&"smoke", key)
		if want_hot:
			hot.append(objects.rect_of(objects.at(key)) if kind == &"object" else Rect2i(key, Vector2i.ONE))
		b.t -= dt
		if b.t <= 0.0:
			_burn_out(key, kind)
	for n in to_light:
		if not burning.has(n):
			_ignite(n, 1.0)
	_pull_deferred()
	if want_hot:
		_damage(hot)


func _burn_out(key: Vector2i, kind: StringName) -> void:
	burning.erase(key)
	match kind:
		&"block":
			var d := FireData.block_burn(world.get_block(key))
			if d.ash:
				_event(&"ash", key)
			world.set_block(key, d.result_id)
			if block_changed.is_valid():
				block_changed.call(key)
		&"plant":
			_event(&"ash", key)
			if burn_plant.is_valid():
				burn_plant.call(key)
		&"object":
			var id := objects.at(key)
			var obj := objects.get_obj(id)
			var inv: Inventory = obj.inv
			if inv != null:
				for i in inv.size():
					var s = inv.take_slot(i)
					if s != null:
						_drops.append({id = s.id, count = s.count, dur = s.dur, cell = key})
			objects.remove(id)  # сам объект сгорел: предмет не выпадает
	_event(&"burned", key)


func _pull_deferred() -> void:
	if deferred.is_empty() or burning.size() >= FireData.MAX_BURNING:
		return
	for key in deferred.keys():
		if burning.size() >= FireData.MAX_BURNING:
			return
		var power: float = deferred[key]
		deferred.erase(key)
		_ignite(key, power)


func _damage(hot: Array[Rect2i]) -> void:
	if hot.is_empty():
		return
	var hit := []
	for e in entities.call():
		var r: Rect2i = e.rect
		for h in hot:
			if r.intersects(h):
				hit.append({id = e.id, damage = FireData.DAMAGE_PER_SEC * FireData.TICK})
				break
	if not hit.is_empty():
		burning_entities.emit(hit)
