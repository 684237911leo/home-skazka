extends RefCounted
## Сезоны, температура, погода, тепло героя, растения зимой.
## Мир 60×80: земля с y=20, ниже сплошной камень.

const SURFACE := 20


func _world() -> WorldData:
	var w := WorldData.new(60, 80, 3)
	for x in 60:
		w.set_block(Vector2i(x, SURFACE), Blocks.Id.GRASS)
		for y in range(SURFACE + 1, 80):
			w.set_block(Vector2i(x, y), Blocks.Id.STONE)
	return w


func _clock(day: int, hour: float) -> Clock:
	var c := Clock.new()
	c.total_hours = (day - 1) * 24.0 + hour
	return c


## Коробка из камня: внутренний воздух x0..x0+iw-1, y0..y0+ih-1 (стены вокруг).
static func box(w: WorldData, x0: int, y0: int, iw: int, ih: int) -> void:
	for x in range(x0 - 1, x0 + iw + 1):
		for y in range(y0 - 1, y0 + ih + 1):
			var inside := x >= x0 and x < x0 + iw and y >= y0 and y < y0 + ih
			w.set_block(Vector2i(x, y), Blocks.Id.AIR if inside else Blocks.Id.STONE)


func test_season_by_day_and_year_length() -> String:
	var exp := {1: &"spring", 7: &"spring", 8: &"summer", 15: &"autumn", 22: &"winter", 28: &"winter", 29: &"spring"}
	for d in exp:
		if Climate.season_of_day(d) != exp[d]:
			return "день %d: %s" % [d, Climate.season_of_day(d)]
	if Climate.year_hours() != 672.0:
		return "год %f ч" % Climate.year_hours()
	var real_h := Climate.year_hours() * Balance.GAME_HOUR_SECONDS / 3600.0
	if absf(real_h - 11.2) > 0.01:
		return "год %f реальных часов" % real_h
	var cl := Climate.new(Clock.new())
	if cl.season() != &"spring" or cl.day_of_season() != 1 or cl.year() != 1:
		return "новая игра не весна дня 1"
	cl.clock.total_hours = 28 * 24.0 + 1.0
	if cl.year() != 2 or cl.season() != &"spring":
		return "второй год"
	return ""


func test_night_colder_than_day() -> String:
	for s_day in [1, 8, 15, 22]:
		var day_t := Climate.surface_temp_at((s_day - 1) * 24.0 + 14.0)
		var night_t := Climate.surface_temp_at((s_day - 1) * 24.0 + 2.0)
		if night_t >= day_t:
			return "день %d: ночь %f, день %f" % [s_day, night_t, day_t]
	if Climate.surface_temp_at(21 * 24.0 + 14.0) >= Climate.surface_temp_at(7 * 24.0 + 14.0):
		return "зима не холоднее лета"
	return ""


func test_cave_warmer_in_winter() -> String:
	var w := _world()
	var cl := Climate.new(_clock(23, 3.0), w)
	var cave := Vector2i(10, SURFACE + 30)
	w.set_block(cave, Blocks.Id.AIR)
	var top := Vector2i(10, SURFACE - 1)
	if cl.temp_at(cave) <= cl.temp_at(top) + 15.0:
		return "пещера %f, поверхность %f" % [cl.temp_at(cave), cl.temp_at(top)]
	if not is_equal_approx(cl.temp_at(cave), ClimateData.CAVE_TEMP):
		return "пещера не постоянная: %f" % cl.temp_at(cave)
	var mid := Vector2i(10, SURFACE + 10)
	if not (cl.outside_temp(mid) > cl.temp_at(top) and cl.outside_temp(mid) < ClimateData.CAVE_TEMP):
		return "нет плавного перехода: %f" % cl.outside_temp(mid)
	return ""


func test_weather_deterministic() -> String:
	var w := _world()
	var a := Climate.new(Clock.new(), w)
	var b := Climate.new(Clock.new(), w)
	var rain := 0
	var snow_in_summer := false
	for d in range(1, 113):
		var wa := a.weather_of_day(d)
		if wa != b.weather_of_day(d):
			return "погода дня %d разная" % d
		if wa.kind == &"rain":
			rain += 1
			if Climate.season_of_day(d) == &"winter":
				return "дождь зимой"
		if wa.kind == &"snow" and Climate.season_of_day(d) != &"winter":
			snow_in_summer = true
	if snow_in_summer:
		return "снег не зимой"
	if rain == 0:
		return "за 4 года ни одного дождя"
	# Найти дождливый час и проверить, что под крышей сухо.
	for t in range(0, 112 * 24):
		a.clock.total_hours = t + 0.5
		if a.precipitation() == &"rain":
			var open := Vector2i(5, SURFACE - 1)
			if not a.is_raining_at(open):
				return "под открытым небом сухо"
			var under := Vector2i(5, SURFACE - 3)
			w.set_block(Vector2i(5, SURFACE - 6), Blocks.Id.PLANKS)
			if a.is_raining_at(under):
				return "дождь под крышей"
			return ""
	return "дождливый час не найден"


func test_snow_in_winter() -> String:
	var cl := Climate.new(Clock.new(), _world())
	for t in range(21 * 24, 28 * 24 * 4):
		cl.clock.total_hours = t + 0.5
		if cl.is_snowing():
			if not cl.is_winter():
				return "снег не зимой"
			return ""
	return "снега нет"


func _hero_cold(clothes: Array, hours: float, dish := false) -> Vitals:
	var w := _world()
	var cl := Climate.new(_clock(23, 12.0), w)
	var eq := Equipment.new(false)
	for id in clothes:
		eq.clothes[CombatData.CLOTHES[id].part] = Inventory.make_stack(id, 1)
	var v := Vitals.new()
	if dish:
		v.warm_hours = Needs.WARM_DISH_HOURS
	cl.tick_hero(v, eq, Vector2i(10, SURFACE - 2), hours)
	return v


func test_fur_coat_keeps_warm_longer() -> String:
	var tee := _hero_cold([&"tshirt", &"pants"], 2.0)
	var fur := _hero_cold([&"fur_coat", &"fur_hat", &"linen_pants"], 2.0)
	if not (tee.warmth < Needs.MAX and fur.warmth > tee.warmth):
		return "футболка %f, шуба %f" % [tee.warmth, fur.warmth]
	var armor_only := Equipment.new(false)
	armor_only.armor[&"body"] = Inventory.make_stack(CombatData.ARMOR.keys()[0], 1)
	if Climate.clothing_warmth(armor_only) != 0.0:
		return "броня греет"
	return ""


func test_warm_dish_helps() -> String:
	var plain := _hero_cold([&"tshirt", &"pants"], 2.0)
	var dish := _hero_cold([&"tshirt", &"pants"], 2.0, true)
	if dish.warmth <= plain.warmth:
		return "блюдо %f, без %f" % [dish.warmth, plain.warmth]
	return ""


func test_cold_hurts_and_slows() -> String:
	var v := _hero_cold([], 30.0)
	if v.warmth >= ClimateData.COLD_WARMTH:
		return "не замёрз: %f" % v.warmth
	if v.health >= Needs.MAX:
		return "холод не ранит"
	if v.work_mult() >= 1.0 or Climate.work_mult(v) >= 1.0:
		return "в холоде работа не медленнее"
	# Урон — только за время ниже порога.
	var v2 := Vitals.new()
	v2.warmth = ClimateData.COLD_WARMTH + 1.0
	var cl := Climate.new(_clock(23, 12.0), _world())
	cl.tick_hero(v2, Equipment.new(false), Vector2i(10, SURFACE - 2), 1.0)
	var loss := Needs.MAX - v2.health
	if loss <= 0.0 or loss >= ClimateData.COLD_DAMAGE_PER_HOUR:
		return "урон за частичный час %f" % loss
	return ""


func test_summer_warms_hero() -> String:
	var cl := Climate.new(_clock(10, 14.0), _world())
	var v := Vitals.new()
	v.warmth = 50.0
	cl.tick_hero(v, Equipment.new(), Vector2i(10, SURFACE - 2), 2.0)
	if v.warmth <= 50.0:
		return "летом не согрелся: %f" % v.warmth
	return ""


func test_plant_no_growth_in_winter_outside() -> String:
	var w := _world()
	var clock := _clock(23, 12.0)
	var cl := Climate.new(clock, w)
	var f := Farm.new()
	var c := Vector2i(5, SURFACE - 1)
	w.set_block(c + Vector2i.DOWN, Blocks.Id.FARMLAND)
	f.restore(c, {type = &"wheat", growth = 0.0, water = 100.0, fert = false, wild = false, grown = false})
	if cl.can_grow(c):
		return "зимой снаружи можно расти"
	f.tick(w, 5.0, [], null, clock, cl)
	if f.plant_at(c).growth != 0.0:
		return "выросло зимой: %f" % f.plant_at(c).growth
	clock.total_hours = 12.0  # весна
	f.tick(w, 5.0, [], null, clock, cl)
	if f.plant_at(c).growth <= 0.0:
		return "весной не растёт"
	return ""


func test_greenhouse_grows_in_winter() -> String:
	var w := _world()
	var clock := _clock(23, 12.0)
	var cl := Climate.new(clock, w)
	# Теплица 8×4 на поверхности: пол — грядка.
	box(w, 10, SURFACE - 4, 8, 4)
	var c := Vector2i(12, SURFACE - 1)
	w.set_block(c + Vector2i.DOWN, Blocks.Id.FARMLAND)
	var f := Farm.new()
	f.restore(c, {type = &"wheat", growth = 0.0, water = 100.0, fert = false, wild = false, grown = false})
	var objs := WorldObjects.new()
	var torch := Vector2i(13, SURFACE - 3)
	# Без печи: холодно, не растёт.
	cl.tick(5.0, Climate.sources_from(objs, [torch]))
	if cl.can_grow(c):
		return "холодная теплица растит: %f" % cl.temp_at(c)
	var id := objs.place(w, &"hearth", Vector2i(15, SURFACE - 1), Rect2i())
	if id < 0:
		return "очаг не встал"
	cl.tick(5.0, Climate.sources_from(objs, [torch]))
	if not cl.can_grow(c):
		return "тёплая теплица не растит: %f" % cl.temp_at(c)
	f.tick(w, 5.0, [torch], null, clock, cl)
	if f.plant_at(c).growth <= 0.0:
		return "в теплице не выросло"
	return ""


func test_sleep_in_warm_room() -> String:
	var w := _world()
	var cl := Climate.new(_clock(23, 2.0), w)
	box(w, 10, SURFACE - 4, 6, 4)
	var objs := WorldObjects.new()
	objs.place(w, &"hearth", Vector2i(10, SURFACE - 1), Rect2i())
	cl.tick(6.0, Climate.sources_from(objs))
	var awake := Vitals.new()
	awake.warmth = 50.0
	var asleep := Vitals.new()
	asleep.warmth = 50.0
	asleep.sleeping = true
	var cell := Vector2i(13, SURFACE - 2)
	cl.tick_hero(awake, Equipment.new(), cell, 1.0)
	cl.tick_hero(asleep, Equipment.new(), cell, 1.0)
	if asleep.warmth <= awake.warmth:
		return "сон в тепле не греет: %f / %f (комната %f)" % [asleep.warmth, awake.warmth, cl.temp_at(cell)]
	return ""


func test_save_roundtrip_and_old_format() -> String:
	var w := _world()
	var cl := Climate.new(_clock(23, 2.0), w)
	box(w, 10, SURFACE - 4, 6, 4)
	var objs := WorldObjects.new()
	objs.place(w, &"hearth", Vector2i(10, SURFACE - 1), Rect2i())
	cl.tick(6.0, Climate.sources_from(objs))
	var cell := Vector2i(12, SURFACE - 2)
	var t := cl.temp_at(cell)
	var d := ClimateSave.to_data(cl)
	if d.version != ClimateSave.VERSION:
		return "нет версии"
	var j = JSON.parse_string(JSON.stringify(d))
	var cl2 := Climate.new(_clock(23, 2.0), w)
	if not ClimateSave.apply(j, cl2):
		return "не открылось"
	cl2.tick(0.0)
	if absf(cl2.temp_at(cell) - t) > 0.01:
		return "температура %f вместо %f" % [cl2.temp_at(cell), t]
	var cl3 := Climate.new(_clock(23, 2.0), w)
	if not ClimateSave.apply({}, cl3):
		return "старый формат не открылся"
	if not ClimateSave.apply({version = 1, rooms = [["x", 1, 2], 5, [1, 2]]}, cl3):
		return "мусор не пропущен"
	if ClimateSave.apply({version = 99}, cl3):
		return "новая версия открылась"
	return ""
