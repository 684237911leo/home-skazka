extends RefCounted


func test_start_clothes() -> String:
	var e := Equipment.new()
	if e.visible(&"body") != &"tshirt" or e.visible(&"legs") != &"pants":
		return "на старте не футболка и штаны"
	if e.visible(&"head") != &"" or e.defense() != 0.0:
		return "лишнее на старте"
	if e.warmth() <= 0.0:
		return "одежда не греет"
	return ""


func test_two_layers_visible_top() -> String:
	var e := Equipment.new()
	var bp := Inventory.new(4)
	bp.add(&"iron_chestplate")
	if not e.equip(bp, 0):
		return "броня не надета"
	if e.visible(&"body") != &"iron_chestplate":
		return "сверху не броня"
	if e.clothes[&"body"] == null or e.warmth() <= 0.0:
		return "футболка пропала под бронёй"
	return ""


func test_equip_swaps() -> String:
	var e := Equipment.new()
	var bp := Inventory.new(4)
	bp.add(&"fur_coat")
	e.equip(bp, 0)
	if e.clothes[&"body"].id != &"fur_coat" or bp.slots[0].id != &"tshirt":
		return "шуба не заменила футболку"
	if e.equip(bp, 3):
		return "надели пустоту"
	bp.add(&"stone")
	if e.equip(bp, 1):
		return "надели камень"
	return ""


func test_unequip_needs_room() -> String:
	var e := Equipment.new()
	var bp := Inventory.new(1)
	bp.add(&"dirt", 5)
	if e.unequip(&"body", &"clothes", bp):
		return "сняли без места"
	bp = Inventory.new(1)
	if not e.unequip(&"body", &"clothes", bp) or e.visible(&"body") != &"":
		return "не сняли"
	return ""


func test_armor_reduces() -> String:
	var e := Equipment.new()
	var bp := Inventory.new(8)
	for id in [&"iron_helmet", &"iron_chestplate", &"iron_leggings", &"iron_boots"]:
		bp.add(id)
	for i in 4:
		e.equip(bp, i)
	if e.defense() != 21.0:
		return "защита %f" % e.defense()
	var v := Vitals.new()
	var hc := HeroCombat.new()
	var got := hc.take_hit(10.0, 1, -1, v, e)
	if not got < 6.0 or not got > 0.0:
		return "урон в железе %f" % got
	return ""


func test_armor_wears() -> String:
	var e := Equipment.new()
	var bp := Inventory.new(2)
	bp.add(&"leather_boots", 1, 1)
	e.equip(bp, 0)
	var broken := e.wear_armor()
	if broken != [&"leather_boots"] or e.armor[&"feet"] != null:
		return "сапоги не сломались"
	return ""


func test_all_wearables_are_items() -> String:
	for id in CombatData.CLOTHES.keys() + CombatData.ARMOR.keys() + CombatData.WEAPONS.keys() + CombatData.SHIELDS:
		if not Items.exists(id) or Items.max_durability(id) <= 0:
			return "%s не предмет или без прочности" % id
	for id in CombatData.CLOTHES.keys() + CombatData.ARMOR.keys():
		if not Equipment.part_of(id) in CombatData.PARTS:
			return "%s без части тела" % id
	return ""
