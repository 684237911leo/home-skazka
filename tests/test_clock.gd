extends RefCounted


func test_day_is_24_minutes() -> String:
	var c := Clock.new()
	var d := c.day()
	var h := c.hour()
	c.tick(24.0 * 60.0)
	if c.day() != d + 1 or not is_equal_approx(c.hour(), h):
		return "за 24 минуты: день %d час %f" % [c.day(), c.hour()]
	return ""


func test_starts_morning() -> String:
	var c := Clock.new()
	if c.hour() != TimeData.START_HOUR or c.day() != 1 or c.is_night():
		return "старт не утро первого дня"
	return ""


func test_pause_stops() -> String:
	var c := Clock.new()
	c.set_speed(0)
	if c.tick(500.0) != 0.0 or c.hour() != TimeData.START_HOUR:
		return "пауза не остановила"
	if c.tick(500.0, true) != 0.0:
		return "сон на паузе идёт"
	return ""


func test_speed_x3() -> String:
	var c := Clock.new()
	c.set_speed(3)
	if not is_equal_approx(c.tick(60.0), 3.0):
		return "×3 не втрое"
	if c.set_speed(5) or c.speed != 3:
		return "скорость 5 принята"
	return ""


func test_night_window() -> String:
	for h in [20.0, 23.5, 0.0, 5.9]:
		if not Clock.is_night_at(h):
			return "%f не ночь" % h
	for h in [6.0, 12.0, 19.9]:
		if Clock.is_night_at(h):
			return "%f ночь" % h
	if not Clock.crossed(29.0, 31.0, 6.0) or Clock.crossed(31.0, 40.0, 6.0) or not Clock.crossed(5.0, 6.0, 6.0):
		return "crossed"
	return ""


func test_sleep_fast_forward() -> String:
	var c := Clock.new()
	if not is_equal_approx(c.tick(60.0, true), float(TimeData.SLEEP_SPEED)):
		return "сон не ускорил"
	return ""


func test_sleep_no_fast_with_enemies() -> String:
	var c := Clock.new()
	if not is_equal_approx(c.tick(60.0, true, true), 1.0):
		return "сон ускорился при врагах"
	return ""


func test_plants_need_daylight() -> String:
	var w := WorldData.new(10, 10, 1)
	var c := Clock.new()
	if not Light.is_lit(w, Vector2i(3, 5), [], c):
		return "днём темно"
	c.total_hours = 22.0
	if Light.is_lit(w, Vector2i(3, 5), [], c):
		return "ночью светло"
	if not Light.is_lit(w, Vector2i(3, 5), [Vector2i(4, 5)], c):
		return "факел ночью не светит"
	return ""
