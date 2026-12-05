class_name Mining
extends RefCounted
## Что нужно, чтобы выкопать блок, и что из него выпадает. Только данные.

## tier: уровень кирки/топора (0 = руками, -1 = нельзя); tool: какой инструмент
## ускоряет; drop: предмет ("" = ничего).
const DATA := {
	Blocks.Id.GRASS: {tier = 0, tool = &"", drop = &"dirt"},
	Blocks.Id.DIRT: {tier = 0, tool = &"", drop = &"dirt"},
	Blocks.Id.STONE: {tier = 1, tool = &"pickaxe", drop = &"stone"},
	Blocks.Id.COAL: {tier = 1, tool = &"pickaxe", drop = &"coal"},
	Blocks.Id.IRON: {tier = 2, tool = &"pickaxe", drop = &"iron_ore"},
	Blocks.Id.WOOD: {tier = 0, tool = &"axe", drop = &"log"},
	Blocks.Id.LEAVES: {tier = 0, tool = &"", drop = &""},
	Blocks.Id.PLANKS: {tier = 0, tool = &"axe", drop = &"planks"},
}


static func required_tier(block: int) -> int:
	return DATA.get(block, {}).get(&"tier", -1)


static func drop(block: int) -> StringName:
	return DATA.get(block, {}).get(&"drop", &"")


static func best_tool(block: int) -> StringName:
	return DATA.get(block, {}).get(&"tool", &"")
