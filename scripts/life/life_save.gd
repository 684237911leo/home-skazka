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
	if int(d.get("version", 0)) > VERSION:
		return {}
	var v := Vitals.new()
	var s := Skills.new()
	var f := Farm.new()
	var vd = d.get("vitals")
	if vd is Dictionary:
		v.health = clampf(float(vd.get("health", Needs.MAX)), 0.0, Needs.MAX)
		v.food = clampf(float(vd.get("food", Needs.MAX)), 0.0, Needs.MAX)
		v.sleep = clampf(float(vd.get("sleep", Needs.MAX)), 0.0, Needs.MAX)
		v.warmth = float(vd.get("warmth", Needs.WARMTH_DEFAULT))
		v.warm_hours = maxf(0.0, float(vd.get("warm_hours", 0.0)))
		v.sleeping = bool(vd.get("sleeping", false))
		v.bed_id = int(vd.get("bed", -1))
	var sd = d.get("skills")
	if sd is Dictionary:
		var lv = sd.get("levels", {})
		var xp = sd.get("xp", {})
		for k in SkillsData.IDS:
			if lv is Dictionary and lv.has(String(k)):
				s.levels[k] = maxi(1, int(lv[String(k)]))
			if xp is Dictionary and xp.has(String(k)):
				s.xp[k] = maxi(0, int(xp[String(k)]))
		for p in sd.get("perks", []):
			var id := StringName(str(p))
			if not SkillsData.find_perk(id).is_empty() and not s.has_perk(id):
				s.perks.append(id)
		for p in sd.get("pending", []):
			if p is Array and p.size() == 2 and StringName(str(p[0])) in SkillsData.IDS:
				s.pending.append({skill = StringName(str(p[0])), level = int(p[1])})
	var fd = d.get("farm")
	if fd is Array:
		for p in fd:
			if not (p is Array and p.size() == 8):
				continue
			var type := StringName(str(p[2]))
			if not Plants.exists(type):
				continue
			f.restore(Vector2i(int(p[0]), int(p[1])), {type = type, growth = float(p[3]), water = float(p[4]),
				fert = bool(p[5]), wild = bool(p[6]), grown = bool(p[7])})
	return {vitals = v, skills = s, farm = f}
