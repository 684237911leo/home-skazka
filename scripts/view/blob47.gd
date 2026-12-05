extends RefCounted
## Автотайл 47-blob, как в tools/art/blocks_common.py (атласы assets/sprites/blocks/).
## Биты соседей: N=1 NE=2 E=4 SE=8 S=16 SW=32 W=64 NW=128, бит = сосед «свой».
## Угловой бит учитывается, только если оба соседних ребра заняты.
## Строка атласа = lookup(маска), столбец = (x mod 8) + 8·(y mod 8) — место клетки
## в бесшовном поле 8×8 блоков.

const N := 1
const NE := 2
const E := 4
const SE := 8
const S := 16
const SW := 32
const W := 64
const NW := 128
const FIELD := 8
const COLS := FIELD * FIELD
const ROWS := 47
## Сдвиги соседей в порядке битов.
const DIRS := [
	[Vector2i(0, -1), N], [Vector2i(1, -1), NE], [Vector2i(1, 0), E], [Vector2i(1, 1), SE],
	[Vector2i(0, 1), S], [Vector2i(-1, 1), SW], [Vector2i(-1, 0), W], [Vector2i(-1, -1), NW],
]

static var _lookup := PackedInt32Array()


static func reduce(m: int) -> int:
	if not (m & N and m & E):
		m &= ~NE
	if not (m & S and m & E):
		m &= ~SE
	if not (m & S and m & W):
		m &= ~SW
	if not (m & N and m & W):
		m &= ~NW
	return m


## Сырая маска 0..255 -> строка атласа 0..46.
static func lookup(m: int) -> int:
	if _lookup.is_empty():
		var masks := {}
		for i in 256:
			masks[reduce(i)] = true
		var order: Array = masks.keys()
		order.sort()
		_lookup.resize(256)
		for i in 256:
			_lookup[i] = order.find(reduce(i))
	return _lookup[m & 255]


## Клетка атласа для клетки мира c с маской соседей m.
static func coords(c: Vector2i, m: int) -> Vector2i:
	return Vector2i(posmod(c.x, FIELD) + FIELD * posmod(c.y, FIELD), lookup(m))
