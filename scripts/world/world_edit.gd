class_name WorldEdit
extends RefCounted
## Правка мира персонажем: копание и стройка. Без отрисовки.

## Дальше стольких клеток от тела персонажа рука не достаёт.
const REACH := 4


static func can_reach(player: Rect2i, c: Vector2i) -> bool:
	var dx := maxi(maxi(player.position.x - c.x, c.x - (player.end.x - 1)), 0)
	var dy := maxi(maxi(player.position.y - c.y, c.y - (player.end.y - 1)), 0)
	return maxi(dx, dy) <= REACH


## Убирает блок. Возвращает id добытого или AIR, если ничего не вышло.
static func dig(w: WorldData, player: Rect2i, c: Vector2i) -> int:
	if not w.in_bounds(c) or not can_reach(player, c):
		return Blocks.Id.AIR
	var id := w.get_block(c)
	if id == Blocks.Id.AIR or Blocks.dig_time(id) < 0.0:
		return Blocks.Id.AIR
	w.set_block(c, Blocks.Id.AIR)
	return id


static func place(w: WorldData, player: Rect2i, c: Vector2i, id: int) -> bool:
	if id == Blocks.Id.AIR or not w.in_bounds(c) or not can_reach(player, c):
		return false
	if w.get_block(c) != Blocks.Id.AIR or player.has_point(c):
		return false
	return w.set_block(c, id)
