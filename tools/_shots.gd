extends SceneTree
## Снимки: меню, поверхность, дерево, пещера, персонаж крупно.
func _initialize() -> void:
	for f in ["user://home.save", "user://home.save.bak"]:
		if FileAccess.file_exists(f): DirAccess.remove_absolute(f)
	change_scene_to_file("res://scenes/main.tscn")
	await create_timer(0.8).timeout
	root.get_texture().get_image().save_png("/tmp/s_menu.png")
	var m = current_scene
	m._code_edit.text = "12345"
	m._new_world_pressed()
	await create_timer(0.3).timeout
	m.view.flush_trees()
	await create_timer(1.2).timeout
	root.get_texture().get_image().save_png("/tmp/s_surface.png")
	Input.action_press("ui_right")
	await create_timer(0.35).timeout
	print("run: vx=", m.player.velocity.x, " anim=", m.player._sprite.animation)
	root.get_texture().get_image().save_png("/tmp/s_run.png")
	m.player.jump()
	await create_timer(0.12).timeout
	root.get_texture().get_image().save_png("/tmp/s_jump.png")
	Input.action_release("ui_right")
	await create_timer(1.0).timeout
	var w: WorldData = m.world
	var tx := -1
	for x in range(720, 1000):
		var sy := WorldGenerator.surface_y(w, x)
		if w.get_block(Vector2i(x, sy - 1)) == Blocks.Id.WOOD:
			tx = x
			break
	if tx > 0:
		var y := WorldGenerator.surface_y(w, tx + 2)
		m.player.position = Vector2((tx + 2) * 16 + 8, y * 16 - 20)
		m.view.update_view(m.player.position, Vector2(1280,720)/3.0)
		m.view.flush_trees()
		await create_timer(1.0).timeout
		root.get_texture().get_image().save_png("/tmp/s_tree.png")
	var found := false
	for y in range(160, 200):
		for x in range(700, 900):
			if w.get_block(Vector2i(x, y)) == 0 and w.get_block(Vector2i(x, y - 1)) == 0 and w.get_block(Vector2i(x, y - 2)) == 0 \
					and w.get_block(Vector2i(x, y + 1)) != 0 and w.get_block(Vector2i(x, y - 3)) != 0 \
					and w.get_block(Vector2i(x - 1, y + 1)) != 0 and w.get_block(Vector2i(x + 1, y + 1)) != 0:
				m.player.position = Vector2(x * 16 + 8, y * 16 - 6)
				found = true
				break
		if found:
			break
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png("/tmp/s_cave.png")
	m.player.working = true
	await create_timer(0.2).timeout
	root.get_texture().get_image().save_png("/tmp/s_mine.png")
	quit()
