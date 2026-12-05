class_name CombatData
extends RefCounted
## Оружие, броня, одежда, уклонение. Только данные.

## Защита брони: урон × (1 − def / (def + ARMOR_K)).
const ARMOR_K := 25.0

## Оружие: dmg, range (клетки), cd (секунды перезарядки), kind melee/bow.
const FIST := {dmg = 2.0, range = 1.2, cd = 0.5, kind = &"melee"}
const WEAPONS := {
	&"wood_sword": {dmg = 6.0, range = 1.8, cd = 0.5, kind = &"melee"},
	&"stone_sword": {dmg = 9.0, range = 1.8, cd = 0.5, kind = &"melee"},
	&"iron_sword": {dmg = 13.0, range = 1.8, cd = 0.5, kind = &"melee"},
	&"wood_spear": {dmg = 5.0, range = 2.8, cd = 0.8, kind = &"melee"},
	&"stone_spear": {dmg = 8.0, range = 2.8, cd = 0.8, kind = &"melee"},
	&"iron_spear": {dmg = 12.0, range = 2.8, cd = 0.8, kind = &"melee"},
	&"bow": {dmg = 7.0, range = 0.0, cd = 0.9, kind = &"bow", ammo = &"arrow", arrow_speed = 20.0},
}
## Ближний удар достаёт цель, если её центр не дальше этого по высоте (клетки).
const MELEE_HEIGHT := 1.5
## Гравитация стрелы (клеток/с²) и сколько она летит максимум.
const ARROW_GRAVITY := 9.0
const ARROW_LIFETIME := 3.0

## Щиты (носятся во второй руке).
const SHIELDS := [&"wood_shield"]
## Щит во второй руке: доля урона спереди, которая проходит.
const SHIELD_PASS := 0.5

## Уклонение: рывок (клетки), неуязвимость и перезарядка (секунды).
const DODGE_DISTANCE := 2.0
const DODGE_IFRAMES := 0.35
const DODGE_COOLDOWN := 1.2

## Части тела и два слоя: одежда (тепло) и броня (защита).
const PARTS := [&"head", &"body", &"legs", &"feet"]
## Одежда: part, warmth. Броня: part, def.
const CLOTHES := {
	&"tshirt": {part = &"body", warmth = 5.0},
	&"pants": {part = &"legs", warmth = 5.0},
	&"linen_shirt": {part = &"body", warmth = 10.0},
	&"linen_pants": {part = &"legs", warmth = 10.0},
	&"fur_coat": {part = &"body", warmth = 40.0},
	&"fur_hat": {part = &"head", warmth = 15.0},
}
const ARMOR := {
	&"leather_helmet": {part = &"head", def = 2.0},
	&"leather_chest": {part = &"body", def = 4.0},
	&"leather_legs": {part = &"legs", def = 3.0},
	&"leather_boots": {part = &"feet", def = 1.0},
	&"iron_helmet": {part = &"head", def = 4.0},
	&"iron_chestplate": {part = &"body", def = 8.0},
	&"iron_leggings": {part = &"legs", def = 6.0},
	&"iron_boots": {part = &"feet", def = 3.0},
}
## На старте надето.
const START_CLOTHES := [&"tshirt", &"pants"]
