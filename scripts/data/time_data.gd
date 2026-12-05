class_name TimeData
extends RefCounted
## Сутки и скорость игры. Игровой час = Balance.GAME_HOUR_SECONDS на ×1.

const START_HOUR := 8.0
const NIGHT_START := 20.0
const NIGHT_END := 6.0
## Допустимые скорости: 0 — пауза.
const SPEEDS := [0, 1, 2, 3]
## Во сне время идёт так быстро, если рядом нет врагов.
const SLEEP_SPEED := 10
const SLEEP_ENEMY_RADIUS := 15
