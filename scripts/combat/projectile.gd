class_name Projectile
extends RefCounted
## Стрела: летит с гравитацией, останавливается о твёрдый блок, бьёт первую цель.
## Позиция и скорость в клетках. Цели — объекты с rect() и hit(dmg, dir).

var pos: Vector2
var vel: Vector2
var dmg: float
var age := 0.0
var done := false


func _init(p_pos: Vector2, p_vel: Vector2, p_dmg: float) -> void:
	pos = p_pos
	vel = p_vel
	dmg = p_dmg


## {done, hit (цель или null), killed}.
func tick(dt: float, w: WorldData, targets: Array) -> Dictionary:
	var res := {done = done, hit = null, killed = false}
	if done:
		return res
	var steps := maxi(1, ceili(vel.length() * dt / 0.5))
	var sdt := dt / steps
	for i in steps:
		vel.y += CombatData.ARROW_GRAVITY * sdt
		pos += vel * sdt
		age += sdt
		var c := Vector2i(floori(pos.x), floori(pos.y))
		if Blocks.is_solid(w.get_block(c)):
			done = true
			break
		for t in targets:
			if t.is_dead():
				continue
			var r: Rect2i = t.rect()
			if Rect2(r).has_point(pos):
				res.killed = t.hit(dmg, signi(int(signf(vel.x))))
				res.hit = t
				done = true
				break
		if done or age >= CombatData.ARROW_LIFETIME:
			done = true
			break
	res.done = done
	return res
