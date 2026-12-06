class_name Climate
extends RefCounted
## Сезоны, погода и температура мира, тепло героя, можно ли расти растениям.
## Сезон считается из Clock (новая игра — весна, день 1). Числа — ClimateData.
## Только логика.

var clock: Clock
var world: WorldData
var rooms: Rooms
## Код мира для погоды; по умолчанию — world.seed.
var weather_seed := 0


func _init(p_clock: Clock, p_world: WorldData = null, p_rooms: Rooms = null) -> void:
	clock = p_clock
	world = p_world
	rooms = p_rooms if p_rooms != null else Rooms.new(p_world)
	weather_seed = p_world.seed if p_world != null else 0


# --- Сезоны ---

## Номер сезона 0..3 (весна, лето, осень, зима) для дня с 1.
static func season_index_of_day(day: int) -> int:
	return int(floor(float(maxi(day, 1) - 1) / ClimateData.SEASON_DAYS)) % ClimateData.SEASONS.size()


static func season_of_day(day: int) -> StringName:
	return ClimateData.SEASONS[season_index_of_day(day)]


func season() -> StringName:
	return season_of_day(clock.day())


func is_winter() -> bool:
	return season() == &"winter"


## День внутри сезона, 1..SEASON_DAYS.
func day_of_season() -> int:
	return (clock.day() - 1) % ClimateData.SEASON_DAYS + 1


## Год с 1.
func year() -> int:
	return int(floor(float(clock.day() - 1) / (ClimateData.SEASON_DAYS * ClimateData.SEASONS.size()))) + 1


static func year_hours() -> float:
	return ClimateData.SEASON_DAYS * ClimateData.SEASONS.size() * 24.0


# --- Температура ---

## Воздух на поверхности в момент total_hours: база сезона + суточная волна.
static func surface_temp_at(total_hours: float) -> float:
	var day := int(total_hours / 24.0) + 1
	var h := fmod(total_hours, 24.0)
	var base: float = ClimateData.SEASON_BASE[season_of_day(day)]
	return base + ClimateData.DAILY_AMPLITUDE * cos(TAU * (h - ClimateData.WARMEST_HOUR) / 24.0)


func surface_temp() -> float:
	return surface_temp_at(clock.total_hours)


## Толщина сплошной породы над клеткой (не больше CAVE_DEPTH). Крыша дома — 1,
## пещера под 30 блоками — CAVE_DEPTH. Считается по блокам, а не по «первому
## твёрдому», чтобы постройки на поверхности не становились «подземельем».
func depth_of(c: Vector2i) -> int:
	if world == null:
		return 0
	var n := 0
	for y in range(c.y - 1, -1, -1):
		if Blocks.is_solid(world.get_block(Vector2i(c.x, y))):
			n += 1
			if n >= ClimateData.CAVE_DEPTH:
				break
	return n


## Воздух без учёта комнат: на поверхности — погода, под толщей породы — плавно
## к постоянной пещерной.
func outside_temp(c: Vector2i) -> float:
	var t := surface_temp()
	var d := depth_of(c)
	if d <= 0:
		return t
	var k := minf(1.0, float(d) / ClimateData.CAVE_DEPTH)
	return lerpf(t, ClimateData.CAVE_TEMP, k)


## Температура в клетке: в комнате — комнаты, у разрушенной — остывающая, иначе улица.
func temp_at(c: Vector2i) -> float:
	var out := outside_temp(c)
	var r := rooms.room_at(c)
	if not r.is_empty():
		if is_nan(r.temp):
			return outside_temp(r.anchor) + r.get(&"temp_offset_from_leak", 0.0)
		return r.temp
	return out + rooms.leak_offset(c)


# --- Погода ---

## Осадки в день day: {kind: &"rain"/&"snow"/&"", start, hours}.
func weather_of_day(day: int) -> Dictionary:
	var s := season_of_day(day)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([weather_seed, day, ClimateData.WEATHER_SALT])
	if rng.randf() >= ClimateData.WEATHER_CHANCE[s]:
		return {kind = &"", start = 0, hours = 0}
	return {
		kind = &"snow" if s == &"winter" else &"rain",
		start = rng.randi_range(0, 23),
		hours = rng.randi_range(ClimateData.WEATHER_MIN_HOURS, ClimateData.WEATHER_MAX_HOURS),
	}


## Какие осадки идут сейчас: &"rain", &"snow" или &"".
## Учитывается и хвост вчерашних осадков, перешедших за полночь.
func precipitation() -> StringName:
	var day := clock.day()
	var h := clock.hour()
	var today := weather_of_day(day)
	if today.kind != &"" and h >= today.start and h < today.start + today.hours:
		return today.kind
	if day > 1:
		var y := weather_of_day(day - 1)
		if y.kind != &"" and h + 24.0 < y.start + y.hours:
			return y.kind
	return &""


func is_snowing() -> bool:
	return precipitation() == &"snow"


## Идёт дождь и на клетку c ничего не закрывает небо. Подходит как провайдер
## Fire.is_raining_at = climate.is_raining_at.
func is_raining_at(c: Vector2i) -> bool:
	if precipitation() != &"rain":
		return false
	return world == null or Light.sky_open(world, c)


# --- Комнаты и источники ---

## Источники тепла: [[клетка, мощность], ...]. Печи и очаги из objects (горят, если
## is_burning(id) -> true; без провайдера — всегда, пока нет топлива), факелы — клетки,
## fire_cells — горящие клетки из Fire.light_cells().
static func sources_from(objects: WorldObjects, torches: Array = [], is_burning: Callable = Callable(), fire_cells: Array = []) -> Array:
	var out := []
	if objects != null:
		var ids := objects.objects.keys()
		ids.sort()
		for id in ids:
			var o: Dictionary = objects.objects[id]
			if not ClimateData.HEAT_POWER.has(o.type):
				continue
			if is_burning.is_valid() and not is_burning.call(id):
				continue
			out.append([o.origin, ClimateData.HEAT_POWER[o.type]])
	for t in torches:
		out.append([t, ClimateData.HEAT_POWER[&"torch"]])
	for f in fire_cells:
		out.append([f, ClimateData.HEAT_POWER[&"fire"]])
	return out


## Вызывать после любой смены блока или двери в клетке c.
func notify_block_changed(c: Vector2i) -> void:
	rooms.notify_block_changed(c)


## Прошло hours игровых часов. sources — из sources_from. Комнаты, где стоит
## источник, ищутся сразу (чтобы печь грела, даже если героя рядом нет).
func tick(hours: float, sources: Array = []) -> void:
	for s in sources:
		rooms.room_id_at(s[0])
	rooms.tick(hours, outside_temp, sources)


# --- Растения ---

## Уличная температура, от которой считается комната в клетке c (или сама улица).
func room_outside(c: Vector2i) -> float:
	var r := rooms.room_at(c)
	return outside_temp(c if r.is_empty() else r.anchor)


## Можно ли расти растению в клетке c. Снаружи зимой нельзя (кроме глубоких пещер,
## где всегда тепло). В комнате — если в ней не холоднее GROW_MIN_TEMP (теплица).
## Свет проверяет Farm отдельно.
func can_grow(c: Vector2i) -> bool:
	if rooms.room_id_at(c) != -1:
		return temp_at(c) >= ClimateData.GROW_MIN_TEMP
	if not is_winter():
		return true
	return depth_of(c) >= ClimateData.CAVE_DEPTH


# --- Тепло героя ---

## Тепло надетой одежды (броня не греет).
static func clothing_warmth(eq: Equipment) -> float:
	if eq == null:
		return 0.0
	var w := 0.0
	for p in eq.clothes:
		var s = eq.clothes[p]
		if s == null:
			continue
		if ClimateData.CLOTHING_WARMTH.has(s.id):
			w += ClimateData.CLOTHING_WARMTH[s.id]
		elif CombatData.CLOTHES.has(s.id):
			w += CombatData.CLOTHES[s.id].get(&"warmth", 0.0)
	return w


## Изменение тепла за час. temp — температура места, clothing — clothing_warmth,
## warm_dish — действует тёплое блюдо, sleep_warm — спит в комнате не холоднее комфорта.
static func warmth_rate(temp: float, clothing: float, warm_dish: bool, sleep_warm: bool) -> float:
	var felt := temp + clothing * ClimateData.CLOTHING_DEGREES
	if warm_dish:
		felt += ClimateData.WARM_DISH_DEGREES
	var r := clampf((felt - ClimateData.COMFORT_TEMP) * ClimateData.WARMTH_PER_DEGREE,
		-ClimateData.WARMTH_MAX_LOSS, ClimateData.WARMTH_MAX_GAIN)
	if sleep_warm:
		r += ClimateData.SLEEP_WARM_BONUS
	return r


static func is_cold(v: Vitals) -> bool:
	return v.warmth < ClimateData.COLD_WARMTH


## Тепло героя за hours часов в клетке c. Холод ранит. Вызывать рядом с Vitals.tick
## (до него: Vitals.tick уменьшает warm_hours).
func tick_hero(v: Vitals, eq: Equipment, c: Vector2i, hours: float) -> void:
	if hours <= 0.0 or v.is_dead():
		return
	var t := temp_at(c)
	var in_room := rooms.room_id_at(c) != -1
	var sleep_warm := v.sleeping and in_room and t >= ClimateData.COMFORT_TEMP
	var rate := warmth_rate(t, clothing_warmth(eq), v.warm_hours > 0.0, sleep_warm)
	var before := v.warmth
	v.warmth = clampf(v.warmth + rate * hours, 0.0, Needs.MAX)
	# Урон только за ту часть времени, что тепло было ниже порога (изменение линейное).
	var lim := ClimateData.COLD_WARMTH
	var cold_h := 0.0
	if before < lim and v.warmth < lim:
		cold_h = hours
	elif v.warmth < lim:  # остыл за этот шаг
		cold_h = hours * (lim - v.warmth) / (before - v.warmth)
	elif before < lim:  # согрелся за этот шаг
		cold_h = hours * (lim - before) / (v.warmth - before)
	if cold_h > 0.0:
		v.damage(cold_h * ClimateData.COLD_DAMAGE_PER_HOUR)


## Множитель скорости работы от холода (1 — тепло).
static func work_mult(v: Vitals) -> float:
	return ClimateData.COLD_WORK_MULT if is_cold(v) else 1.0
