class_name ClimateData
extends RefCounted
## Сезоны, погода, температура, комнаты и тепло героя. Только числа.
## Температура — °C. Время — игровые часы.

# --- Сезоны ---
const SEASONS: Array[StringName] = [&"spring", &"summer", &"autumn", &"winter"]
## Дней в сезоне. Год = 4 × 7 = 28 дней = 672 игровых часа ≈ 11,2 ч реального времени на ×1.
const SEASON_DAYS := 7
## Средняя дневная температура сезона на поверхности.
const SEASON_BASE := {&"spring": 12.0, &"summer": 24.0, &"autumn": 9.0, &"winter": -10.0}
## Суточная волна: ±AMPLITUDE, самое тепло в WARMEST_HOUR, самое холодно на 12 ч позже.
const DAILY_AMPLITUDE := 6.0
const WARMEST_HOUR := 15.0

# --- Глубина ---
## Ниже поверхности на CAVE_DEPTH клеток температура постоянная CAVE_TEMP.
## Между поверхностью и этой глубиной — плавный переход.
const CAVE_DEPTH := 20
const CAVE_TEMP := 10.0

# --- Погода (детерминированно по коду мира и дню) ---
## Шанс осадков в день сезона. Зимой — снег, иначе дождь.
const WEATHER_CHANCE := {&"spring": 0.35, &"summer": 0.15, &"autumn": 0.45, &"winter": 0.6}
## Осадки идут одним куском: начало в случайный час суток, длительность в часах.
const WEATHER_MIN_HOURS := 3
const WEATHER_MAX_HOURS := 9
const WEATHER_SALT := 0x0C11_3A7E

# --- Комнаты ---
## Площадь комнаты в клетках воздуха. Меньше — ниша, больше — уже «улица».
const ROOM_MIN_AREA := 6
const ROOM_MAX_AREA := 400
## Стены и крыша сами по себе защищают от ветра: комната теплее улицы на столько.
const ROOM_SHELTER := 5.0
## Тепло источника, «градусы × клетки»: в комнате площадью S источник даёт +power/S °C.
## Очаг в комнате 6×4 (24 клетки): +25 °C — зимней ночью (−16) около +14.
## fire — клетка открытого огня (Fire.light_cells), например костёр или пожар.
const HEAT_POWER := {&"furnace": 800.0, &"hearth": 600.0, &"torch": 40.0, &"fire": 300.0}
## Выше этой температуры комната не нагревается.
const ROOM_MAX_TEMP := 35.0
## Инерция: за ROOM_TAU часов комната проходит ~63 % пути к цели.
const ROOM_TAU := 1.0
## Разрушенная комната (открыли дверь, пробили стену) остывает до уличной за столько часов.
const LEAK_HOURS := 1.0

# --- Растения ---
## В комнате растения растут, если в ней не холоднее этого.
const GROW_MIN_TEMP := 5.0

# --- Тепло героя (Vitals.warmth 0..100) ---
## Ощущаемая температура = место + одежда × CLOTHING_DEGREES + тёплое блюдо.
const CLOTHING_DEGREES := 0.3
const WARM_DISH_DEGREES := 10.0
## При такой ощущаемой температуре тепло не меняется.
const COMFORT_TEMP := 15.0
## Изменение тепла в час на градус разницы с комфортом, с пределами.
const WARMTH_PER_DEGREE := 0.5
const WARMTH_MAX_LOSS := 12.0
const WARMTH_MAX_GAIN := 15.0
## Сон в комнате не холоднее COMFORT_TEMP дополнительно греет столько в час.
const SLEEP_WARM_BONUS := 10.0
## Ниже этого тепла герою холодно: урон и медленная работа (как при сне 0).
const COLD_WARMTH := 25.0
const COLD_DAMAGE_PER_HOUR := 3.0
const COLD_WORK_MULT := 0.5

## Тепло одежды по id. Повторяет CombatData.CLOTHES[*].warmth; для вещей, которых
## там нет, берётся отсюда. Броня тепла не даёт.
const CLOTHING_WARMTH := {
	&"tshirt": 5.0,
	&"pants": 5.0,
	&"linen_shirt": 10.0,
	&"linen_pants": 10.0,
	&"fur_coat": 40.0,
	&"fur_hat": 15.0,
}
