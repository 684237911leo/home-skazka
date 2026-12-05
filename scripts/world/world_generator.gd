class_name WorldGenerator
extends RefCounted
## Генерация домашней карты по коду мира. Один и тот же seed даёт тот же мир.

const SURFACE_MIN := 80
const SURFACE_MAX := 120
const CAVE_FROM := 130
const COAL_FROM := 110
const IRON_FROM := 160
const DEEP_FROM := 260
## Ровная площадка у центра карты: место старта и будущего портала.
## На карте 1500 это колонки 730..770; на другой ширине — так же вокруг центра.
const SPAWN_FROM := 730
const SPAWN_TO := 770
const SPAWN_HALF := 20
## На столько колонок рельеф плавно сходится к площадке.
const SPAWN_BLEND := 24
## Деревья не ближе этого к площадке (с запасом на крону).
const TREE_CLEAR := 10


static func generate(seed: int, width := 1500, height := 400) -> WorldData:
	var w := WorldData.new(width, height, seed)
	var surface := _surface_heights(seed, width)
	_fill_ground(w, seed, surface)
	_carve_caves(w, seed, surface)
	_place_ores(w, seed)
	_bedrock(w, seed)
	_plant_trees(w, seed, surface)
	return w


## Колонки площадки старта [от, до] для карты этой ширины.
static func spawn_range(width: int) -> Vector2i:
	var c := width / 2
	return Vector2i(maxi(0, c - SPAWN_HALF), mini(width - 1, c + SPAWN_HALF))


## Первый сверху твёрдый блок в колонке x. Если твёрдых нет, высота карты.
static func surface_y(w: WorldData, x: int) -> int:
	for y in w.height:
		if Blocks.is_solid(w.get_block(Vector2i(x, y))):
			return y
	return w.height


static func _noise(seed: int, salt: int, freq: float, octaves := 3) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = hash([seed, salt])
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n


static func _surface_heights(seed: int, width: int) -> PackedInt32Array:
	var n := _noise(seed, 1, 0.006, 4)
	var mid := (SURFACE_MIN + SURFACE_MAX) / 2.0
	var amp := (SURFACE_MAX - SURFACE_MIN) / 2.0
	var raw := PackedFloat32Array()
	raw.resize(width)
	for x in width:
		raw[x] = mid + clampf(n.get_noise_1d(x) * 1.6, -1.0, 1.0) * amp
	var sp := spawn_range(width)
	var spawn_y := roundf(raw[(sp.x + sp.y) / 2])
	var out := PackedInt32Array()
	out.resize(width)
	for x in width:
		var d := 0
		if x < sp.x:
			d = sp.x - x
		elif x > sp.y:
			d = x - sp.y
		var t := clampf(float(d) / SPAWN_BLEND, 0.0, 1.0)
		t = t * t * (3.0 - 2.0 * t)
		var y := lerpf(spawn_y, raw[x], t)
		out[x] = clampi(roundi(y), SURFACE_MIN, SURFACE_MAX)
	return out


static func _fill_ground(w: WorldData, seed: int, surface: PackedInt32Array) -> void:
	var dirt := _noise(seed, 2, 0.05, 1)
	var cells := w.cells
	for x in w.width:
		var top := surface[x]
		var dirt_depth := 3 + roundi((dirt.get_noise_1d(x) + 1.0) * 1.5)  # 3..6
		var i := top * w.width + x
		cells[i] = Blocks.Id.GRASS
		for y in range(top + 1, w.height):
			i = y * w.width + x
			cells[i] = Blocks.Id.DIRT if y <= top + dirt_depth else Blocks.Id.STONE
	w.cells = cells


## Пещеры-ходы (узкие тоннели по «хребтам» шума) с y=130
## и крупные полости в глубоких пещерах с y=260.
static func _carve_caves(w: WorldData, seed: int, surface: PackedInt32Array) -> void:
	var tunnels := _noise(seed, 3, 0.013, 2)
	var tunnels2 := _noise(seed, 4, 0.013, 2)
	var caverns := _noise(seed, 5, 0.012, 3)
	var cells := w.cells
	for y in range(CAVE_FROM, w.height - 3):
		# Ходы расширяются с глубиной и не прорезаются у самой границы зоны.
		var depth := float(y - CAVE_FROM)
		var width_t := clampf(depth / 30.0, 0.0, 1.0) * 0.045 + 0.015
		var deep := clampf(float(y - DEEP_FROM) / 40.0, 0.0, 1.0) if y >= DEEP_FROM else 0.0
		for x in w.width:
			var air := false
			var a := absf(tunnels.get_noise_2d(x, y * 1.4))
			if a < width_t:
				air = true
			elif absf(tunnels2.get_noise_2d(x, y * 1.4)) < width_t * 0.5:
				air = true
			elif deep > 0.0 and caverns.get_noise_2d(x, y) > 0.42 - 0.17 * deep:
				air = true
			if air:
				cells[y * w.width + x] = Blocks.Id.AIR
	w.cells = cells


## Руда только в камне, пятнами. Глубже руды больше.
static func _place_ores(w: WorldData, seed: int) -> void:
	var coal := _noise(seed, 6, 0.09, 1)
	var iron := _noise(seed, 7, 0.1, 1)
	var cells := w.cells
	for y in range(COAL_FROM, w.height):
		for x in w.width:
			var i := y * w.width + x
			if cells[i] != Blocks.Id.STONE:
				continue
			if y >= IRON_FROM:
				var iron_cut := 0.66 - clampf(float(y - IRON_FROM) / 200.0, 0.0, 1.0) * 0.1
				if iron.get_noise_2d(x, y) > iron_cut:
					cells[i] = Blocks.Id.IRON
					continue
			if coal.get_noise_2d(x, y) > 0.63:
				cells[i] = Blocks.Id.COAL
	w.cells = cells


## Нижний ряд целиком BEDROCK, выше неровный слой в 1..3 блока.
static func _bedrock(w: WorldData, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, 8])
	for x in w.width:
		var thick := rng.randi_range(1, 3)
		for k in thick:
			w.set_block(Vector2i(x, w.height - 1 - k), Blocks.Id.BEDROCK)


static func _plant_trees(w: WorldData, seed: int, surface: PackedInt32Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, 9])
	# Лес там, где шум выше нуля; между лесами луг с редкими деревьями.
	var forest := _noise(seed, 10, 0.008, 2)
	var sp := spawn_range(w.width)
	var x := rng.randi_range(2, 8)
	while x < w.width - 3:
		if x < sp.x - TREE_CLEAR or x > sp.y + TREE_CLEAR:
			var flat := absi(surface[x - 1] - surface[x]) <= 1 and absi(surface[x + 1] - surface[x]) <= 1
			if flat:
				_tree(w, rng, x, surface[x])
				if forest.get_noise_1d(x) > 0.0:
					x += rng.randi_range(6, 11)
				else:
					x += rng.randi_range(14, 40)
				continue
		x += rng.randi_range(2, 5)


static func _tree(w: WorldData, rng: RandomNumberGenerator, x: int, ground: int) -> void:
	w.set_block(Vector2i(x, ground), Blocks.Id.DIRT)  # под стволом нет травы
	var h := rng.randi_range(3, 5)
	var top := ground - h
	for y in range(top, ground):
		w.set_block(Vector2i(x, y), Blocks.Id.WOOD)
	# листва по размеру кроны художника: ~5 клеток в ширину, 3 над стволом
	for dy in range(-3, 1):
		for dx in range(-2, 3):
			if absi(dx) == 2 and (dy == -3 or dy == 0):
				continue
			var c := Vector2i(x + dx, top + dy)
			if w.get_block(c) == Blocks.Id.AIR:
				w.set_block(c, Blocks.Id.LEAVES)
