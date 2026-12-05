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
