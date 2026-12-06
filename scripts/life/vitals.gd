class_name Vitals
extends RefCounted
## Здоровье, еда, сон и тепло героя. Время — игровые часы. Только логика.

var health := Needs.MAX
var food := Needs.MAX
var sleep := Needs.MAX
var warmth := Needs.WARMTH_DEFAULT
## Сколько ещё часов греет съеденное тёплое блюдо (для этапа 4).
var warm_hours := 0.0
var sleeping := false
## id кровати, в которой спит герой (-1 — не спит).
var bed_id := -1


func tick(hours: float) -> void:
	if hours <= 0.0 or is_dead():
		return
	food = maxf(0.0, food - hours * (Needs.FOOD_PER_HOUR_SLEEPING if sleeping else Needs.FOOD_PER_HOUR))
	if sleeping:
		sleep = minf(Needs.MAX, sleep + hours * Needs.SLEEP_RESTORE_PER_HOUR)
		if sleep >= Needs.MAX:
			wake()
	else:
		sleep = maxf(0.0, sleep - hours * Needs.SLEEP_PER_HOUR)
	warm_hours = maxf(0.0, warm_hours - hours)
	if food <= 0.0:
		damage(hours * Needs.STARVE_DAMAGE_PER_HOUR)
	if sleep <= 0.0:
		damage(hours * Needs.EXHAUST_DAMAGE_PER_HOUR)
	if food >= Needs.REGEN_MIN_FOOD and sleep >= Needs.REGEN_MIN_SLEEP:
		heal(hours * Needs.REGEN_PER_HOUR)


func is_dead() -> bool:
	return health <= 0.0


func damage(amount: float) -> void:
	health = maxf(0.0, health - amount)


func heal(amount: float) -> void:
	if not is_dead():
		health = minf(Needs.MAX, health + amount)


## Множитель скорости работы (копание, стройка, крафт).
func work_mult() -> float:
	if sleep <= 0.0:
		return Needs.EXHAUST_WORK_MULT
	# Холод (этап 4) замедляет так же; вместе с усталостью не складывается.
	return ClimateData.COLD_WORK_MULT if warmth < ClimateData.COLD_WARMTH else 1.0


## Съесть предмет. skills — навык готовки едока делает еду сытнее.
func eat(item: StringName, skills: Variant = null) -> bool:
	if not Foods.is_food(item) or food >= Needs.MAX or is_dead():
		return false
	var mult: float = skills.stat(&"food_value") if skills != null else 1.0
	food = minf(Needs.MAX, food + Foods.food(item) * mult)
	heal(Foods.heal(item))
	if Foods.warm(item):
		warm_hours = Needs.WARM_DISH_HOURS
	return true


func can_sleep() -> bool:
	return not sleeping and sleep < Needs.MAX and not is_dead()


## Лечь в кровать. objects — WorldObjects, bed_id — объект типа bed.
func start_sleep(objects: WorldObjects, p_bed_id: int) -> bool:
	if not can_sleep() or objects == null:
		return false
	var obj := objects.get_obj(p_bed_id)
	if obj.is_empty() or obj.type != &"bed":
		return false
	sleeping = true
	bed_id = p_bed_id
	return true


func wake() -> void:
	sleeping = false
	bed_id = -1
