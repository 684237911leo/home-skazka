extends RefCounted

const FAR := Rect2i(0, 0, 1, 1)


func _setup() -> Array:
	var w := WorldData.new(30, 20, 1)
	for x in 30:
		w.set_block(Vector2i(x, 10), Blocks.Id.STONE)
	var o := WorldObjects.new()
	var bed := o.place(w, &"bed", Vector2i(5, 9), FAR)
	var chest := o.place(w, &"chest", Vector2i(10, 9), FAR)
	return [w, o, bed, chest]


func test_sleep_only_in_bed() -> String:
	var s := _setup()
	var v := Vitals.new()
	v.sleep = 40.0
	if v.start_sleep(s[1], s[3]):
		return "уснул в сундуке"
	if v.start_sleep(s[1], 999):
		return "уснул в несуществующей кровати"
	if not v.start_sleep(s[1], s[2]):
		return "в кровати не уснул"
	return ""


func test_rested_cannot_sleep() -> String:
	var s := _setup()
	var v := Vitals.new()
	if v.start_sleep(s[1], s[2]):
		return "выспавшийся уснул"
	return ""


func test_wakes_when_rested() -> String:
	var s := _setup()
	var v := Vitals.new()
	v.sleep = 60.0
	v.start_sleep(s[1], s[2])
	v.tick(1.0)
	if not v.sleeping:
		return "проснулся рано"
	v.tick(2.0)
	if v.sleeping or v.sleep != Needs.MAX:
		return "не проснулся выспавшимся"
	return ""


func test_sleep_uses_less_food() -> String:
	var s := _setup()
	var a := Vitals.new()
	var b := Vitals.new()
	a.sleep = 10.0
	b.sleep = 10.0
	b.start_sleep(s[1], s[2])
	a.tick(3.0)
	b.tick(3.0)
	if not b.food > a.food:
		return "во сне еда уходит так же"
	return ""


func test_bed_fits_lying_hero() -> String:
	if Stations.size(&"bed") != Vector2i(3, 1):
		return "кровать не 3×1"
	if Recipes.making(&"bed").is_empty():
		return "кровать не делается"
	return ""
