class_name Skills
extends RefCounted
## Навыки героя: уровни, опыт, выбранные перки и ожидающие выбора. Только логика.

var levels := {}  # навык -> уровень (с 1)
var xp := {}  # навык -> опыт внутри уровня
var perks: Array[StringName] = []
## Ожидающие выбора перка: [{skill, level}]. Остаются, даже если вариантов пока нет.
var pending: Array = []


func _init() -> void:
	for s in SkillsData.IDS:
		levels[s] = 1
		xp[s] = 0


func level(skill: StringName) -> int:
	return levels.get(skill, 1)


## Добавляет опыт. Возвращает, сколько уровней получено.
func add_xp(skill: StringName, amount: int) -> int:
	if not levels.has(skill) or amount <= 0:
		return 0
	xp[skill] += amount
	var gained := 0
	while xp[skill] >= SkillsData.xp_to_next(levels[skill]):
		xp[skill] -= SkillsData.xp_to_next(levels[skill])
		levels[skill] += 1
		gained += 1
		if levels[skill] % SkillsData.PERK_EVERY == 0:
			pending.append({skill = skill, level = levels[skill]})
	return gained


## Опыт за дело из SkillsData.XP. Возвращает полученные уровни.
func act(action: StringName) -> int:
	var x: Array = SkillsData.XP.get(action, [])
	if x.is_empty():
		return 0
	return add_xp(x[0], x[1])


## Ожидающие выбора, для которых варианты уже есть.
func choosable() -> Array:
	return pending.filter(func(p): return not SkillsData.perk_options(p.skill, p.level).is_empty())


func options(skill: StringName, lvl: int) -> Array:
	return SkillsData.perk_options(skill, lvl)


func choose(skill: StringName, lvl: int, perk_id: StringName) -> bool:
	var idx := -1
	for i in pending.size():
		if pending[i].skill == skill and pending[i].level == lvl:
			idx = i
	if idx == -1:
		return false
	for p in options(skill, lvl):
		if p.id == perk_id:
			pending.remove_at(idx)
			perks.append(perk_id)
			return true
	return false


func has_perk(id: StringName) -> bool:
	return id in perks


## Итоговое число: база + прибавка за уровни, затем перки.
func stat(name: StringName) -> float:
	var v: float = SkillsData.STATS.get(name, 0.0)
	for s in SkillsData.LEVEL_BONUS:
		var b: Dictionary = SkillsData.LEVEL_BONUS[s]
		if b.has(name):
			v += b[name] * (level(s) - 1)
	for id in perks:
		var eff = SkillsData.find_perk(id).get(&"stats", {}).get(name)
		if eff == null:
			continue
		if eff[0] == "mul":
			v *= eff[1]
		else:
			v += eff[1]
	return v


## Бросок шанса из числа навыка (rng обязателен для шансов).
func roll(name: StringName, rng: RandomNumberGenerator) -> bool:
	if rng == null:
		return false
	var c := stat(name)
	return c > 0.0 and rng.randf() < c
