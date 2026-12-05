class_name Inventory
extends RefCounted
## Рюкзак или сундук: ряд слотов. Слот — null или {id, count, dur}.
## dur — прочность (-1 у вещей без прочности). Только логика.

const BACKPACK := Balance.BACKPACK_SLOTS
## Первые HOTBAR слотов рюкзака — панель быстрого доступа.
const HOTBAR := Balance.HOTBAR_SLOTS

var slots: Array = []


func _init(size: int) -> void:
	slots.resize(size)


func size() -> int:
	return slots.size()


static func make_stack(id: StringName, count: int, dur: int = -1) -> Dictionary:
	var max_dur := Items.max_durability(id)
	if max_dur > 0:
		dur = max_dur if dur < 0 else mini(dur, max_dur)
	else:
		dur = -1
	return {id = id, count = count, dur = dur}


static func _same(a: Dictionary, id: StringName, dur: int) -> bool:
	return a.id == id and a.dur == dur


## Кладёт предметы. Сначала дополняет стопки, затем пустые слоты.
## Возвращает сколько не влезло.
func add(id: StringName, count: int = 1, dur: int = -1) -> int:
	if count <= 0:
		return 0
	var cap := Items.max_stack(id)
	if cap <= 0:
		return count
	var proto := make_stack(id, 1, dur)
	var left := count
	if cap > 1:
		for s in slots:
			if left == 0:
				break
			if s != null and _same(s, id, proto.dur) and s.count < cap:
				var n := mini(cap - s.count, left)
				s.count += n
				left -= n
	for i in slots.size():
		if left == 0:
			break
		if slots[i] == null:
			var n := mini(cap, left)
			slots[i] = make_stack(id, n, proto.dur)
			left -= n
	return left


func can_add(id: StringName, count: int = 1) -> bool:
	var cap := Items.max_stack(id)
	if cap <= 0:
		return false
	var room := 0
	for s in slots:
		if s == null:
			room += cap
		elif cap > 1 and s.id == id and s.dur == -1:
			room += cap - s.count
		if room >= count:
			return true
	return room >= count


func count_of(id: StringName) -> int:
	var n := 0
	for s in slots:
		if s != null and s.id == id:
			n += s.count
	return n


func is_empty() -> bool:
	for s in slots:
		if s != null:
			return false
	return true


## Снимает ровно count штук или ничего. С конца, чтобы не трогать панель.
func remove(id: StringName, count: int) -> bool:
	if count < 0 or count_of(id) < count:
		return false
	var left := count
	for i in range(slots.size() - 1, -1, -1):
		if left == 0:
			break
		var s = slots[i]
		if s != null and s.id == id:
			var n := mini(s.count, left)
			s.count -= n
			left -= n
			if s.count == 0:
				slots[i] = null
	return true


## Есть ли такой слот.
func valid(i: int) -> bool:
	return i >= 0 and i < slots.size()


## Стопка в слоте или null (и для несуществующего слота).
func get_slot(i: int) -> Variant:
	return slots[i] if valid(i) else null


func take_slot(i: int) -> Variant:
	if not valid(i):
		return null
	var s = slots[i]
	slots[i] = null
	return s


func put_slot(i: int, stack: Variant) -> void:
	if valid(i):
		slots[i] = stack


## Переносит слот from в слот to (в этом или другом инвентаре):
## одинаковое складывается, разное меняется местами.
func move(from: int, to: int, inv_to: Inventory = null) -> void:
	if inv_to == null:
		inv_to = self
	if inv_to == self and from == to:
		return
	if not valid(from) or not inv_to.valid(to):
		return
	var a = slots[from]
	if a == null:
		return
	var b = inv_to.slots[to]
	if b != null and _same(b, a.id, a.dur) and Items.max_stack(a.id) > 1:
		var n := mini(Items.max_stack(a.id) - b.count, a.count)
		b.count += n
		a.count -= n
		if a.count == 0:
			slots[from] = null
		return
	inv_to.slots[to] = a
	slots[from] = b


## Делит стопку пополам в первый пустой слот. false, если некуда или нечего.
func split(i: int) -> bool:
	var s = get_slot(i)
	if s == null or s.count < 2:
		return false
	var free := slots.find(null)
	if free == -1:
		return false
	var half: int = s.count / 2
	s.count -= half
	slots[free] = {id = s.id, count = half, dur = s.dur}
	return true
