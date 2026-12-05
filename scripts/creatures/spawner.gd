class_name Spawner
extends RefCounted
## Появление и исчезновение существ. Детерминировано при одном rng. Только логика.

var list: Array[Creature] = []
var _acc := {}  # группа -> накопленные «доли» появления


func count(group: StringName) -> int:
	var n := 0
	for c in list:
		if _group(c.type) == group and not c.is_dead():
			n += 1
	return n


static func _group(type: StringName) -> StringName:
	return type if Creatures.SPAWN.has(type) else &"animal"


func hostile_near(hero: Rect2i, radius: float) -> bool:
	var hc := Vector2(hero.position) + Vector2(hero.size) / 2.0
	for c in list:
		if not c.is_dead() and c.data().hostile and c.center().distance_to(hc) <= radius:
			return true
	return false


## Продвинуть на hours игровых часов. clock — уже продвинутые часы,
## prev_total — их показание до этого шага. ctx как в CreatureAI.
func tick(w: WorldData, ctx: Dictionary, clock: Clock, prev_total: float, hours: float, rng: RandomNumberGenerator) -> void:
	list = list.filter(func(c): return not c.is_dead())
	if Clock.crossed(prev_total, clock.total_hours, TimeData.NIGHT_END):
		list = list.filter(func(c): return c.type != &"zombie")  # рассыпаются на рассвете
	for group in Creatures.SPAWN:
		var s: Dictionary = Creatures.SPAWN[group]
		if s.when == &"night" and not clock.is_night():
			continue
		if s.when == &"day" and clock.is_night():
			continue
		_acc[group] = _acc.get(group, 0.0) + s.rate * hours
		while _acc[group] >= 1.0:
			_acc[group] -= 1.0
			if count(group) < s.cap:
				_spawn(group, w, ctx, rng)


func _spawn(group: StringName, w: WorldData, ctx: Dictionary, rng: RandomNumberGenerator) -> void:
	var s: Dictionary = Creatures.SPAWN[group]
	var center: Vector2
	if s.around == &"portal" and ctx.get(&"portal") != null:
		center = ctx.portal.center()
	else:
		var h: Rect2i = ctx.hero
		center = Vector2(h.position) + Vector2(h.size) / 2.0
	var type := group
	if group == &"animal":
		type = _pick(s.weights, rng)
	for i in Creatures.SPAWN_TRIES:
		var side := -1 if rng.randf() < 0.5 else 1
		var x := int(center.x) + side * rng.randi_range(s.dist[0], s.dist[1])
		if x < 0 or x >= w.width:
			continue
		var cell := Vector2i(-1, -1)
		if group == &"spider":
			cell = _cave_floor(w, x, rng.randi_range(maxi(s.min_y, int(center.y) - s.y_spread), int(center.y) + s.y_spread))
		else:
			var sy := WorldGenerator.surface_y(w, x)
			if group == &"animal" and w.get_block(Vector2i(x, sy)) != Blocks.Id.GRASS:
				continue
			cell = Vector2i(x, sy - 1)
			if type == &"bird":
				cell.y -= Creatures.BIRD_SPAWN_HEIGHT
		if cell.x < 0:
			continue
		var c := Creature.new(type, cell)
		if CreatureAI.passable(w, c.rect()):
			list.append(c)
			return


## Пол тёмной пещеры под клеткой (x, y): воздух над твёрдым, неба не видно.
static func _cave_floor(w: WorldData, x: int, y: int) -> Vector2i:
	if y < Creatures.SPAWN.spider.min_y:
		return Vector2i(-1, -1)
	for yy in range(y, mini(y + Creatures.SPAWN.spider.y_spread, w.height - 1)):
		var c := Vector2i(x, yy)
		if w.get_block(c) == Blocks.Id.AIR and Blocks.is_solid(w.get_block(c + Vector2i.DOWN)):
			if not Light.sky_open(w, c):
				return c
			return Vector2i(-1, -1)
	return Vector2i(-1, -1)


static func _pick(weights: Dictionary, rng: RandomNumberGenerator) -> StringName:
	var total := 0
	for k in weights:
		total += weights[k]
	var r := rng.randi_range(1, total)
	for k in weights:
		r -= weights[k]
		if r <= 0:
			return k
	return weights.keys()[0]


## Шаг всех существ. Возвращает суммарный урон герою и порталу.
func step_all(w: WorldData, ctx: Dictionary, dt: float) -> Dictionary:
	var total := {hit_hero = 0.0, hit_portal = 0.0, hero_from = 0}
	for c in list:
		var ev := CreatureAI.step(c, w, ctx, dt)
		if ev.hit_hero > 0.0:
			total.hit_hero += ev.hit_hero
			var hc: Rect2i = ctx.hero
			total.hero_from = signi(int(signf(c.center().x - (hc.position.x + hc.size.x / 2.0))))
		total.hit_portal += ev.hit_portal
	var portal: Portal = ctx.get(&"portal")
	if portal != null and total.hit_portal > 0.0:
		portal.damage(total.hit_portal)
	return total
