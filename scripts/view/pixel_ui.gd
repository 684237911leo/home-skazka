class_name PixelUI
extends RefCounted
## Пиксельный интерфейс: рамки, круглые кнопки и значки рисуются кодом попиксельно
## и увеличиваются без сглаживания (фильтр nearest), как в референсе.

const SCALE := 4
const OUTLINE := Color("1a1220")

## Рамки: [заливка, светлая фаска, тёмная фаска, обводка-кайма]
const WOOD := [Color("6e4222"), Color("b07a44"), Color("3e2210"), Color("8a5a30")]
const SLATE := [Color("23203a"), Color("4c4870"), Color("120f22"), Color("33304e")]
const GOLD := [Color("23203a"), Color("ffe08a"), Color("b07a20"), Color("f2c24a")]
const GREEN := [Color("2f7a3a"), Color("7ed06a"), Color("1a4a24"), Color("4aa04e")]
const RED := [Color("8a2a2a"), Color("e07060"), Color("4a1414"), Color("b04040")]

static var _cache := {}


## Рамка 12×12 с фасками; увеличенная в SCALE раз для StyleBoxTexture.
static func frame_image(pal: Array) -> Image:
	var n := 12
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var edge := x == 0 or y == 0 or x == n - 1 or y == n - 1
			var c: Color = pal[0]
			if edge:
				c = OUTLINE
			elif x == 1 or y == 1:
				c = pal[1]
			elif x == n - 2 or y == n - 2:
				c = pal[2]
			elif x == 2 or y == 2 or x == n - 3 or y == n - 3:
				c = pal[3]
			img.set_pixel(x, y, c)
	# скруглённые углы
	for p in [Vector2i(0, 0), Vector2i(n - 1, 0), Vector2i(0, n - 1), Vector2i(n - 1, n - 1)]:
		img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
	for p in [Vector2i(1, 1), Vector2i(n - 2, 1), Vector2i(1, n - 2), Vector2i(n - 2, n - 2)]:
		img.set_pixel(p.x, p.y, OUTLINE)
	return _scaled(img)


static func frame_style(pal: Array) -> StyleBoxTexture:
	var key := "frame" + str(pal)
	if not _cache.has(key):
		var sb := StyleBoxTexture.new()
		sb.texture = ImageTexture.create_from_image(frame_image(pal))
		sb.set_texture_margin_all(3 * SCALE)
		sb.set_content_margin_all(4 * SCALE)
		_cache[key] = sb
	return _cache[key]


## Круглая кнопка диаметром d пикселей (до увеличения).
static func circle_texture(pal: Array, d: int) -> ImageTexture:
	var key := "circle%d%s" % [d, str(pal)]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(d / 2.0, d / 2.0)
	var r := d / 2.0
	for y in d:
		for x in d:
			var p := Vector2(x + 0.5, y + 0.5)
			var dist := p.distance_to(c)
			if dist > r:
				continue
			var col: Color = pal[0]
			var dir := (p - c) / maxf(dist, 0.01)
			if dist > r - 1.0:
				col = OUTLINE
			elif dist > r - 2.0:
				col = pal[1] if dir.dot(Vector2(-1, -1).normalized()) > 0.0 else pal[2]
			elif dist > r - 3.0:
				col = pal[3]
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(_scaled(img))
	_cache[key] = tex
	return tex


## Кольцо джойстика: полупрозрачное, с пиксельной каймой.
static func ring_texture(d: int) -> ImageTexture:
	var key := "ring%d" % d
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(d / 2.0, d / 2.0)
	var r := d / 2.0
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if dist > r:
				continue
			var col := Color(0.08, 0.06, 0.14, 0.35)
			if dist > r - 1.0:
				col = Color(OUTLINE, 0.8)
			elif dist > r - 2.0:
				col = Color(1, 0.95, 0.85, 0.55)
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(_scaled(img))
	_cache[key] = tex
	return tex


## Значки 12×12 по символьным картам.
const ICONS := {
	"pick": [
		"...aaaaa....",
		"..abbbbba...",
		".abccccdba..",
		"abca...adba.",
		"aba.....aba.",
		"aa...ee..aa.",
		".....ee.....",
		"....ee......",
		"...ee.......",
		"..ee........",
		".ee.........",
		".e..........",
	],
	"brick": [
		"............",
		".aaaaaaaaaa.",
		".affgfffgfa.",
		".agggagggga.",
		".aaaaaaaaaa.",
		".afgfffgffa.",
		".aggaggggga.",
		".aaaaaaaaaa.",
		"......hh....",
		".....hhhh...",
		"......hh....",
		"............",
	],
	"up": [
		".....aa.....",
		"....awwa....",
		"...awwwwa...",
		"..awwwwwwa..",
		".awwwwwwwwa.",
		"aaaawwwwaaaa",
		"...awwwwa...",
		"...awwwwa...",
		"...awwwwa...",
		"...awwwwa...",
		"...aaaaaa...",
		"............",
	],
}
const ICON_COLORS := {
	"a": Color("1a1220"), "b": Color("c8ccd8"), "c": Color("8a90a8"), "d": Color("5a6078"),
	"e": Color("a06a3a"), "f": Color("c86a44"), "g": Color("8e4428"), "h": Color("ffe08a"),
	"w": Color("ffffff"),
}


static func icon_texture(name: String) -> ImageTexture:
	var key := "icon" + name
	if _cache.has(key):
		return _cache[key]
	var rows: Array = ICONS[name]
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != ".":
				img.set_pixel(x, y, ICON_COLORS[row[x]])
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _scaled(img: Image) -> Image:
	var out := img.duplicate() as Image
	out.resize(img.get_width() * SCALE, img.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	return out


# --- пиксельный шрифт ----------------------------------------------------------

## Размер шрифта в пикселях до увеличения. Нужный размер кратен ему:
## FONT_PX * 2, * 3… — тогда буквы увеличиваются целыми пикселями без размытия.
const FONT_PX := 10
const FONT_FILL := Color("fff8e8")
const FONT_FILL_LOW := Color("e2d2b4")


## Пиксельный шрифт с тёмной обводкой и тенью снизу. Буквы берутся из встроенного
## шрифта, растеризуются без сглаживания на FONT_PX и запекаются в картинку.
static func font() -> FontFile:
	if _cache.has("font"):
		return _cache["font"]
	var src := (ThemeDB.fallback_font as FontFile).duplicate(true) as FontFile
	src.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	src.hinting = TextServer.HINTING_NORMAL
	src.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	src.clear_cache()
	var sz := Vector2i(FONT_PX, 0)
	var codes: Array[int] = []
	for c in range(0x21, 0x7F):
		codes.append(c)
	for c in range(0x410, 0x450):
		codes.append(c)
	codes.append_array([0x401, 0x451, 0x2026, 0x2014])
	for c in codes:
		src.render_range(0, sz, c, c)
	var textures := {}
	var atlas := Image.create(512, 256, false, Image.FORMAT_RGBA8)
	var nf := FontFile.new()
	nf.fixed_size = FONT_PX
	nf.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	nf.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	var asc := src.get_cache_ascent(0, FONT_PX)
	var desc := src.get_cache_descent(0, FONT_PX)
	nf.set_cache_ascent(0, FONT_PX, asc + 1)
	nf.set_cache_descent(0, FONT_PX, desc + 2)
	var pen := Vector2i(1, 1)
	var row_h := 0
	for c in codes:
		var g := src.get_glyph_index(FONT_PX, c, 0)
		var uv := src.get_glyph_uv_rect(0, sz, g)
		var off := src.get_glyph_offset(0, sz, g)
		var adv := src.get_glyph_advance(0, FONT_PX, g)
		var ti := src.get_glyph_texture_idx(0, sz, g)
		if not textures.has(ti):
			var t := src.get_texture_image(0, sz, ti)
			t.convert(Image.FORMAT_RGBA8)
			textures[ti] = t
		var tex: Image = textures[ti]
		var w := int(uv.size.x)
		var h := int(uv.size.y)
		var gw := w + 2
		var gh := h + 3
		if pen.x + gw >= atlas.get_width():
			pen = Vector2i(1, pen.y + row_h + 1)
			row_h = 0
		# маска буквы
		var mask := {}
		for y in h:
			for x in w:
				if tex.get_pixel(int(uv.position.x) + x, int(uv.position.y) + y).a > 0.5:
					mask[Vector2i(x, y)] = true
		# обводка и тень (на 1 px ниже)
		for q: Vector2i in mask:
			for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0),
					Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 2), Vector2i(0, 2), Vector2i(1, 2)]:
				var p: Vector2i = pen + q + Vector2i(1, 1) + d
				atlas.set_pixel(p.x, p.y, OUTLINE)
		for q: Vector2i in mask:
			var p: Vector2i = pen + q + Vector2i(1, 1)
			atlas.set_pixel(p.x, p.y, FONT_FILL if q.y < h - 2 else FONT_FILL_LOW)
		nf.set_glyph_advance(0, FONT_PX, c, Vector2(adv.x + 1, 0))
		nf.set_glyph_offset(0, sz, c, off - Vector2(1, 1))
		nf.set_glyph_size(0, sz, c, Vector2(gw, gh))
		nf.set_glyph_uv_rect(0, sz, c, Rect2(pen, Vector2(gw, gh)))
		nf.set_glyph_texture_idx(0, sz, c, 0)
		pen.x += gw + 1
		row_h = maxi(row_h, gh)
	# пробел
	var sp := src.get_glyph_index(FONT_PX, 0x20, 0)
	nf.set_glyph_advance(0, FONT_PX, 0x20, Vector2(src.get_glyph_advance(0, FONT_PX, sp).x + 1, 0))
	nf.set_texture_image(0, sz, 0, atlas)
	_cache["font"] = nf
	return nf
