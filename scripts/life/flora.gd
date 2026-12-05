class_name Flora
extends RefCounted
## Дикие растения нового мира: кусты и овощи на траве, грибы в пещерах.
## Повторяется по коду мира. Блоки мира не меняет.

const SALT := 0x5EED_F10A


static func populate(w: WorldData, farm: Farm, world_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed ^ SALT
	var mid := w.width / 2
	for x in w.width:
		if absi(x - mid) <= Plants.WILD_SKIP_HALF:
			continue
		var y := WorldGenerator.surface_y(w, x)
		var c := Vector2i(x, y - 1)
		if w.get_block(Vector2i(x, y)) != Blocks.Id.GRASS or w.get_block(c) != Blocks.Id.AIR:
			continue
		for type in Plants.WILD_SURFACE:
			if rng.randf() < Plants.WILD_SURFACE[type]:
				_wild(farm, c, type)
				break
	for y in range(Plants.WILD_CAVE_MIN_Y, w.height - 1):
		for x in w.width:
			var c := Vector2i(x, y)
			if w.get_block(c) != Blocks.Id.AIR:
				continue
			var below := w.get_block(c + Vector2i.DOWN)
			if below != Blocks.Id.STONE and below != Blocks.Id.DIRT:
				continue
			for type in Plants.WILD_CAVE:
				if rng.randf() < Plants.WILD_CAVE[type]:
					_wild(farm, c, type)
					break


static func _wild(farm: Farm, c: Vector2i, type: StringName) -> void:
	farm.restore(c, {type = type, growth = Plants.get_data(type).hours, water = 0.0, fert = false, wild = true, grown = false})
