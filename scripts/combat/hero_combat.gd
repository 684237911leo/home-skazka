class_name HeroCombat
extends RefCounted
## Активный бой героя: удар, уклонение, получение урона. Позицию и направление
## передаёт сцена; двигает героя тоже сцена. Только логика.

var attack_cd := 0.0
var dodge_cd := 0.0
var iframes := 0.0


func tick(dt: float) -> void:
	attack_cd = maxf(0.0, attack_cd - dt)
	dodge_cd = maxf(0.0, dodge_cd - dt)
	iframes = maxf(0.0, iframes - dt)


static func weapon_of(bp: Inventory, slot: int) -> Dictionary:
	var s = bp.slots[slot] if slot >= 0 else null
	if s != null and CombatData.WEAPONS.has(s.id):
		return CombatData.WEAPONS[s.id]
	return CombatData.FIST


## Удар оружием из слота рюкзака (slot -1 — кулак). pos — центр героя в клетках,
## facing ±1, targets — существа. {ok, hits, kills, projectile}.
func attack(pos: Vector2, facing: int, bp: Inventory, slot: int, targets: Array, skills: Skills = null) -> Dictionary:
	var res := {ok = false, hits = [], kills = 0, projectile = null}
	if attack_cd > 0.0:
		return res
	var wpn := weapon_of(bp, slot)
	var dmg: float = wpn.dmg * (skills.stat(&"damage") if skills != null else 1.0)
	if wpn.kind == &"bow":
		if not bp.remove(wpn.ammo, 1):
			return res
		res.projectile = Projectile.new(pos, Vector2(facing * wpn.arrow_speed, 0.0), dmg)
		Tools.wear(bp, slot)
	else:
		for t in targets:
			if t.is_dead():
				continue
			var d: Vector2 = t.center() - pos
			if d.x * facing < -0.5 or absf(d.x) > wpn.range or absf(d.y) > CombatData.MELEE_HEIGHT:
				continue
			res.hits.append(t)
			if t.hit(dmg, facing):
				res.kills += 1
			if skills != null:
				skills.act(&"hit")
		if skills != null:
			for i in res.kills:
				skills.act(&"kill")
		if not res.hits.is_empty() and slot >= 0 and wpn != CombatData.FIST:
			Tools.wear(bp, slot)
	attack_cd = wpn.cd
	res.ok = true
	return res


## Рывок. Возвращает сдвиг в клетках по x (0 — на перезарядке).
func dodge(facing: int) -> float:
	if dodge_cd > 0.0:
		return 0.0
	dodge_cd = CombatData.DODGE_COOLDOWN
	iframes = CombatData.DODGE_IFRAMES
	return facing * CombatData.DODGE_DISTANCE


## Удар по герою. from_dir — где враг (+1 справа, −1 слева), facing — куда смотрит
## герой. Возвращает пришедший урон (0 — увернулся).
func take_hit(amount: float, from_dir: int, facing: int, vitals: Vitals, eq: Equipment, skills: Skills = null) -> float:
	if iframes > 0.0 or amount <= 0.0:
		return 0.0
	var dmg := amount * (skills.stat(&"damage_taken") if skills != null else 1.0)
	if eq.has_shield() and from_dir == facing:
		dmg *= CombatData.SHIELD_PASS
		eq.wear_shield()
	dmg = Damage.reduce(dmg, eq.defense())
	eq.wear_armor()
	vitals.damage(dmg)
	return dmg
