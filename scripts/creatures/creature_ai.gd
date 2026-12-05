class_name CreatureAI
extends RefCounted
## Поведение существ на сетке мира: падение, шаг, подъём на ступеньку, лазание,
## погоня, бегство, удар, ломание блоков. Только логика.
##
## ctx: {hero: Rect2i, portal: Portal или null, skills: Skills или null,
##       farm: Farm или null} — всё необязательно, кроме hero.


static func passable(w: WorldData, r: Rect2i) -> bool:
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var c := Vector2i(x, y)
			if not w.in_bounds(c) or Blocks.is_solid(w.get_block(c)):
				return false
	return true


static func supported(w: WorldData, c: Creature) -> bool:
	var r := c.rect()
	for x in range(r.position.x, r.end.x):
		if Blocks.is_solid(w.get_block(Vector2i(x, r.end.y))):
			return true
	return false


static func touching_wall(w: WorldData, c: Creature) -> bool:
	var r := c.rect()
	for y in range(r.position.y, r.end.y):
		if Blocks.is_solid(w.get_block(Vector2i(r.position.x - 1, y))) or Blocks.is_solid(w.get_block(Vector2i(r.end.x, y))):
			return true
	return false


## Расстояние между прямоугольниками по осям (0 — касаются или пересекаются).
static func gap(a: Rect2i, b: Rect2i) -> Vector2i:
	return Vector2i(maxi(0, maxi(a.position.x - b.end.x, b.position.x - a.end.x)),
		maxi(0, maxi(a.position.y - b.end.y, b.position.y - a.end.y)))


static func in_reach(a: Rect2i, b: Rect2i, reach: float) -> bool:
	var g := gap(a, b)
	return g.x < reach and g.y < 1


## Один шаг логики. Возвращает события: {hit_hero, hit_portal, broke (клетка или null)}.
static func step(c: Creature, w: WorldData, ctx: Dictionary, dt: float) -> Dictionary:
	var ev := {hit_hero = 0.0, hit_portal = 0.0, broke = null}
	if c.is_dead():
		return ev
	var d := c.data()
	c.attack_cd = maxf(0.0, c.attack_cd - dt)
	c.angry = maxf(0.0, c.angry - dt)
	c.scared = maxf(0.0, c.scared - dt)
	var flies: bool = d.get(&"flies", false)
	var climbs: bool = d.get(&"climbs", false)
	# Гравитация
	if not flies and not supported(w, c) and not (climbs and touching_wall(w, c)):
		for i in Creatures.FALL_PER_STEP:
			var down := c.rect()
			down.position.y += 1
			if passable(w, down):
				c.cell.y += 1
		return ev
	var hero: Rect2i = ctx.get(&"hero", Rect2i(-1000, -1000, 1, 1))
	var portal: Portal = ctx.get(&"portal")
	var me := c.rect()
	var to_hero := Vector2(hero.position) + Vector2(hero.size) / 2.0 - c.center()
	var hero_near: bool = to_hero.length() <= d.aggro
	var dir := Vector2i.ZERO
	match d.ai:
		&"zombie":
			if hero_near:
				dir.x = signi(roundi(to_hero.x))
				_try_attack(c, me, hero, d, ev, &"hit_hero")
			elif portal != null:
				dir.x = signi(roundi(portal.center().x - c.center().x))
				if in_reach(me, portal.rect(), d.reach):
					dir.x = 0
					if c.attack_cd <= 0.0:
						ev.hit_portal = d.dmg
						c.attack_cd = d.cd
		&"spider":
			if hero_near:
				dir.x = signi(roundi(to_hero.x))
				dir.y = signi(roundi(to_hero.y))
				_try_attack(c, me, hero, d, ev, &"hit_hero")
		&"boar":
			if c.angry > 0.0:
				dir.x = signi(roundi(to_hero.x))
				_try_attack(c, me, hero, d, ev, &"hit_hero")
		&"flee":
			if c.scared > 0.0 or hero_near:
				var away := -signi(roundi(to_hero.x))
				if c.scared > 0.0 and c.hit_from != 0:
					away = c.hit_from
				dir.x = away if away != 0 else 1
				if flies:
					dir.y = -1
	if dir.x != 0:
		c.facing = dir.x
	if in_reach(me, hero, d.reach) and d.hostile and dir.x == signi(roundi(to_hero.x)):
		dir.x = 0  # уже дерётся, ближе не лезет
	c.move_acc += d.speed * dt
	while c.move_acc >= 1.0:
		c.move_acc -= 1.0
		if not _move(c, w, ctx, dir, flies, climbs, ev, dt):
			break
	if dir == Vector2i.ZERO:
		c.move_acc = 0.0
	return ev


static func _try_attack(c: Creature, me: Rect2i, target: Rect2i, d: Dictionary, ev: Dictionary, key: StringName) -> void:
	if d.dmg > 0.0 and c.attack_cd <= 0.0 and in_reach(me, target, d.reach):
		ev[key] = d.dmg
		c.attack_cd = d.cd


## Шаг на одну клетку. false — дальше идти нельзя в этом шаге.
static func _move(c: Creature, w: WorldData, ctx: Dictionary, dir: Vector2i, flies: bool, climbs: bool, ev: Dictionary, dt: float) -> bool:
	if dir == Vector2i.ZERO:
		return false
	var r := c.rect()
	if flies:
		var t := Rect2i(r.position + dir, r.size)
		if passable(w, t):
			c.cell += dir
			return true
		t = Rect2i(r.position + Vector2i(dir.x, 0), r.size)
		if dir.x != 0 and passable(w, t):
			c.cell.x += dir.x
			return true
		return false
	if dir.x != 0:
		var ahead := Rect2i(r.position + Vector2i(dir.x, 0), r.size)
		if passable(w, ahead):
			c.cell.x += dir.x
			return true
		for k in range(1, int(c.data().step) + 1):
			var up := Rect2i(r.position + Vector2i(0, -k), r.size)
			var up_ahead := Rect2i(r.position + Vector2i(dir.x, -k), r.size)
			if passable(w, up) and passable(w, up_ahead):
				c.cell += Vector2i(dir.x, -k)
				return true
	if climbs and (dir.y < 0 or dir.x != 0):
		var up := Rect2i(r.position + Vector2i(0, -1), r.size)
		if touching_wall(w, c) and passable(w, up):
			c.cell.y -= 1
			return true
	if c.data().has(&"break_mult") and dir.x != 0:
		_break_ahead(c, w, ctx, dir.x, ev)
	return false


## Зомби ломает нижний твёрдый блок перед собой. Время копится между шагами.
static func _break_ahead(c: Creature, w: WorldData, ctx: Dictionary, dx: int, ev: Dictionary) -> void:
	var r := c.rect()
	var x := r.end.x if dx > 0 else r.position.x - 1
	var target := Vector2i(-1, -1)
	for y in range(r.end.y - 1, r.position.y - 1, -1):
		if Blocks.is_solid(w.get_block(Vector2i(x, y))):
			target = Vector2i(x, y)
			break
	if target.x < 0:
		return
	var base := Blocks.dig_time(w.get_block(target))
	if base < 0.0 or not w.in_bounds(target):
		return
	if target != c.break_cell:
		c.break_cell = target
		c.break_time = 0.0
	c.break_time += 1.0 / c.data().speed
	var skills: Skills = ctx.get(&"skills")
	var need: float = base * c.data().break_mult * (skills.stat(&"block_strength") if skills != null else 1.0)
	if c.break_time >= need:
		w.set_block(target, Blocks.Id.AIR)
		var farm: Farm = ctx.get(&"farm")
		if farm != null:
			farm.on_block_changed(w, target)
		ev.broke = target
		c.break_cell = Vector2i(-1, -1)
		c.break_time = 0.0


## Добыча с убитого существа в рюкзак. Возвращает то, что не влезло.
static func loot_to(c: Creature, bp: Inventory, rng: RandomNumberGenerator) -> Dictionary:
	var left := {}
	var items := Creatures.loot(c.type, rng)
	for item in items:
		var n := bp.add(item, items[item])
		if n > 0:
			left[item] = n
	return left
