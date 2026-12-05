extends SceneTree
## Сохраняет карту мира картинкой, 1 пиксель = 1 блок.
## godot --headless --path . -s tools/preview_world.gd -- <seed> <файл.png>

const COLORS := {
	Blocks.Id.AIR: Color(0.55, 0.75, 0.95),
	Blocks.Id.GRASS: Color(0.3, 0.7, 0.25),
	Blocks.Id.DIRT: Color(0.5, 0.33, 0.2),
	Blocks.Id.STONE: Color(0.45, 0.45, 0.48),
	Blocks.Id.COAL: Color(0.02, 0.02, 0.02),
	Blocks.Id.IRON: Color(0.85, 0.6, 0.45),
	Blocks.Id.WOOD: Color(0.4, 0.25, 0.1),
	Blocks.Id.LEAVES: Color(0.15, 0.45, 0.15),
	Blocks.Id.BEDROCK: Color(0.15, 0.1, 0.2),
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seed := int(args[0]) if args.size() > 0 else 12345
	var path: String = args[1] if args.size() > 1 else "world_%d.png" % seed
	var w := WorldGenerator.generate(seed)
	var img := Image.create(w.width, w.height, false, Image.FORMAT_RGB8)
	for y in w.height:
		for x in w.width:
			var c: Color = COLORS[w.cells[y * w.width + x]]
			if y >= WorldGenerator.CAVE_FROM and w.cells[y * w.width + x] == Blocks.Id.AIR:
				c = Color(0.32, 0.24, 0.2)
			img.set_pixel(x, y, c)
	img.save_png(path)
	print("saved ", path)
	quit()
