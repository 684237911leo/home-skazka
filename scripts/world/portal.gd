class_name Portal
extends RefCounted
## Портал: прямоугольник клеток с запасом здоровья. Не блок мира. Только логика.

var origin: Vector2i  # левая нижняя клетка
var hp := PortalData.MAX_HP


## В центре площадки старта на поверхности.
static func create(w: WorldData) -> Portal:
	var p := Portal.new()
	var sp := WorldGenerator.spawn_range(w.width)
	var x := (sp.x + sp.y) / 2 - PortalData.SIZE.x / 2
	p.origin = Vector2i(x, WorldGenerator.surface_y(w, x) - 1)
	return p


static func create_at(origin_cell: Vector2i) -> Portal:
	var p := Portal.new()
	p.origin = origin_cell
	return p


func rect() -> Rect2i:
	var s := PortalData.SIZE
	return Rect2i(origin.x, origin.y - s.y + 1, s.x, s.y)


func center() -> Vector2:
	var r := rect()
	return Vector2(r.position) + Vector2(r.size) / 2.0


func is_broken() -> bool:
	return hp <= 0.0


func damage(n: float) -> void:
	hp = maxf(0.0, hp - n)


## Одна починка на REPAIR_AMOUNT. Ресурсы из рюкзака, потом из сундуков рядом.
func repair(bp: Inventory, objects: WorldObjects = null) -> bool:
	if hp >= PortalData.MAX_HP:
		return false
	var srcs: Array[Inventory] = [bp]
	if objects != null:
		srcs.append_array(objects.chests_near_area(rect(), PortalData.CHEST_RADIUS))
	if not Crafting.has_all(PortalData.REPAIR_COST, srcs):
		return false
	Crafting.take_all(PortalData.REPAIR_COST, srcs)
	hp = minf(PortalData.MAX_HP, hp + PortalData.REPAIR_AMOUNT)
	return true
