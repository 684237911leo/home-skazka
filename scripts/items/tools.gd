class_name Tools
extends RefCounted
## Копание инструментами, износ и починка. Только логика.

## Доля материала рецепта, которая уходит на починку с нуля до полной прочности.
const REPAIR_SHARE := Balance.REPAIR_SHARE
## Эти входы рецепта при починке не нужны.
const REPAIR_SKIP := Balance.REPAIR_SKIP


static func _tool_ok(block: int, stack: Variant) -> bool:
	if stack == null:
		return false
	var best := Mining.best_tool(block)
	return best != &"" and Items.tool_type(stack.id) == best


## Секунды на блок этим предметом (null — руками). -1 — так не выкопать.
## skills ускоряет рубку (топорные блоки) и копание (кирочные блоки).
static func dig_time(block: int, stack: Variant, skills: Skills = null) -> float:
	var need := Mining.required_tier(block)
	var base := Blocks.dig_time(block)
	if need < 0 or base < 0.0:
		return -1.0
	var matching := _tool_ok(block, stack)
	var tier := Items.tool_tier(stack.id) if matching else 0
	if tier < need:
		return -1.0
	var t := base / (Items.tool_power(stack.id) if matching else 1.0)
	if skills != null:
		match Mining.best_tool(block):
			&"axe":
				t /= skills.stat(&"chop_speed")
			&"pickaxe":
				t /= skills.stat(&"mine_speed")
	return t


## Выкапывает блок предметом из слота (slot -1 — руками): добыча в рюкзак,
## износ подходящего инструмента. Мир не меняет — это делает WorldEdit.
## skills и rng (необязательны): опыт, доп. добыча, двойная руда, шанс не износить.
## {ok, drop, extra, broke}. ok=false — копать нельзя или добыча не влезла.
static func dig(backpack: Inventory, slot: int, block: int, skills: Skills = null, rng: RandomNumberGenerator = null) -> Dictionary:
	var res := {ok = false, drop = &"", extra = [], broke = false}
	if slot >= backpack.size():
		return res
	var stack = backpack.get_slot(slot)
	if dig_time(block, stack) < 0.0:
		return res
	var drop := Mining.drop(block)
	if drop != &"" and not backpack.can_add(drop, 1):
		return res
	if _tool_ok(block, stack) and not (skills != null and skills.roll(&"wear_save_chance", rng)):
		stack.dur -= 1
		if stack.dur <= 0:
			backpack.slots[slot] = null
			res.broke = true
	if drop != &"":
		backpack.add(drop, 1)
		if Mining.is_ore(block) and skills != null and skills.roll(&"double_ore_chance", rng):
			if backpack.add(drop, 1) == 0:
				res.extra.append(drop)
	if rng != null:
		var mult := skills.stat(&"seed_mult") if skills != null else 1.0
		for e in Mining.extra(block):
			if rng.randf() < e[1] * mult and backpack.add(e[0], 1) == 0:
				res.extra.append(e[0])
	if skills != null:
		skills.act(Mining.xp_action(block))
	res.ok = true
	res.drop = drop
	return res


## Износ оружия или брони (для боя в 1.4). true — вещь сломалась.
static func wear(inv: Inventory, slot: int, amount: int = 1) -> bool:
	var s = inv.get_slot(slot)
	if s == null or s.dur < 0:
		return false
	s.dur -= amount
	if s.dur <= 0:
		inv.slots[slot] = null
		return true
	return false


## Что нужно для починки до полной прочности. {} — чинить нечего или нельзя.
static func repair_cost(stack: Variant) -> Dictionary:
	if stack == null or stack.dur < 0:
		return {}
	var max_dur := Items.max_durability(stack.id)
	var missing: int = max_dur - stack.dur
	var r := Recipes.making(stack.id)
	if missing <= 0 or r.is_empty():
		return {}
	var cost := {}
	for item in r.inputs:
		if item in REPAIR_SKIP:
			continue
		var n := ceili(r.inputs[item] * REPAIR_SHARE * missing / float(max_dur))
		cost[item] = maxi(n, 1)
	return cost


## Чинит вещь в слоте рюкзака на станке, который её делает.
static func repair(backpack: Inventory, slot: int, objects: WorldObjects, station_id: int) -> bool:
	var stack = backpack.get_slot(slot)
	var cost := repair_cost(stack)
	if cost.is_empty():
		return false
	if not Crafting.station_ok(Recipes.making(stack.id), objects, station_id):
		return false
	var srcs := Crafting.sources(backpack, objects, station_id)
	if not Crafting.has_all(cost, srcs):
		return false
	Crafting.take_all(cost, srcs)
	stack.dur = Items.max_durability(stack.id)
	return true
