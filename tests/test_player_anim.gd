extends RefCounted
## Анимации героя: таблица из tools/art/hero_v3.py совпадает с полосами кадров,
## удар киркой приходится на момент, когда блок ломается.

const HeroAnims := preload("res://scripts/view/hero_anims.gd")


func test_strips_match_table() -> String:
	for name: String in HeroAnims.ANIMS:
		var a: Array = HeroAnims.ANIMS[name]
		var tex: Texture2D = load("res://assets/sprites/hero/hero_%s.png" % name)
		if tex == null:
			return "нет полосы %s" % name
		if tex.get_height() != int(a[1]):
			return "%s: высота %d, в таблице %d" % [name, tex.get_height(), a[1]]
		if tex.get_width() != int(a[0]) * a[4].size():
			return "%s: кадров %d, в таблице %d" % [name, tex.get_width() / int(a[0]), a[4].size()]
	return ""


func test_mine_hit_lands_when_block_breaks() -> String:
	var tk := Player.mine_ticks()
	var fps: float = HeroAnims.ANIMS["mine_fwd"][2]
	for id in [Blocks.Id.DIRT, Blocks.Id.STONE, Blocks.Id.COAL, Blocks.Id.IRON, Blocks.Id.WOOD]:
		var t := Blocks.dig_time(id)
		var speed := Player.mine_speed(t)
		# время каждого удара: (hit + k * cycle) / fps / speed
		var best := INF
		for k in 6:
			best = minf(best, absf((tk.x + k * tk.y) / fps / speed - t))
		if best > 0.02:
			return "блок %d: ближайший удар в %.3f с от момента слома" % [id, best]
	return ""


func test_mine_variants_same_length() -> String:
	var ref: Array = HeroAnims.ANIMS["mine_fwd"][4]
	for v in ["mine_up", "mine_down"]:
		if HeroAnims.ANIMS[v][4] != ref:
			return "%s: другие длительности кадров" % v
	return ""
