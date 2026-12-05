class_name Equipment
extends RefCounted
## Надетое: два слоя по частям тела (одежда — тепло, броня — защита) и щит во
## второй руке. Видна верхняя вещь. Вещи — стопки {id, count, dur}. Только логика.

var clothes := {}  # часть -> стопка или null
var armor := {}
var off_hand: Variant = null


func _init(start: bool = true) -> void:
	for p in CombatData.PARTS:
		clothes[p] = null
		armor[p] = null
	if start:
		for id in CombatData.START_CLOTHES:
			clothes[CombatData.CLOTHES[id].part] = Inventory.make_stack(id, 1)


static func layer_of(id: StringName) -> StringName:
	if CombatData.CLOTHES.has(id):
		return &"clothes"
	if CombatData.ARMOR.has(id):
		return &"armor"
	if id in CombatData.SHIELDS:
		return &"off_hand"
	return &""


static func part_of(id: StringName) -> StringName:
	if CombatData.CLOTHES.has(id):
		return CombatData.CLOTHES[id].part
	if CombatData.ARMOR.has(id):
		return CombatData.ARMOR[id].part
	return &""


## Надеть вещь из слота рюкзака; снятая вещь встаёт на её место.
func equip(bp: Inventory, slot: int) -> bool:
	var s = bp.get_slot(slot)
	if s == null:
		return false
	match layer_of(s.id):
		&"clothes":
			bp.slots[slot] = clothes[part_of(s.id)]
			clothes[part_of(s.id)] = s
		&"armor":
			bp.slots[slot] = armor[part_of(s.id)]
			armor[part_of(s.id)] = s
		&"off_hand":
			bp.slots[slot] = off_hand
			off_hand = s
		_:
			return false
	return true


## Снять в рюкзак. layer — clothes, armor или off_hand.
func unequip(part: StringName, layer: StringName, bp: Inventory) -> bool:
	var s = off_hand if layer == &"off_hand" else (clothes if layer == &"clothes" else armor).get(part)
	if s == null:
		return false
	var free := bp.slots.find(null)
	if free == -1:
		return false
	bp.slots[free] = s
	if layer == &"off_hand":
		off_hand = null
	elif layer == &"clothes":
		clothes[part] = null
	else:
		armor[part] = null
	return true


func defense() -> float:
	var d := 0.0
	for p in armor:
		if armor[p] != null:
			d += CombatData.ARMOR[armor[p].id].def
	return d


func warmth() -> float:
	var w := 0.0
	for p in clothes:
		if clothes[p] != null:
			w += CombatData.CLOTHES[clothes[p].id].warmth
	return w


## id видимой вещи на части тела: броня поверх одежды. "" — ничего (бельё).
func visible(part: StringName) -> StringName:
	if armor.get(part) != null:
		return armor[part].id
	if clothes.get(part) != null:
		return clothes[part].id
	return &""


func has_shield() -> bool:
	return off_hand != null


## Каждая часть брони теряет 1 прочности. Возвращает id сломанных.
func wear_armor() -> Array:
	var broken := []
	for p in armor:
		var s = armor[p]
		if s == null:
			continue
		s.dur -= 1
		if s.dur <= 0:
			broken.append(s.id)
			armor[p] = null
	return broken


## Щит теряет 1 прочности. true — сломался.
func wear_shield() -> bool:
	if off_hand == null:
		return false
	off_hand.dur -= 1
	if off_hand.dur <= 0:
		off_hand = null
		return true
	return false
