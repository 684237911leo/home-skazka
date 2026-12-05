class_name NightSave
extends RefCounted
## Время, конец игры, надетое, существа и портал в простые данные и обратно.
## Пустые данные (сохранения 1.1–1.3) — утро первого дня, целый портал,
## без существ, на герое футболка и штаны.

const VERSION := 1


static func _stack(s: Variant) -> Variant:
	return null if s == null else [String(s.id), s.count, s.dur]


static func _unstack(a: Variant, layer: StringName) -> Variant:
	if not (a is Array and a.size() == 3) or typeof(a[0]) not in [TYPE_STRING, TYPE_STRING_NAME]:
		return null
	var id := StringName(a[0])
	if not Items.exists(id) or Equipment.layer_of(id) != layer:
		return null
	var dur = ItemsSave.num(a[2])
	if dur == null or dur <= 0:
		return null
	return Inventory.make_stack(id, 1, dur)


static func to_data(clock: Clock, over: bool, over_reason: StringName, eq: Equipment, spawner: Spawner, portal: Portal) -> Dictionary:
	var clothes := {}
	var armor := {}
	for p in CombatData.PARTS:
		clothes[String(p)] = _stack(eq.clothes[p])
		armor[String(p)] = _stack(eq.armor[p])
	var cr := []
	for c in spawner.list:
		if not c.is_dead():
			cr.append([String(c.type), c.cell.x, c.cell.y, c.hp, c.facing])
	return {
		version = VERSION,
		clock = {total = clock.total_hours, speed = clock.speed},
		over = over, reason = String(over_reason),
		equipment = {clothes = clothes, armor = armor, off_hand = _stack(eq.off_hand)},
		creatures = cr,
		portal = {x = portal.origin.x, y = portal.origin.y, hp = portal.hp},
	}


## {clock, over, over_reason, equipment, spawner, portal}; {} — версия новее.
## w нужен, чтобы поставить портал старым сохранениям.
static func from_data(d: Dictionary, w: WorldData) -> Dictionary:
	if ItemsSave.num_or(d.get("version", 0), 0) > VERSION:
		return {}
	var clock := Clock.new()
	var cd = d.get("clock")
	if cd is Dictionary:
		clock.total_hours = maxf(0.0, ItemsSave.fnum(cd.get("total"), TimeData.START_HOUR))
		clock.set_speed(ItemsSave.num_or(cd.get("speed"), 1))
	var ed = d.get("equipment")
	var eq := Equipment.new(not (ed is Dictionary))
	if ed is Dictionary:
		for p in CombatData.PARTS:
			var cl = ed.get("clothes")
			var ar = ed.get("armor")
			var s = _unstack(cl.get(String(p)) if cl is Dictionary else null, &"clothes")
			eq.clothes[p] = s if s != null and Equipment.part_of(s.id) == p else null
			var a = _unstack(ar.get(String(p)) if ar is Dictionary else null, &"armor")
			eq.armor[p] = a if a != null and Equipment.part_of(a.id) == p else null
		eq.off_hand = _unstack(ed.get("off_hand"), &"off_hand")
	var sp := Spawner.new()
	var crs = d.get("creatures", [])
	if crs is Array:
		for c in crs:
			if not (c is Array and c.size() == 5) or ItemsSave.num(c[1]) == null or ItemsSave.num(c[2]) == null:
				continue
			var type := StringName(str(c[0]))
			if not Creatures.exists(type):
				continue
			var cr := Creature.new(type, Vector2i(ItemsSave.num(c[1]), ItemsSave.num(c[2])))
			cr.hp = ItemsSave.fnum(c[3], cr.hp)
			if cr.hp <= 0.0:
				continue
			cr.facing = 1 if ItemsSave.num_or(c[4], 1) >= 0 else -1
			sp.list.append(cr)
	var portal: Portal
	var pd = d.get("portal")
	if pd is Dictionary and ItemsSave.num(pd.get("x")) != null and ItemsSave.num(pd.get("y")) != null:
		portal = Portal.create_at(Vector2i(ItemsSave.num(pd.x), ItemsSave.num(pd.y)))
		portal.hp = clampf(ItemsSave.fnum(pd.get("hp"), PortalData.MAX_HP), 0.0, PortalData.MAX_HP)
	else:
		portal = Portal.create(w)
	return {clock = clock, over = ItemsSave.flag(d.get("over")), over_reason = StringName(str(d.get("reason", ""))),
		equipment = eq, spawner = sp, portal = portal}
