extends SceneTree
## Запускает игру, ждёт и сохраняет снимок экрана. Нужен дисплей (на сервере xvfb-run).
## godot --path . --rendering-method gl_compatibility -s tools/screenshot.gd -- out.png [секунды] [клавиша-вправо-секунд]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var path: String = args[0] if args.size() > 0 else "shot.png"
	var secs := float(args[1]) if args.size() > 1 else 3.0
	var walk := float(args[2]) if args.size() > 2 else 0.0
	change_scene_to_file("res://scenes/main.tscn")
	await create_timer(0.5).timeout
	if walk > 0.0:
		Input.action_press("ui_right")
		await create_timer(walk).timeout
		Input.action_release("ui_right")
	await create_timer(secs).timeout
	var main := current_scene
	if main.get("player") != null:
		var p: Player = main.player
		print("player pos=%s on_floor=%s cell=%s" % [p.position, p.is_on_floor(), p.cell_rect()])
	root.get_texture().get_image().save_png(path)
	quit()
