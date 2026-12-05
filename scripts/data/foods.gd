class_name Foods
extends RefCounted
## Еда: сколько сытости и здоровья даёт, греет ли (тёплые блюда пригодятся на этапе 4).

const DATA := {
	# Сырое и собранное
	&"berries": {food = 6.0, heal = 0.0, warm = false},
	&"apple": {food = 10.0, heal = 1.0, warm = false},
	&"carrot": {food = 8.0, heal = 0.0, warm = false},
	&"potato": {food = 3.0, heal = 0.0, warm = false},
	&"mushroom": {food = 4.0, heal = 0.0, warm = false},
	&"root": {food = 4.0, heal = 0.0, warm = false},
	&"pumpkin": {food = 6.0, heal = 0.0, warm = false},
	# Блюда очага
	&"baked_potato": {food = 14.0, heal = 2.0, warm = false},
	&"bread": {food = 22.0, heal = 2.0, warm = false},
	&"mushroom_soup": {food = 18.0, heal = 4.0, warm = true},
	&"veg_stew": {food = 30.0, heal = 6.0, warm = true},
	&"pumpkin_pie": {food = 40.0, heal = 5.0, warm = false},
	# Мясо (1.4)
	&"meat": {food = 5.0, heal = 0.0, warm = false},
	&"cooked_meat": {food = 20.0, heal = 3.0, warm = false},
	&"meat_stew": {food = 45.0, heal = 8.0, warm = true},
}


static func is_food(item: StringName) -> bool:
	return DATA.has(item)


static func food(item: StringName) -> float:
	return DATA.get(item, {}).get(&"food", 0.0)


static func heal(item: StringName) -> float:
	return DATA.get(item, {}).get(&"heal", 0.0)


static func warm(item: StringName) -> bool:
	return DATA.get(item, {}).get(&"warm", false)
