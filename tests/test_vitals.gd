extends RefCounted


func test_food_drains() -> String:
	var v := Vitals.new()
	v.tick(5.0)
	if not is_equal_approx(v.food, Needs.MAX - 5.0 * Needs.FOOD_PER_HOUR):
		return "еда %f" % v.food
	if not is_equal_approx(v.sleep, Needs.MAX - 5.0 * Needs.SLEEP_PER_HOUR):
		return "сон %f" % v.sleep
	return ""


func test_starving_hurts() -> String:
	var v := Vitals.new()
	v.food = 0.0
	v.tick(2.0)
	if not is_equal_approx(v.health, Needs.MAX - 2.0 * Needs.STARVE_DAMAGE_PER_HOUR):
		return "здоровье %f" % v.health
	v.tick(100.0)
	if not v.is_dead():
		return "голод не убил"
	return ""


func test_no_sleep_slows_and_hurts() -> String:
	var v := Vitals.new()
	if v.work_mult() != 1.0:
		return "бодрый работает медленно"
	v.sleep = 0.0
	v.food = 80.0
	v.tick(1.0)
	if v.work_mult() != Needs.EXHAUST_WORK_MULT:
		return "без сна работа не медленнее"
	if v.health >= Needs.MAX:
		return "без сна здоровье не падает"
	return ""


func test_regen_when_fed() -> String:
	var v := Vitals.new()
	v.health = 50.0
	v.tick(1.0)
	if not v.health > 50.0:
		return "сытый не лечится"
	var hungry := Vitals.new()
	hungry.health = 50.0
	hungry.food = 10.0
	hungry.tick(1.0)
	if hungry.health != 50.0:
		return "голодный лечится"
	return ""


func test_sleeping_restores() -> String:
	var v := Vitals.new()
	v.sleep = 20.0
	v.sleeping = true
	v.tick(2.0)
	if not is_equal_approx(v.sleep, 20.0 + 2.0 * Needs.SLEEP_RESTORE_PER_HOUR):
		return "сон %f" % v.sleep
	if not is_equal_approx(v.food, Needs.MAX - 2.0 * Needs.FOOD_PER_HOUR_SLEEPING):
		return "во сне еда %f" % v.food
	return ""


func test_clamped() -> String:
	var v := Vitals.new()
	v.heal(50.0)
	v.tick(0.0)
	if v.health > Needs.MAX:
		return "здоровье выше максимума"
	v.damage(500.0)
	if v.health != 0.0:
		return "здоровье ниже нуля"
	v.heal(10.0)
	if v.health != 0.0:
		return "мёртвый лечится"
	return ""


func test_warmth_stub() -> String:
	var v := Vitals.new()
	v.tick(30.0)
	if v.warmth != Needs.WARMTH_DEFAULT:
		return "тепло меняется до этапа 4"
	return ""


func test_dead_does_not_tick() -> String:
	var v := Vitals.new()
	v.damage(1000.0)
	var f := v.food
	v.tick(5.0)
	if v.food != f:
		return "мёртвый голодает"
	return ""
