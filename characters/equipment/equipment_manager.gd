class_name EquipmentManager
extends Node
## Equips EquipmentItem resources onto the CreatureModel sockets
## (Head, Body, RightHand, LeftHand, Back) at runtime - no scene rebuild.
## Emits equipment_changed; CharacterAttributes listens and recomputes stats.

signal equipment_changed(slot: int, item: Resource)

const Item = preload("res://characters/equipment/equipment_item.gd")
const Meshes = preload("res://characters/equipment/equipment_meshes.gd")
const MATERIAL = preload("res://gameplay/creature_material.tres")
const Db = preload("res://characters/equipment/item_database.gd")

@export var model_path: NodePath = ^"../Model"
## Item ids equipped on spawn (see item_database.gd).
@export var starting_items: PackedStringArray = PackedStringArray(["sword_long", "shield_kite", "armor_plate", "helmet_knight", "cape_red"])

var equipped: Dictionary = {}      # slot(int) -> Item
var _visuals: Dictionary = {}      # slot(int) -> Node3D
var cast_shadows := true


func _ready() -> void:
	# The model builds its sockets in _ready (it is an earlier sibling).
	for id in starting_items:
		var it := Db.get_item(id) as Item
		if it != null:
			equip(it)


func _model() -> Node:
	return get_node_or_null(model_path)


func get_item(slot: int) -> Resource:
	return equipped.get(slot)


func has_visual(slot: int) -> bool:
	return _visuals.has(slot) and is_instance_valid(_visuals[slot])


func get_visual(slot: int) -> Node3D:
	return _visuals.get(slot)


## Returns false if the socket is missing or the level is too low.
func equip(item: Item, level := 999) -> bool:
	if item == null:
		return false
	if item.required_level > level:
		return false
	var model := _model()
	var socket: Node3D = model.call(&"get_socket", item.socket_name()) if model != null else null
	if socket == null:
		push_warning("Equipment socket '%s' not found" % item.socket_name())
		return false
	_clear_slot(item.slot)
	if item.two_handed:
		_clear_slot(Item.Slot.LEFT_HAND)
	elif item.slot == Item.Slot.LEFT_HAND:
		var main: Item = equipped.get(Item.Slot.RIGHT_HAND)
		if main != null and main.two_handed:
			_clear_slot(Item.Slot.RIGHT_HAND)
	var visual := _make_visual(item)
	visual.transform = item.offset
	socket.add_child(visual)
	_visuals[item.slot] = visual
	equipped[item.slot] = item
	_apply_shadow(visual)
	equipment_changed.emit(item.slot, item)
	return true


func unequip(slot: int) -> void:
	_clear_slot(slot)


func _clear_slot(slot: int) -> void:
	if _visuals.has(slot) and is_instance_valid(_visuals[slot]):
		var v: Node = _visuals[slot]
		v.get_parent().remove_child(v)
		v.queue_free()
	_visuals.erase(slot)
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
		out[Item.SLOT_NAMES[slot]] = equipped[slot].id
	return out
