extends RefCounted


func test_defense_formula() -> String:
	if Damage.reduce(10.0, 0.0) != 10.0:
		return "без брони"
	if not is_equal_approx(Damage.reduce(10.0, CombatData.ARMOR_K), 5.0):
		return "def=K должна резать вдвое"
	if not Damage.reduce(10.0, 100.0) > 0.0:
		return "броня снимает весь урон"
	return ""


func test_death_ends_game() -> String:
	var g := GameState.new()
	g.vitals.damage(1000.0)
	g.tick(1.0)
	if not g.over or g.over_reason != &"hero_dead":
		return "смерть не закончила игру"
	return ""


func test_starvation_ends_game() -> String:
	var g := GameState.new()
	g.clock.set_speed(3)
	for i in 200:
		g.tick(60.0)
	if not g.over:
		return "голод за 600 часов не убил"
	return ""


func test_paused_state_frozen() -> String:
	var g := GameState.new()
	g.clock.set_speed(0)
	g.tick(10000.0)
	if g.vitals.food != Needs.MAX or g.clock.hour() != TimeData.START_HOUR:
		return "пауза не заморозила"
	return ""


func test_over_state_stops_tick() -> String:
	var g := GameState.new()
	g.over = true
	if g.tick(60.0) != 0.0:
		return "после конца время идёт"
	return ""


func test_game_grows_farm() -> String:
	var w := WorldData.new(10, 10, 1)
	for x in 10:
		w.set_block(Vector2i(x, 8), Blocks.Id.GRASS)
	var g := GameState.new()
	var bp := Inventory.new(4)
	bp.add(&"oak_sapling")
	g.farm.plant(w, Vector2i(5, 7), bp, 0)
	g.tick(60.0, w)
	if g.farm.plant_at(Vector2i(5, 7)).growth <= 0.0:
		return "растение не растёт в игре"
	return ""
