extends RefCounted
## Комнаты: поиск заливкой, двери, кэш, нагрев, остывание, скорость.

const TC := preload("res://tests/test_climate.gd")
const SURFACE := 20


func _world(wd := 60, ht := 80) -> WorldData:
	var w := WorldData.new(wd, ht, 5)
	for x in wd:
		for y in range(SURFACE, ht):
			w.set_block(Vector2i(x, y), Blocks.Id.STONE)
	return w


func test_closed_room_found_hole_not() -> String:
	var w := _world()
	TC.box(w, 10, SURFACE - 4, 6, 4)
	var r := Rooms.new(w)
	var room := r.room_at(Vector2i(12, SURFACE - 2))
	if room.is_empty() or room.area != 24:
		return "комната 6×4 не найдена: %s" % [room.get(&"area")]
	if r.room_id_at(Vector2i(12, SURFACE - 8)) != -1:
		return "улица считается комнатой"
	if r.room_id_at(Vector2i(9, SURFACE - 2)) != -1:
		return "стена считается комнатой"
	# Дыра в стене — комнаты нет.
	var hole := Vector2i(9, SURFACE - 2)
	w.set_block(hole, Blocks.Id.AIR)
	r.notify_block_changed(hole)
	if r.room_id_at(Vector2i(12, SURFACE - 2)) != -1:
		return "комната с дырой"
	# Заделали — снова комната.
	w.set_block(hole, Blocks.Id.PLANKS)
	r.notify_block_changed(hole)
	if r.room_id_at(Vector2i(12, SURFACE - 2)) == -1:
		return "заделанная комната не найдена"
	return ""


func test_area_limits() -> String:
	var w := _world()
	TC.box(w, 5, SURFACE - 2, 2, 2)  # 4 клетки — ниша
	TC.box(w, 20, SURFACE - 3, 2, 3)  # 6 клеток — комната
	var r := Rooms.new(w)
	if r.room_id_at(Vector2i(5, SURFACE - 1)) != -1:
		return "ниша из 4 клеток — комната"
	if r.room_id_at(Vector2i(20, SURFACE - 1)) == -1:
		return "6 клеток — не комната"
	var big := _world(80, 100)
	TC.box(big, 2, 30, 30, 15)  # 450 клеток
	TC.box(big, 40, 30, 20, 20)  # 400 клеток
	var rb := Rooms.new(big)
	if rb.room_id_at(Vector2i(10, 35)) != -1:
		return "зал 450 клеток — комната"
	if rb.room_id_at(Vector2i(45, 35)) == -1:
		return "400 клеток — не комната"
	return ""


func test_door_closed_open() -> String:
	var w := _world()
	TC.box(w, 10, SURFACE - 4, 6, 4)
	var door := Vector2i(16, SURFACE - 1)
	w.set_block(door, Blocks.Id.AIR)
	var closed := {door: true}
	var r := Rooms.new(w, func(c: Vector2i) -> bool: return closed.get(c, false))
	var inside := Vector2i(12, SURFACE - 2)
	if r.room_id_at(inside) == -1:
		return "с закрытой дверью нет комнаты"
	closed[door] = false
	r.notify_block_changed(door)
	if r.room_id_at(inside) != -1:
		return "с открытой дверью комната"
	return ""


func test_furnace_heats_room_and_leak() -> String:
	var w := _world()
	TC.box(w, 10, SURFACE - 4, 6, 4)
	var clock := Clock.new()
	clock.total_hours = 22 * 24.0 + 2.0  # зимняя ночь
	var cl := Climate.new(clock, w)
	var objs := WorldObjects.new()
	if objs.place(w, &"furnace", Vector2i(10, SURFACE - 1), Rect2i()) < 0:
		return "печь не встала"
	var inside := Vector2i(14, SURFACE - 2)
	var out := cl.room_outside(inside)
	cl.tick(0.0, Climate.sources_from(objs))
	if absf(cl.temp_at(inside) - out) > 0.01:
		return "новая комната не с уличной: %f / %f" % [cl.temp_at(inside), out]
	cl.tick(0.5, Climate.sources_from(objs))
	var half := cl.temp_at(inside)
	cl.tick(5.0, Climate.sources_from(objs))
	var hot := cl.temp_at(inside)
	if not (half > out and hot > half):
		return "не греется плавно: %f → %f → %f" % [out, half, hot]
	var expect := Rooms.target_temp(out, ClimateData.HEAT_POWER[&"furnace"], 24)
	if absf(hot - expect) > 0.5:
		return "цель %f, а %f" % [expect, hot]
	if hot < 10.0:
		return "печь в 24 клетках зимней ночью даёт только %f" % hot
	# Печь потухла — остывает к укрытию.
	cl.tick(6.0, Climate.sources_from(objs, [], func(_id: int) -> bool: return false))
	if absf(cl.temp_at(inside) - (out + ClimateData.ROOM_SHELTER)) > 0.5:
		return "без огня %f" % cl.temp_at(inside)
	cl.tick(6.0, Climate.sources_from(objs))
	# Дыра: тепло уходит примерно за час.
	var hole := Vector2i(16, SURFACE - 2)
	w.set_block(hole, Blocks.Id.AIR)
	cl.notify_block_changed(hole)
	var just := cl.temp_at(inside)
	if absf(just - hot) > 0.5:
		return "тепло пропало сразу: %f" % just
	cl.tick(0.5, Climate.sources_from(objs))
	var mid := cl.temp_at(inside)
	if not (mid < just and mid > out):
		return "через полчаса %f" % mid
	cl.tick(0.6, Climate.sources_from(objs))
	if absf(cl.temp_at(inside) - cl.room_outside(inside)) > 0.01:
		return "через час не остыло: %f" % cl.temp_at(inside)
	return ""


func test_recompute_after_digging_wall() -> String:
	var w := _world()
	TC.box(w, 10, SURFACE - 4, 4, 4)
	TC.box(w, 15, SURFACE - 4, 4, 4)  # общая стена x=14
	var r := Rooms.new(w)
	var a := r.room_at(Vector2i(11, SURFACE - 2))
	var b := r.room_at(Vector2i(16, SURFACE - 2))
	if a.is_empty() or b.is_empty() or a.id == b.id:
		return "две комнаты не найдены"
	var wall := Vector2i(14, SURFACE - 2)
	w.set_block(wall, Blocks.Id.AIR)
	r.notify_block_changed(wall)
	var m := r.room_at(Vector2i(11, SURFACE - 2))
	if m.is_empty() or m.area != 33 or m.id != r.room_id_at(Vector2i(16, SURFACE - 2)):
		return "после копания стены не одна комната: %s" % [m.get(&"area")]
	return ""


func test_far_change_keeps_cache() -> String:
	var w := _world()
	TC.box(w, 10, SURFACE - 4, 6, 4)
	var r := Rooms.new(w)
	var id := r.room_id_at(Vector2i(12, SURFACE - 2))
	var far := Vector2i(40, SURFACE + 5)
	w.set_block(far, Blocks.Id.AIR)
	r.notify_block_changed(far)
	if r.room_id_at(Vector2i(12, SURFACE - 2)) != id:
		return "кэш сброшен дальней правкой"
	return ""


func test_perf_50_rooms() -> String:
	var w := _world(200, 120)
	var r := Rooms.new(w)
	var cells := []
	for i in 50:
		var x := 2 + (i % 10) * 19
		var y := 30 + (i / 10) * 12
		TC.box(w, x, y, 16, 8)  # 128 клеток
		cells.append(Vector2i(x + 1, y + 1))
		if r.room_id_at(cells[-1]) == -1:
			return "комната %d не найдена" % i
	var wall := Vector2i(cells[25].x - 1, cells[25].y + 2)
	var best := INF
	for k in 5:
		w.set_block(wall, Blocks.Id.PLANKS)
		var t0 := Time.get_ticks_usec()
		r.notify_block_changed(wall)
		var ok := r.room_id_at(cells[25]) != -1
		var dt := Time.get_ticks_usec() - t0
		if not ok:
			return "комната пропала"
		best = minf(best, dt)
	if r.rooms.size() != 50:
		return "комнат %d" % r.rooms.size()
	if best >= 1000.0:
		return "пересчёт %d мкс" % best
	return ""


func test_fire_cells_heat() -> String:
	var src := Climate.sources_from(null, [], Callable(), [Vector2i(3, 4)])
	if src.size() != 1 or src[0][1] != ClimateData.HEAT_POWER[&"fire"]:
		return "огонь не источник: %s" % [src]
	var room := {cells = {Vector2i(3, 4): true}}
	if Rooms.heat_in(room, src) <= 0.0:
		return "огонь не греет комнату"
	return ""
