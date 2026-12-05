class_name WorldData
extends RefCounted
## Клетки мира. Логика без отрисовки: один байт на клетку, строка за строкой.

var width: int
var height: int
var seed: int
var cells: PackedByteArray


func _init(p_width: int, p_height: int, p_seed: int) -> void:
	width = p_width
	height = p_height
	seed = p_seed
	cells = PackedByteArray()
	cells.resize(width * height)  # заполнено нулями = Blocks.Id.AIR


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


## За краем карты всегда BEDROCK: туда нельзя пройти и там нечего копать.
func get_block(c: Vector2i) -> int:
	if not in_bounds(c):
		return Blocks.Id.BEDROCK
	return cells[c.y * width + c.x]


func set_block(c: Vector2i, id: int) -> bool:
	if not in_bounds(c):
		return false
	cells[c.y * width + c.x] = id
	return true
