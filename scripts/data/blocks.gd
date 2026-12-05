class_name Blocks
extends RefCounted
## Типы блоков и их свойства. Только данные, без отрисовки.

## Новые блоки только в конец: номера записаны в сохранениях.
enum Id { AIR, GRASS, DIRT, STONE, COAL, IRON, WOOD, LEAVES, BEDROCK, PLANKS, FARMLAND }

## Время копания в секундах. Отрицательное = не копается.
const DIG_TIME := {
	Id.AIR: 0.0,
	Id.GRASS: 0.4,
	Id.DIRT: 0.4,
	Id.STONE: 1.2,
	Id.COAL: 1.5,
	Id.IRON: 2.0,
	Id.WOOD: 0.8,
	Id.LEAVES: 0.2,
	Id.BEDROCK: -1.0,
	Id.PLANKS: 0.6,
	Id.FARMLAND: 0.4,
}


## Твёрдый блок: персонаж на нём стоит и сквозь него не проходит.
static func is_solid(id: int) -> bool:
	return id != Id.AIR and id != Id.WOOD and id != Id.LEAVES


static func dig_time(id: int) -> float:
	return DIG_TIME.get(id, -1.0)
