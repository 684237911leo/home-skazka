class_name Clock
extends RefCounted
## Игровое время: часы с начала мира, скорость, день и ночь. Только логика.

var total_hours := TimeData.START_HOUR
var speed := 1


func set_speed(s: int) -> bool:
	if not s in TimeData.SPEEDS:
		return false
	speed = s
	return true


## Скорость во сне: быстрее, если рядом нет врагов; на паузе 0.
func effective_speed(sleeping: bool = false, enemies_near: bool = false) -> int:
	if speed == 0:
		return 0
	if sleeping and not enemies_near:
		return maxi(speed, TimeData.SLEEP_SPEED)
	return speed


## Продвигает время на real_dt реальных секунд. Возвращает прошедшие игровые часы.
func tick(real_dt: float, sleeping: bool = false, enemies_near: bool = false) -> float:
	var h := real_dt / Balance.GAME_HOUR_SECONDS * effective_speed(sleeping, enemies_near)
	total_hours += h
	return h


func hour() -> float:
	return fmod(total_hours, 24.0)


## День с 1.
func day() -> int:
	return int(total_hours / 24.0) + 1


static func is_night_at(h: float) -> bool:
	h = fmod(h, 24.0)
	return h >= TimeData.NIGHT_START or h < TimeData.NIGHT_END


func is_night() -> bool:
	return is_night_at(total_hours)


## Был ли момент «час h» в промежутке (from, to].
static func crossed(from_total: float, to_total: float, h: float) -> bool:
	var k := ceilf((from_total - h) / 24.0)
	var t := h + k * 24.0
	if t <= from_total:
		t += 24.0
	return t <= to_total
