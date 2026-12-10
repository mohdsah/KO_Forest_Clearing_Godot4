class_name InventoryManager
extends Node
## V5: 30-slot bag (6 x 5), stacking, move/merge/swap, split, selection,
## gold wallet, potions (shared cooldown per HP/MP) and 2 quick-use slots.
## Node "Inventory" on the PlayerCharacter. Slots hold {"id": String, "qty": int}
## or {} when empty. Item definitions come from ItemDatabase.

signal changed
signal selection_changed(index: int)
signal gold_changed(gold: int)
signal inventory_full(item_id: String)
signal item_used(item_id: String, result: String)
signal notice(text: String)

const Db = preload("res://characters/equipment/item_database.gd")
const ItemData = preload("res://characters/items/item_data.gd")

const COLUMNS := 6
const ROWS := 5
const SIZE := COLUMNS * ROWS
const MAX_GOLD := 999999999

var slots: Array = []
var gold := 0
var selected := -1
## Item ids bound to the quick-use slots (keys 4 / 5, touch HP / MP buttons).
var quick_slots: Array = ["potion_hp_small", "potion_mp_small"]
var _cooldowns := {}            # ItemData.Type (int) -> seconds left
var _cooldown_total := {}


func _init() -> void:
	clear()


func clear() -> void:
	slots.clear()
	slots.resize(SIZE)
	for i in SIZE:
		slots[i] = {}
	gold = 0
	selected = -1
	_cooldowns.clear()


func _player() -> Node:
	return get_parent()


func _process(delta: float) -> void:
	for k in _cooldowns.keys():
		_cooldowns[k] = maxf(0.0, float(_cooldowns[k]) - delta)
		if _cooldowns[k] <= 0.0:
			_cooldowns.erase(k)


# ------------------------------------------------------------------ queries
func get_slot(index: int) -> Dictionary:
	if index < 0 or index >= SIZE:
		return {}
	return slots[index]


func get_item_at(index: int) -> Resource:
	var e := get_slot(index)
	return Db.get_item(e["id"]) if not e.is_empty() else null


func count(id: String) -> int:
	var n := 0
	for e in slots:
		if not e.is_empty() and e["id"] == id:
			n += int(e["qty"])
	return n


func free_slots() -> int:
	var n := 0
	for e in slots:
		if e.is_empty():
			n += 1
	return n


func first_empty() -> int:
	for i in SIZE:
		if slots[i].is_empty():
			return i
	return -1


func find_item(id: String) -> int:
	for i in SIZE:
		if not slots[i].is_empty() and slots[i]["id"] == id:
			return i
	return -1


## How many of `id` would fit right now.
func space_for(id: String) -> int:
	var it: Resource = Db.get_item(id)
	if it == null:
		return 0
	var stack: int = maxi(1, it.max_stack)
	var n := 0
	for e in slots:
		if e.is_empty():
			n += stack
		elif e["id"] == id:
			n += stack - int(e["qty"])
	return n


func can_add(id: String, qty := 1) -> bool:
	return qty > 0 and space_for(id) >= qty


# ------------------------------------------------------------------ changes
## Adds up to `qty` (existing stacks first, then empty slots). Returns how
## many were added; emits inventory_full when not everything fitted.
func add_item(id: String, qty := 1) -> int:
	var it: Resource = Db.get_item(id)
	if it == null or qty <= 0:
		return 0
	var stack: int = maxi(1, it.max_stack)
	var left := qty
	if stack > 1:
		for e in slots:
			if left <= 0:
				break
			if not e.is_empty() and e["id"] == id and int(e["qty"]) < stack:
				var add := mini(left, stack - int(e["qty"]))
				e["qty"] = int(e["qty"]) + add
				left -= add
	while left > 0:
		var i := first_empty()
		if i < 0:
			break
		var add := mini(left, stack)
		slots[i] = {"id": id, "qty": add}
		left -= add
	var added := qty - left
	if added > 0:
		changed.emit()
	if left > 0:
		inventory_full.emit(id)
		notice.emit("Inventory full")
	return added


## Puts a single entry into an empty slot (used for equipment swaps / loading).
func put_at(index: int, id: String, qty := 1) -> bool:
	if index < 0 or index >= SIZE or not slots[index].is_empty() or Db.get_item(id) == null or qty <= 0:
		return false
	slots[index] = {"id": id, "qty": mini(qty, maxi(1, Db.get_item(id).max_stack))}
	changed.emit()
	return true


## Removes up to `qty` from one slot. Returns how many were removed.
func remove_at(index: int, qty := 1) -> int:
	var e := get_slot(index)
	if e.is_empty() or qty <= 0:
		return 0
	var n := mini(qty, int(e["qty"]))
	e["qty"] = int(e["qty"]) - n
	if int(e["qty"]) <= 0:
		slots[index] = {}
		if selected == index:
			select(-1)
	changed.emit()
	return n


## Removes `qty` of an item across stacks - all or nothing.
func remove_item(id: String, qty := 1) -> bool:
	if qty <= 0 or count(id) < qty:
		return false
	var left := qty
	for i in range(SIZE - 1, -1, -1):
		if left <= 0:
			break
		var e: Dictionary = slots[i]
		if not e.is_empty() and e["id"] == id:
			var n := mini(left, int(e["qty"]))
			e["qty"] = int(e["qty"]) - n
			left -= n
			if int(e["qty"]) <= 0:
				slots[i] = {}
	changed.emit()
	return true


## Move `from` onto `to`: empty -> move, same stackable item -> merge (the
## rest stays behind), anything else -> swap.
func move(from: int, to: int) -> bool:
	if from == to or from < 0 or to < 0 or from >= SIZE or to >= SIZE or slots[from].is_empty():
		return false
	var a: Dictionary = slots[from]
	var b: Dictionary = slots[to]
	if b.is_empty():
		slots[to] = a
		slots[from] = {}
	elif b["id"] == a["id"] and Db.get_item(a["id"]).max_stack > 1:
		var stack: int = Db.get_item(a["id"]).max_stack
		var n := mini(int(a["qty"]), stack - int(b["qty"]))
		if n <= 0:
			slots[to] = a
			slots[from] = b
		else:
			b["qty"] = int(b["qty"]) + n
			a["qty"] = int(a["qty"]) - n
			if int(a["qty"]) <= 0:
				slots[from] = {}
	else:
		slots[to] = a
		slots[from] = b
	if selected == from:
		selected = to
		selection_changed.emit(selected)
	changed.emit()
	return true


## Splits `qty` (default: half) off a stack into the first empty slot.
## Returns the new slot index, or -1.
func split(index: int, qty := -1) -> int:
	var e := get_slot(index)
	if e.is_empty() or int(e["qty"]) < 2:
		return -1
	if qty < 0:
		qty = int(e["qty"]) / 2
	if qty < 1 or qty >= int(e["qty"]):
		return -1
	var to := first_empty()
	if to < 0:
		notice.emit("Inventory full")
		inventory_full.emit(e["id"])
		return -1
	e["qty"] = int(e["qty"]) - qty
	slots[to] = {"id": e["id"], "qty": qty}
	changed.emit()
	return to


func select(index: int) -> void:
	if index >= SIZE or (index >= 0 and slots[index].is_empty()):
		index = -1
	selected = index
	selection_changed.emit(index)


# ---------------------------------------------------------------- gold
func add_gold(amount: int) -> bool:
	if amount <= 0:
		return false
	gold = mini(MAX_GOLD, gold + amount)
	gold_changed.emit(gold)
	return true


func can_afford(amount: int) -> bool:
	return amount >= 0 and gold >= amount


## All or nothing; the balance never goes negative.
func spend_gold(amount: int) -> bool:
	if amount < 0 or gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true


# ---------------------------------------------------------------- use
func cooldown_left(item_type: int) -> float:
	return float(_cooldowns.get(item_type, 0.0))


func cooldown_ratio(item_type: int) -> float:
	var t := float(_cooldown_total.get(item_type, 0.0))
	return cooldown_left(item_type) / t if t > 0.0 else 0.0


## Uses the item in `index`: potions are drunk, equipment is equipped.
## Returns "ok" or a reason (empty, dead, hp_full, mp_full, cooldown, level,
## class, inventory_full, not_usable).
func use_at(index: int) -> String:
	var it := get_item_at(index)
	if it == null:
		return "empty"
	var result := "not_usable"
	if it.is_potion():
		result = _drink(index, it)
	elif it.is_equipment():
		var eq := _player().get_node_or_null(^"Equipment")
		result = eq.call(&"equip_from_inventory", self, index) if eq != null else "not_usable"
	item_used.emit(it.id, result)
	return result


func _drink(index: int, it: Resource) -> String:
	var p := _player()
	var attrs := p.get_node_or_null(^"Attributes")
	var health := p.get_node_or_null(^"Health")
	if attrs == null or health == null or health.get(&"is_dead"):
		return "dead"
	if int(attrs.get(&"level")) < it.required_level:
		return "level"
	if cooldown_left(it.item_type) > 0.0:
		return "cooldown"
	if it.item_type == ItemData.Type.HP_POTION:
		if float(health.get(&"health")) >= float(health.get(&"max_health")):
			return "hp_full"
		health.call(&"heal", it.restore_hp)
	else:
		if float(attrs.get(&"mp")) >= float(attrs.get(&"max_mp")):
			return "mp_full"
		attrs.call(&"restore_mp", it.restore_mp)
	remove_at(index, 1)
	if it.use_cooldown > 0.0:
		_cooldowns[it.item_type] = it.use_cooldown
		_cooldown_total[it.item_type] = it.use_cooldown
	return "ok"


## Quick slot (0 = HP, 1 = MP): uses the bound item, or any potion of the
## same type if that one ran out.
func use_quick(i: int) -> String:
	if i < 0 or i >= quick_slots.size():
		return "empty"
	var idx := quick_index(i)
	if idx < 0:
		return "none"
	return use_at(idx)


func quick_index(i: int) -> int:
	var id: String = quick_slots[i]
	var idx := find_item(id)
	if idx >= 0:
		return idx
	var bound: Resource = Db.get_item(id)
	if bound == null:
		return -1
	for j in SIZE:
		var it := get_item_at(j)
		if it != null and it.item_type == bound.item_type:
			return j
	return -1


func quick_count(i: int) -> int:
	var bound: Resource = Db.get_item(quick_slots[i])
	if bound == null:
		return 0
	var n := 0
	for j in SIZE:
		var it := get_item_at(j)
		if it != null and it.item_type == bound.item_type:
			n += int(slots[j]["qty"])
	return n


# ---------------------------------------------------------------- save
func to_dict() -> Dictionary:
	var list: Array = []
	for i in SIZE:
		if not slots[i].is_empty():
			list.append({"slot": i, "id": slots[i]["id"], "qty": int(slots[i]["qty"])})
	return {"slots": list, "gold": gold, "quick": quick_slots.duplicate()}


## Loads with validation: unknown ids, bad slot indices, duplicates and bad
## quantities are skipped/clamped. Returns the number of entries dropped.
func from_dict(d: Dictionary) -> int:
	clear()
	var dropped := 0
	var list = d.get("slots", [])
	if list is Array:
		for e in list:
			if not (e is Dictionary):
				dropped += 1
				continue
			var id := str(e.get("id", ""))
			var it: Resource = Db.get_item(id)
			var idx := int(e.get("slot", -1)) if (e.get("slot") is float or e.get("slot") is int) else -1
			var qty := int(e.get("qty", 0)) if (e.get("qty") is float or e.get("qty") is int) else 0
			if it == null or qty <= 0 or idx < 0 or idx >= SIZE or not slots[idx].is_empty():
				dropped += 1
				continue
			slots[idx] = {"id": id, "qty": clampi(qty, 1, maxi(1, it.max_stack))}
	var g = d.get("gold", 0)
	gold = clampi(int(g), 0, MAX_GOLD) if (g is float or g is int) else 0
	var q = d.get("quick", [])
	if q is Array:
		for i in mini(q.size(), quick_slots.size()):
			if Db.exists(str(q[i])):
				quick_slots[i] = str(q[i])
	changed.emit()
	gold_changed.emit(gold)
	return dropped
