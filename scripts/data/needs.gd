class_name Needs
extends RefCounted
## Показатели героя: здоровье, еда, сон, тепло. Скорости — в единицах за игровой час.

const MAX := 100.0

const FOOD_PER_HOUR := 4.0
const FOOD_PER_HOUR_SLEEPING := 2.0
const SLEEP_PER_HOUR := 5.0
const SLEEP_RESTORE_PER_HOUR := 20.0

const STARVE_DAMAGE_PER_HOUR := 10.0
const EXHAUST_DAMAGE_PER_HOUR := 2.0
## Во сколько раз медленнее работа при сне 0.
const EXHAUST_WORK_MULT := 0.5

const REGEN_PER_HOUR := 3.0
const REGEN_MIN_FOOD := 50.0
const REGEN_MIN_SLEEP := 25.0

## Тепло — заглушка до этапа 4.
const WARMTH_DEFAULT := 100.0
## Сколько часов греет тёплое блюдо.
const WARM_DISH_HOURS := 8.0
