class_name Creature
extends RefCounted
## Одно существо на сетке мира. cell — левая нижняя клетка (ноги).
## Поведение — в CreatureAI. Только логика.

var type: StringName
var cell: Vector2i
var hp: float
var facing := 1
var attack_cd := 0.0
var move_acc := 0.0
## Ломаемый блок и прогресс в секундах (зомби).
var break_cell := Vector2i(-1, -1)
var break_time := 0.0
## Сколько ещё секунд злится (кабан) или убегает (животные).
var angry := 0.0
var scared := 0.0
## Направление, откуда пришёл последний удар (для бегства).
var hit_from := 0


func _init(p_type: StringName, p_cell: Vector2i) -> void:
	type = p_type
	cell = p_cell
	hp = data().get(&"hp", 1.0)


func data() -> Dictionary:
	return Creatures.get_data(type)


func size() -> Vector2i:
	return data().get(&"size", Vector2i.ONE)


func rect() -> Rect2i:
	var s := size()
	return Rect2i(cell.x, cell.y - s.y + 1, s.x, s.y)


func center() -> Vector2:
	var r := rect()
	return Vector2(r.position) + Vector2(r.size) / 2.0


func is_dead() -> bool:
	return hp <= 0.0


## Получить удар. from_dir — направление удара (+1 — слева направо). true — убит.
func hit(dmg: float, from_dir: int) -> bool:
	if is_dead():
		return false
	hp -= dmg
	hit_from = from_dir
	match data().get(&"ai"):
		&"boar":
			angry = Creatures.BOAR_ANGRY_SECONDS
		&"flee":
			scared = Creatures.FLEE_SECONDS
	return is_dead()
