extends SceneTree
## Раннер тестов без сторонних библиотек.
## Находит tests/test_*.gd, вызывает каждый метод test_*.
## Метод возвращает String: пустая строка = успех, иначе текст ошибки.
## Ошибка выполнения GDScript внутри теста (индекс за границей и т. п.) — тоже FAIL,
## даже если функция вернула "": раннер считает такие ошибки через свой Logger.

const TEST_DIR := "res://tests/"


## Считает ошибки выполнения скриптов (не ошибки движка вроде разбора JSON).
class ScriptErrorCounter extends Logger:
	var count := 0
	var mutex := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			mutex.lock()
			count += 1
			mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


var _errors := ScriptErrorCounter.new()


## Проверка самого раннера: ошибка выполнения должна быть замечена.
func _probe() -> String:
	var a := []
	var _x = a[3]
	return ""


func _initialize() -> void:
	if not FileAccess.file_exists("res://.godot/global_script_class_cache.cfg"):
		print("Нет кэша классов. Сначала: godot --headless --path . --import")
		quit(1)
		return
	OS.add_logger(_errors)
	var before := _errors.count
	_probe()
	if _errors.count == before:
		print("FAIL run_tests: раннер не видит ошибки выполнения")
		quit(1)
		return
	print("ok   run_tests: ошибки выполнения ловятся")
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
			var errs_before := _errors.count
			var err = suite.call(name)
			var ms := Time.get_ticks_msec() - t0
			if _errors.count > errs_before:
				failed += 1
				print("FAIL %s.%s: ошибка выполнения (см. SCRIPT ERROR выше)" % [file.get_basename(), name])
			elif err is String and err == "":
				passed += 1
				print("ok   %s.%s (%d ms)" % [file.get_basename(), name, ms])
			else:
				failed += 1
				print("FAIL %s.%s: %s" % [file.get_basename(), name, str(err)])
		if suite is Object and not (suite is RefCounted):
			suite.free()
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
