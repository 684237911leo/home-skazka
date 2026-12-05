class_name GameState
extends RefCounted
## Общее состояние одиночной игры этапов 1–4: время, герой, конец игры.
## Сцена каждый кадр вызывает tick(dt). Только логика.

## На этапах 1–4 гибель героя — конец игры (с этапа 5 — таймер спасения).
const HERO_DEATH_ENDS := true

var clock := Clock.new()
var vitals := Vitals.new()
var skills := Skills.new()
var farm := Farm.new()
var over := false
var over_reason := &""


## Возвращает прошедшие игровые часы. w — мир для роста растений (необязательно);
## enemies_near — есть ли враги рядом (сон не ускоряется); lights — факелы.
func tick(real_dt: float, w: WorldData = null, enemies_near: bool = false, lights: Array = []) -> float:
	if over:
		return 0.0
	var hours := clock.tick(real_dt, vitals.sleeping, enemies_near)
	if hours <= 0.0:
		return 0.0
	vitals.tick(hours)
	if w != null:
		farm.tick(w, hours, lights, skills, clock)
	check_over()
	return hours


func check_over() -> void:
	if HERO_DEATH_ENDS and vitals.is_dead() and not over:
		over = true
		over_reason = &"hero_dead"
