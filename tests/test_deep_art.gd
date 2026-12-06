extends RefCounted
## Графика глубин и жидкостей: файлы на месте, размеры, альфа блоков без полупрозрачности,
## описание liquids.json, бесшовная волна по x и непрозрачная лава.

const DEEP := "res://assets/sprites/blocks/deep/"
const LIQ := "res://assets/sprites/liquids/"


func _img(path: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(path))


func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func test_block_atlases_size_and_binary_alpha() -> String:
	for n in ["deepstone", "bedrock", "cooled_lava", "cave_wall_deep"]:
		var im := _img(DEEP + n + ".png")
		if im == null:
			return "нет " + n
		if im.get_size() != Vector2i(1024, 752):
			return "%s: размер %s" % [n, im.get_size()]
		for i in range(4000):
			var x := (i * 7919) % 1024
			var y := (i * 104729) % 752
			var a := im.get_pixel(x, y).a8
			if a != 0 and a != 255:
				return "%s: полупрозрачный пиксель %d,%d" % [n, x, y]
	return ""


func test_wall_and_full_tiles_opaque() -> String:
	# строка 46 = маска 255 (все соседи твёрдые): тайл целиком непрозрачен
	for n in ["deepstone", "bedrock", "cooled_lava", "cave_wall_deep"]:
		var im := _img(DEEP + n + ".png")
		for c in range(64):
			for k in range(16):
				var p := Vector2i(c * 16 + (k * 5) % 16, 46 * 16 + (k * 3) % 16)
				if im.get_pixelv(p).a8 != 255:
					return "%s: дыра в сплошном тайле %s" % [n, p]
	return ""


func test_crystal_ore_and_glow() -> String:
	var ov := _img(DEEP + "crystal_ore.png")
	var gl := _img(DEEP + "crystal_glow.png")
	if ov == null or gl == null:
		return "нет кристаллов"
	if ov.get_size() != Vector2i(48, 16) or gl.get_size() != Vector2i(96, 32):
		return "размеры кристаллов %s %s" % [ov.get_size(), gl.get_size()]
	for v in range(3):
		var solid := 0
		var soft := 0
		for y in range(16):
			for x in range(16):
				if ov.get_pixel(v * 16 + x, y).a8 == 255:
					solid += 1
		for y in range(32):
			for x in range(32):
				var a := gl.get_pixel(v * 32 + x, y).a8
				if a > 0 and a < 255:
					soft += 1
		if solid < 40:
			return "вариант %d: кристаллов мало (%d px)" % [v, solid]
		if soft < 60:
			return "вариант %d: нет ореола" % v
	return ""


func test_liquids_json() -> String:
	var j = _json(LIQ + "liquids.json")
	if j == null:
		return "liquids.json не читается"
	if int(j["levels"]) != 8:
		return "уровней не 8"
	for k in ["water", "lava"]:
		var d = j["liquids"][k]
		if int(d["frames"]) != 8 or int(d["fall_frames"]) != 4 or float(d["fps"]) <= 0.0:
			return k + ": кадры/fps"
	if j["liquids"]["lava"]["light"] == null:
		return "у лавы нет света"
	var deep = _json(DEEP + "deep.json")
	if deep == null or deep["lookup"].size() != 256:
		return "deep.json"
	return ""


func _top(im: Image, col: int, row: int, x: int) -> int:
	for y in range(16):
		if im.get_pixel(col * 16 + x, row * 16 + y).a8 > 0:
			return y
	return 16


func test_liquid_sheets_levels_and_seamless_wave() -> String:
	for k in ["water", "lava"]:
		var im := _img(LIQ + k + ".png")
		if im == null or im.get_size() != Vector2i(576, 128):
			return k + ": размер листа"
		var fall := _img(LIQ + k + "_fall.png")
		if fall == null or fall.get_size() != Vector2i(64, 16):
			return k + ": струя"
		for f in range(8):
			for lv in range(1, 9):
				var expect := 16 - lv * 2
				for xm in range(4):
					var col := (lv - 1) * 4 + xm
					var t := _top(im, col, f, 6)  # x=6: там нет пузырей лавы
					if abs(t - expect) > 2:
						return "%s ур.%d кадр %d: верх %d, ждали %d" % [k, lv, f, t, expect]
					# стык с соседней клеткой (по периоду 4): разница высоты не больше 1 px
					var nb := (lv - 1) * 4 + (xm + 1) % 4
					if abs(_top(im, col, f, 15) - _top(im, nb, f, 0)) > 1:
						return "%s ур.%d кадр %d: шов волны между %d и %d" % [k, lv, f, xm, (xm + 1) % 4]
				# низ клетки всегда заполнен — жидкость лежит на дне без щели
				if im.get_pixel(((lv - 1) * 4) * 16 + 5, f * 16 + 15).a8 == 0:
					return "%s ур.%d: щель у дна" % [k, lv]
			for xm in range(4):
				for y in range(16):
					var a := im.get_pixel((32 + xm) * 16 + 3, f * 16 + y).a8
					if a == 0:
						return "%s: дыра в теле" % k
					if k == "lava" and a != 255:
						return "лава полупрозрачна"
	return ""
