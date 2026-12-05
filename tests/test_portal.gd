extends RefCounted


func test_portal_on_spawn_flat() -> String:
	var w := WorldGenerator.generate(12345)
	var p := Portal.create(w)
	var r := p.rect()
	if r.position.x < 730 or r.end.x > 771:
		return "портал не на площадке: %s" % r
	for x in range(r.position.x, r.end.x):
		if not Blocks.is_solid(w.get_block(Vector2i(x, r.end.y))):
			return "под порталом пусто"
	if not CreatureAI.passable(w, r):
		return "портал в земле"
	return ""


func test_zombie_damages_portal() -> String:
	var p := Portal.create_at(Vector2i(10, 19))
	var w := WorldData.new(40, 30, 1)
	for x in 40:
		w.set_block(Vector2i(x, 20), Blocks.Id.GRASS)
	var sp := Spawner.new()
	sp.list.append(Creature.new(&"zombie", Vector2i(15, 19)))
	var hp := p.hp
	for i in 100:
		sp.step_all(w, {hero = Rect2i(-100, -100, 1, 3), portal = p}, 0.05)
	if p.hp >= hp:
		return "портал цел"
	return ""


func test_broken_not_game_over() -> String:
	var g := GameState.new()
	var p := Portal.create_at(Vector2i(10, 19))
	p.damage(10000.0)
	g.tick(1.0)
	if not p.is_broken() or g.over:
		return "сломанный портал закончил игру"
	return ""


func test_repair_costs_and_heals() -> String:
	var p := Portal.create_at(Vector2i(10, 19))
	p.damage(10000.0)
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"stone", 10)
	if p.repair(bp):
		return "починка без железа"
	bp.add(&"iron_ingot", 2)
	if not p.repair(bp) or p.hp != PortalData.REPAIR_AMOUNT or p.is_broken():
		return "починка не прошла"
	if bp.count_of(&"stone") != 0 or bp.count_of(&"iron_ingot") != 0:
		return "ресурсы не потрачены"
	return ""


func test_repair_full_refused() -> String:
	var p := Portal.create_at(Vector2i(10, 19))
	var bp := Inventory.new(Inventory.BACKPACK)
	bp.add(&"stone", 99)
	bp.add(&"iron_ingot", 99)
	if p.repair(bp):
		return "целый портал чинится"
	return ""
