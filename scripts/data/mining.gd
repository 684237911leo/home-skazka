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
	Blocks.Id.FARMLAND: {tier = 0, tool = &"", drop = &"dirt"},
}

## Случайная дополнительная добыча: [предмет, шанс]. Шанс умножается на seed_mult навыка.
const EXTRA := {
	Blocks.Id.GRASS: [[&"wheat_seeds", 0.08], [&"flax_seeds", 0.04], [&"root", 0.05]],
	Blocks.Id.LEAVES: [[&"oak_sapling", 0.06], [&"pine_sapling", 0.03], [&"apple_sapling", 0.02]],
}

## Опыт за выкопанный блок (SkillsData.XP).
const XP := {
	Blocks.Id.WOOD: &"dig_wood",
	Blocks.Id.STONE: &"dig_stone",
	Blocks.Id.COAL: &"dig_ore",
	Blocks.Id.IRON: &"dig_ore",
}

## Руды: на них действует шанс двойной добычи.
const ORES := [Blocks.Id.COAL, Blocks.Id.IRON]


static func extra(block: int) -> Array:
	return EXTRA.get(block, [])


static func xp_action(block: int) -> StringName:
	return XP.get(block, &"")


static func is_ore(block: int) -> bool:
	return block in ORES


static func required_tier(block: int) -> int:
	return DATA.get(block, {}).get(&"tier", -1)


static func drop(block: int) -> StringName:
	return DATA.get(block, {}).get(&"drop", &"")


static func best_tool(block: int) -> StringName:
	return DATA.get(block, {}).get(&"tool", &"")
