extends RefCounted

const DIR := "user://test_saves/"


func _path(name: String) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var p := DIR + name
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(p + suffix):
			DirAccess.remove_absolute(p + suffix)
	return p


func _world() -> WorldData:
	var w := WorldData.new(64, 40, 77)
	for x in 64:
		for y in range(20, 40):
			w.set_block(Vector2i(x, y), Blocks.Id.STONE)
	return w


func test_roundtrip_keeps_edits() -> String:
	var p := _path("roundtrip.save")
	var w := _world()
	w.set_block(Vector2i(5, 25), Blocks.Id.AIR)
	w.set_block(Vector2i(6, 19), Blocks.Id.WOOD)
	if not WorldSave.save(p, w, Vector2(12.5, 34.0)):
		return "save вернул false"
	var d := WorldSave.load_world(p)
	if d.is_empty():
		return "загрузка пустая"
	var w2: WorldData = d["world"]
	if w2.width != 64 or w2.height != 40 or w2.seed != 77:
		return "размер или код мира не те"
	if w2.cells != w.cells:
		return "клетки отличаются"
	if d["player_pos"] != Vector2(12.5, 34.0):
		return "позиция %s" % d["player_pos"]
	return ""


func test_corrupt_file_uses_backup() -> String:
	var p := _path("corrupt.save")
	var w := _world()
	WorldSave.save(p, w, Vector2(1, 1))
	w.set_block(Vector2i(0, 20), Blocks.Id.AIR)
	WorldSave.save(p, w, Vector2(2, 2))  # прошлое ушло в .bak
	# портим основной файл: обрываем посередине
	var bytes := FileAccess.get_file_as_bytes(p)
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_buffer(bytes.slice(0, bytes.size() / 2))
	f.close()
	var d := WorldSave.load_world(p)
	if d.is_empty():
		return "резервная копия не открылась"
	if d["player_pos"] != Vector2(1, 1):
		return "открылось не прошлое сохранение: %s" % d["player_pos"]
	return ""


func test_leftover_tmp_ignored() -> String:
	var p := _path("tmp.save")
	WorldSave.save(p, _world(), Vector2(3, 3))
	# запись оборвалась: остался недописанный .tmp
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	f.store_string("WBSV мусор")
	f.close()
	var d := WorldSave.load_world(p)
	if d.is_empty() or d["player_pos"] != Vector2(3, 3):
		return "не открылось целое сохранение"
	if not WorldSave.save(p, _world(), Vector2(4, 4)):
		return "save не перезаписал старый .tmp"
	if WorldSave.load_world(p)["player_pos"] != Vector2(4, 4):
		return "новое сохранение не читается"
	return ""


func test_missing_returns_empty() -> String:
	var p := _path("missing.save")
	if not WorldSave.load_world(p).is_empty():
		return "нет файла, а загрузка не пустая"
	if WorldSave.exists(p):
		return "exists для несуществующего"
	return ""


func test_newer_version_not_overwritten() -> String:
	var p := _path("newer.save")
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_buffer(WorldSave.MAGIC.to_ascii_buffer())
	f.store_32(WorldSave.VERSION + 1)
	f.store_string("данные из будущей версии")
	f.close()
	var before := FileAccess.get_file_as_bytes(p)
	if not WorldSave.load_world(p).is_empty():
		return "файл новой версии загрузился"
	if not WorldSave.is_newer(p):
		return "is_newer не видит новую версию"
	if WorldSave.save(p, _world(), Vector2.ZERO):
		return "save перезаписал файл новой версии"
	if FileAccess.get_file_as_bytes(p) != before:
		return "файл изменился"
	return ""
