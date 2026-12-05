extends SceneTree
## Раннер тестов без сторонних библиотек.
## Находит tests/test_*.gd, вызывает каждый метод test_*.
## Метод возвращает String: пустая строка = успех, иначе текст ошибки.

const TEST_DIR := "res://tests/"


func _initialize() -> void:
	if not FileAccess.file_exists("res://.godot/global_script_class_cache.cfg"):
		print("Нет кэша классов. Сначала: godot --headless --path . --import")
		quit(1)
		return
	var passed := 0
	var failed := 0
	var files := DirAccess.get_files_at(TEST_DIR)
	files.sort()
	for file in files:
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script: GDScript = load(TEST_DIR + file)
		if script == null or not script.can_instantiate():
			print("FAIL %s: не загрузился" % file)
			failed += 1
			continue
		var suite = script.new()
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var t0 := Time.get_ticks_msec()
			var err = suite.call(name)
			var ms := Time.get_ticks_msec() - t0
			if err is String and err == "":
				passed += 1
				print("ok   %s.%s (%d ms)" % [file.get_basename(), name, ms])
			else:
				failed += 1
				print("FAIL %s.%s: %s" % [file.get_basename(), name, str(err)])
		if suite is Object and not (suite is RefCounted):
			suite.free()
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
