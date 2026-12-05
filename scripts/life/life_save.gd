class_name LifeSave
extends RefCounted
## Показатели, навыки и растения в простые данные и обратно.
## Строковые id: неизвестные навыки, перки и растения пропускаются.
## Пустые данные (сохранения 1.1 и 1.2) — умолчания.

const VERSION := 1


static func to_data(v: Vitals, s: Skills, f: Farm) -> Dictionary:
	var levels := {}
	var xp := {}
	for k in s.levels:
		levels[String(k)] = s.levels[k]
		xp[String(k)] = s.xp[k]
	var plants := []
	var cells := f.plants.keys()
	cells.sort()
	for c in cells:
		var p: Dictionary = f.plants[c]
		plants.append([c.x, c.y, String(p.type), p.growth, p.water, p.fert, p.wild, p.grown])
	return {
		version = VERSION,
		vitals = {health = v.health, food = v.food, sleep = v.sleep, warmth = v.warmth,
			warm_hours = v.warm_hours, sleeping = v.sleeping, bed = v.bed_id},
		skills = {levels = levels, xp = xp, perks = s.perks.map(func(p): return String(p)),
			pending = s.pending.map(func(p): return [String(p.skill), p.level])},
		farm = plants,
	}


## {vitals, skills, farm}; {} — данные новее этой версии игры.
static func from_data(d: Dictionary) -> Dictionary:
	if ItemsSave.num_or(d.get("version", 0), 0) > VERSION:
		return {}
	var v := Vitals.new()
	var s := Skills.new()
	var f := Farm.new()
	var vd = d.get("vitals")
	if vd is Dictionary:
		v.health = clampf(ItemsSave.fnum(vd.get("health"), Needs.MAX), 0.0, Needs.MAX)
		v.food = clampf(ItemsSave.fnum(vd.get("food"), Needs.MAX), 0.0, Needs.MAX)
		v.sleep = clampf(ItemsSave.fnum(vd.get("sleep"), Needs.MAX), 0.0, Needs.MAX)
		v.warmth = ItemsSave.fnum(vd.get("warmth"), Needs.WARMTH_DEFAULT)
		v.warm_hours = maxf(0.0, ItemsSave.fnum(vd.get("warm_hours"), 0.0))
		v.sleeping = ItemsSave.flag(vd.get("sleeping"))
		v.bed_id = ItemsSave.num_or(vd.get("bed"), -1)
	var sd = d.get("skills")
	if sd is Dictionary:
		var lv = sd.get("levels", {})
		var xp = sd.get("xp", {})
		for k in SkillsData.IDS:
			if lv is Dictionary and lv.has(String(k)):
				s.levels[k] = maxi(1, ItemsSave.num_or(lv[String(k)], 1))
			if xp is Dictionary and xp.has(String(k)):
				s.xp[k] = maxi(0, ItemsSave.num_or(xp[String(k)], 0))
		var perks = sd.get("perks", [])
		for p in perks if perks is Array else []:
			var id := StringName(str(p))
			if not SkillsData.find_perk(id).is_empty() and not s.has_perk(id):
				s.perks.append(id)
		var pend = sd.get("pending", [])
		for p in pend if pend is Array else []:
			if p is Array and p.size() == 2 and StringName(str(p[0])) in SkillsData.IDS and ItemsSave.num(p[1]) != null:
				s.pending.append({skill = StringName(str(p[0])), level = ItemsSave.num(p[1])})
	var fd = d.get("farm")
	if fd is Array:
		for p in fd:
			if not (p is Array and p.size() == 8) or ItemsSave.num(p[0]) == null or ItemsSave.num(p[1]) == null:
				continue
			var type := StringName(str(p[2]))
			if not Plants.exists(type):
				continue
			f.restore(Vector2i(ItemsSave.num(p[0]), ItemsSave.num(p[1])), {type = type,
				growth = maxf(0.0, ItemsSave.fnum(p[3], 0.0)), water = maxf(0.0, ItemsSave.fnum(p[4], 0.0)),
				fert = ItemsSave.flag(p[5]), wild = ItemsSave.flag(p[6]), grown = ItemsSave.flag(p[7])})
	return {vitals = v, skills = s, farm = f}
