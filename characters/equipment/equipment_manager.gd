class_name EquipmentManager
extends Node
## Equips EquipmentItem resources onto the CreatureModel sockets
## (Head, Body, RightHand, LeftHand, Back) at runtime - no scene rebuild.
## Emits equipment_changed; CharacterAttributes listens and recomputes stats.
## V5: 12 slots (gloves, boots, earring, necklace, rings, belt have no model
## socket and change stats only), validated equip/unequip with the inventory
## (class, level, slot, two-hand/shield rule, inventory space for swaps).

signal equipment_changed(slot: int, item: Resource)

const Item = preload("res://characters/equipment/equipment_item.gd")
const Meshes = preload("res://characters/equipment/equipment_meshes.gd")
const MATERIAL = preload("res://gameplay/creature_material.tres")
const Db = preload("res://characters/equipment/item_database.gd")

@export var model_path: NodePath = ^"../Model"
## Item ids equipped on spawn (see item_database.gd).
@export var starting_items: PackedStringArray = PackedStringArray(["sword_long", "shield_kite", "armor_plate", "helmet_knight", "cape_red"])

var equipped: Dictionary = {}      # slot(int) -> Item
## V5: slots holding free class-kit items (discarded on class change instead
## of going into the inventory).
var kit_slots: Dictionary = {}
var _visuals: Dictionary = {}      # slot(int) -> Node3D
var cast_shadows := true


func _ready() -> void:
	# The model builds its sockets in _ready (it is an earlier sibling).
	for id in starting_items:
		var it := Db.get_item(id) as Item
		if it != null and equip(it):
			kit_slots[target_slot_for_equipped(it)] = true


func target_slot_for_equipped(it: Resource) -> int:
	return _slot_of(it)


func _model() -> Node:
	return get_node_or_null(model_path)


func get_item(slot: int) -> Resource:
	return equipped.get(slot)


func has_visual(slot: int) -> bool:
	return _visuals.has(slot) and is_instance_valid(_visuals[slot])


func get_visual(slot: int) -> Node3D:
	return _visuals.get(slot)


## Low-level equip (V3 API, also used for class starting kits): replaces
## whatever is in the slot. Returns false if the level is too low or a visual
## slot's socket is missing. Use equip_from_inventory() for player actions.
func equip(item: Item, level := 999, target_slot := -1) -> bool:
	if item == null or not item.is_equipment():
		return false
	if item.required_level > level:
		return false
	var slot: int = item.slot if target_slot < 0 else target_slot
	if not item.fits_slots().has(slot):
		return false
	var socket: Node3D = null
	if Item.has_socket(slot):
		var model := _model()
		socket = model.call(&"get_socket", Item.SLOT_NAMES[slot]) if model != null else null
		if socket == null:
			push_warning("Equipment socket '%s' not found" % Item.SLOT_NAMES[slot])
			return false
	_clear_slot(slot)
	if item.two_handed:
		_clear_slot(Item.Slot.LEFT_HAND)
	elif slot == Item.Slot.LEFT_HAND:
		var main: Item = equipped.get(Item.Slot.RIGHT_HAND)
		if main != null and main.two_handed:
			_clear_slot(Item.Slot.RIGHT_HAND)
	if socket != null:
		var visual := _make_visual(item)
		visual.transform = item.offset
		socket.add_child(visual)
		_visuals[slot] = visual
		_apply_shadow(visual)
	equipped[slot] = item
	equipment_changed.emit(slot, item)
	return true


# ------------------------------------------------------------------ V5 rules
## "ok" or the reason the item cannot be worn: not_equipment, level, class.
func can_equip(item: Resource) -> String:
	if item == null or not item.is_equipment():
		return "not_equipment"
	var attrs := get_node_or_null(^"../Attributes")
	if attrs != null:
		if int(attrs.get(&"level")) < item.required_level:
			return "level"
		if not item.class_allowed(String(attrs.call(&"get_class_id"))):
			return "class"
	return "ok"


## Slot the item would go into (rings: the free ring slot, else Ring 1).
func target_slot_for(item: Resource) -> int:
	var fits: Array = item.fits_slots()
	for s in fits:
		if not equipped.has(s):
			return s
	return fits[0]


## Items that equipping `item` into `slot` would take off.
func displaced_by(item: Resource, slot: int) -> Array:
	var out: Array = []
	if equipped.has(slot):
		out.append(equipped[slot])
	if item.two_handed and equipped.has(Item.Slot.LEFT_HAND):
		out.append(equipped[Item.Slot.LEFT_HAND])
	elif slot == Item.Slot.LEFT_HAND:
		var main: Resource = equipped.get(Item.Slot.RIGHT_HAND)
		if main != null and main.two_handed:
			out.append(main)
	return out


## Equips the item in inventory slot `index`; displaced items go back into
## the inventory (the first one into the freed slot = swap). Returns "ok" or
## a reason: empty, not_equipment, level, class, slot, inventory_full.
func equip_from_inventory(inv: Node, index: int, target_slot := -1) -> String:
	var entry: Dictionary = inv.call(&"get_slot", index)
	if entry.is_empty():
		return "empty"
	var item: Resource = Db.get_item(entry["id"])
	var why := can_equip(item)
	if why != "ok":
		return why
	var slot: int = target_slot_for(item) if target_slot < 0 else target_slot
	if not item.fits_slots().has(slot):
		return "slot"
	var out := displaced_by(item, slot)
	var free: int = inv.call(&"free_slots") + (1 if int(entry["qty"]) == 1 else 0)
	if out.size() > free:
		return "inventory_full"
	inv.call(&"remove_at", index, 1)
	for it in out:
		_clear_slot(_slot_of(it))
	var level: int = 999
	equip(item, level, slot)
	var first := true
	for it in out:
		if first and inv.call(&"get_slot", index).is_empty():
			inv.call(&"put_at", index, it.id, 1)
		else:
			inv.call(&"add_item", it.id, 1)
		first = false
	return "ok"


## Takes the item off into the first free inventory slot.
func unequip_to_inventory(inv: Node, slot: int) -> String:
	var it: Resource = equipped.get(slot)
	if it == null:
		return "empty"
	if int(inv.call(&"free_slots")) < 1:
		return "inventory_full"
	_clear_slot(slot)
	inv.call(&"add_item", it.id, 1)
	return "ok"


func _slot_of(item: Resource) -> int:
	for s in equipped:
		if equipped[s] == item:
			return s
	return -1


func unequip_all() -> void:
	for s in Item.ALL_SLOT_NAMES.size():
		_clear_slot(s)


## Save data: {"items": {slot name: item id}, "kit": [slot names]}.
func to_dict() -> Dictionary:
	var items := {}
	var kit: Array = []
	for s in equipped:
		items[Item.ALL_SLOT_NAMES[s]] = equipped[s].id
		if kit_slots.has(s):
			kit.append(Item.ALL_SLOT_NAMES[s])
	return {"items": items, "kit": kit}


## Restores saved equipment. Unknown ids, unknown slots, items that do not
## fit the slot or are not allowed for the class are skipped. Returns the
## number of skipped entries.
func from_dict(d: Dictionary) -> int:
	unequip_all()
	var skipped := 0
	var items = d.get("items", {})
	var kit = d.get("kit", [])
	if not (items is Dictionary):
		return 1
	var attrs := get_node_or_null(^"../Attributes")
	var cid: String = attrs.call(&"get_class_id") if attrs != null else ""
	for sname in items:
		var slot := Item.ALL_SLOT_NAMES.find(str(sname))
		var it: Resource = Db.get_item(str(items[sname]))
		if slot < 0 or it == null or not it.is_equipment() or not it.fits_slots().has(slot) or not it.class_allowed(cid):
			skipped += 1
			continue
		if equipped.has(slot) or (slot == Item.Slot.LEFT_HAND and equipped.has(Item.Slot.RIGHT_HAND) and equipped[Item.Slot.RIGHT_HAND].two_handed):
			skipped += 1
			continue
		if it.two_handed and equipped.has(Item.Slot.LEFT_HAND):
			skipped += 1
			continue
		if equip(it, 999, slot) and kit is Array and kit.has(str(sname)):
			kit_slots[slot] = true
	return skipped


func unequip(slot: int) -> void:
	_clear_slot(slot)


func _clear_slot(slot: int) -> void:
	if _visuals.has(slot) and is_instance_valid(_visuals[slot]):
		var v: Node = _visuals[slot]
		v.get_parent().remove_child(v)
		v.queue_free()
	_visuals.erase(slot)
	kit_slots.erase(slot)
	var had := equipped.has(slot)
	equipped.erase(slot)
	if had:
		equipment_changed.emit(slot, null)


func _make_visual(item: Item) -> Node3D:
	if item.scene != null:
		var inst := item.scene.instantiate() as Node3D
		if inst != null:
			inst.name = "Item_" + item.id
			return inst
	var mi := MeshInstance3D.new()
	mi.name = "Item_" + item.id
	if item.mesh != null:
		mi.mesh = item.mesh
	else:
		mi.mesh = Meshes.build(item.placeholder_kind)
		mi.material_override = MATERIAL
		mi.set_instance_shader_parameter(&"tint", item.tint)
	return mi


func set_cast_shadows(on: bool) -> void:
	cast_shadows = on
	for v in _visuals.values():
		if is_instance_valid(v):
			_apply_shadow(v)


func _apply_shadow(n: Node) -> void:
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = mode
	for gi in n.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = mode


## Sum of all bonuses of equipped items.
func total_bonuses() -> Dictionary:
	var total := {}
	for it in equipped.values():
		var b: Dictionary = it.bonuses()
		for k in b:
			total[k] = total.get(k, 0) + b[k]
	return total


func equipped_ids() -> Dictionary:
	var out := {}
	for slot in equipped:
		out[Item.ALL_SLOT_NAMES[slot]] = equipped[slot].id
	return out
