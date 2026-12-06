extends RefCounted
## Эффекты и частицы (тред 1-15): каждый эффект из fx.json создаётся и сам удаляется ≤ 3 с.

const STEP := 1.0 / 60.0
const REQUIRED := [
	"dig_chips_dirt", "dig_chips_grass", "dig_chips_stone", "dig_chips_coal", "dig_chips_iron",
	"dig_chips_wood", "dig_chips_leaves", "dig_chips_planks", "dig_chips_farmland",
	"block_break", "land_dust", "step_dust", "hit_spark", "damage_numbers",
	"zombie_crumble_dust", "torch_fire", "campfire", "smoke", "sleep_z",
	"water_splash", "water_stream", "leaf_fall", "level_up", "pickup_sparkle",
	"portal_sparkles", "heal", "eat_crumbs",
]


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


## Прогнать эффект до конца; вернуть секунды до удаления или -1.
func _run(fx: FxEffect, limit: float) -> float:
	var t := 0.0
	while t < limit:
		fx.advance(STEP)
		t += STEP
		if fx.is_done():
			return t
	return -1.0


func test_json_has_all_effects() -> String:
	for n in REQUIRED:
		if not FX.has(StringName(n)):
			return "нет эффекта %s в fx.json" % n
		if not ResourceLoader.exists("res://scenes/fx/%s.tscn" % n):
			return "нет сцены scenes/fx/%s.tscn" % n
	return ""


func test_textures_match_json() -> String:
	for n in FX.names():
		for l in FX.config(StringName(n)).get("layers", []):
			if not l.has("tex"):
				continue
			var t := FX.texture(String(l.tex))
			if t == null:
				return "%s: не загрузилась %s" % [n, l.tex]
			var want := Vector2i(int(l.w) * int(l.get("frames", 1)), int(l.h))
			if String(l.type) == "number":
				want = Vector2i(int(l.w) * String(l.glyphs).length(), int(l.h) * (l.kinds as Array).size())
			if Vector2i(t.get_size()) != want:
				return "%s: %s размер %s, ждали %s" % [n, l.tex, t.get_size(), want]
	return ""


func test_alpha_is_hard_except_glow() -> String:
	for n in FX.names():
		for l in FX.config(StringName(n)).get("layers", []):
			if not l.has("tex") or String(l.type) == "glow":
				continue
			var img := FX.texture(String(l.tex)).get_image()
			if img.is_compressed():
				img.decompress()
			for y in img.get_height():
				for x in img.get_width():
					var a := img.get_pixel(x, y).a8
					if a != 0 and a != 255:
						return "%s: полупрозрачный пиксель (%d, %d) a=%d" % [l.tex, x, y, a]
	return ""


func test_each_effect_spawns_and_frees_within_3s() -> String:
	var holder := Node2D.new()
	_root().add_child(holder)
	var err := ""
	for n in FX.names():
		var fx := FX.spawn(StringName(n), holder, Vector2(100, 100), {value = 12, seed = 7})
		if fx == null or fx.get_parent() != holder:
			err = "%s: не создался" % n
			break
		var t := _run(fx, 3.0)
		if t < 0.0:
			err = "%s: не удалился за 3 с" % n
			break
		if not fx.is_queued_for_deletion():
			err = "%s: закончился, но не удаляется" % n
			break
	holder.free()
	return err


func test_particles_actually_emit() -> String:
	var holder := Node2D.new()
	_root().add_child(holder)
	var err := ""
	for n in FX.names():
		var has_parts := false
		for l in FX.config(StringName(n)).get("layers", []):
			has_parts = has_parts or String(l.type) == "particles"
		if not has_parts:
			continue
		var fx := FX.spawn(StringName(n), holder, Vector2.ZERO, {seed = 3})
		var most := 0
		for i in 60:
			fx.advance(STEP)
			most = maxi(most, fx.particle_count())
		if most == 0:
			err = "%s: ни одной частицы за 1 с" % n
			break
	holder.free()
	return err


func test_endless_until_stop() -> String:
	var holder := Node2D.new()
	_root().add_child(holder)
	var fx := FX.spawn(&"campfire", holder, Vector2.ZERO, {duration = -1})
	for i in 300:
		fx.advance(STEP)
	var err := ""
	if fx.is_done():
		err = "бесконечный костёр погас сам"
	else:
		fx.stop()
		if _run(fx, 3.0) < 0.0:
			err = "после stop() костёр не удалился за 3 с"
	holder.free()
	return err


func test_position_rounded_and_flip() -> String:
	var holder := Node2D.new()
	_root().add_child(holder)
	var fx := FX.spawn(&"step_dust", holder, Vector2(10.4, 3.6), {flip = true})
	var err := ""
	if fx.position != Vector2(10, 4):
		err = "позиция не округлена: %s" % fx.position
	elif fx.scale != Vector2(-1, 1):
		err = "flip не отражает по X"
	holder.free()
	return err


func test_unknown_effect_is_null() -> String:
	var holder := Node2D.new()
	_root().add_child(holder)
	var fx := FX.spawn(&"no_such_fx", holder, Vector2.ZERO)
	var n := holder.get_child_count()
	holder.free()
	if fx != null or n != 0:
		return "неизвестный эффект что-то создал"
	return ""


func test_number_text() -> String:
	if FX.number_text(12, &"normal") != "12":
		return "обычное число"
	if FX.number_text(5, &"heal") != "+5":
		return "лечение без +"
	if FX.number_text(30, &"crit") != "30!":
		return "крит без !"
	if FX.number_text(-7, &"normal") != "7":
		return "минус в уроне"
	var glyphs := String(FX.config(&"damage_numbers").layers[0].glyphs)
	for ch in "0123456789+!":
		if glyphs.find(ch) < 0:
			return "в атласе нет %s" % ch
	return ""


func test_hit_flash() -> String:
	var sh := FX.flash_shader()
	if sh == null:
		return "шейдер hit_flash не загрузился"
	var names := []
	for u in sh.get_shader_uniform_list():
		names.append(u.name)
	if not names.has("amount"):
		return "у шейдера нет uniform amount"
	var s := Sprite2D.new()
	var prev := CanvasItemMaterial.new()
	s.material = prev
	_root().add_child(s)
	var tw := FX.flash(s, 0.1)
	var err := ""
	var m := s.material as ShaderMaterial
	if tw == null and s.is_inside_tree():
		err = "flash не вернул Tween"
	elif m == null or float(m.get_shader_parameter(&"amount")) != 1.0:
		err = "flash не включил amount = 1"
	else:
		FX.flash(s, 0.1)  # повторный удар во время вспышки
		FX.unflash(s)
		if s.material != prev:
			err = "после вспышки не вернулся прежний материал"
	s.free()
	return err
