class_name CharacterClassManager
extends RefCounted
## Registry of playable classes + applying a class to a PlayerCharacter.
## Class balance lives ONLY in characters/attributes/classes/<id>.tres.

const ORDER := ["warrior", "rogue", "mage", "priest"]
const CLASSES := {
	"warrior": preload("res://characters/attributes/classes/warrior.tres"),
	"rogue": preload("res://characters/attributes/classes/rogue.tres"),
	"mage": preload("res://characters/attributes/classes/mage.tres"),
	"priest": preload("res://characters/attributes/classes/priest.tres"),
}
const Db = preload("res://characters/equipment/item_database.gd")
const Item = preload("res://characters/equipment/equipment_item.gd")


static func get_class_data(class_id: String) -> Resource:
	return CLASSES.get(class_id.to_lower())


static func all_classes() -> Array:
	var out: Array = []
	for cid in ORDER:
		out.append(CLASSES[cid])
	return out


## "ok", or "inventory_full" when the player's own (non-kit) equipment would
## not fit into the inventory during a class change.
static func can_change_class(player: Node) -> String:
	var equip := player.get_node(^"Equipment")
	var inv := player.get_node_or_null(^"Inventory")
	if inv == null:
		return "ok"
	var own := 0
	for s in equip.get(&"equipped"):
		if not equip.get(&"kit_slots").has(s):
			own += 1
	return "ok" if own <= int(inv.call(&"free_slots")) else "inventory_full"


## Applies class stats, starting equipment, skills, speeds and tunic colour.
## Keeps level/EXP (stat points are refunded by Attributes.set_class).
## V5: free class-kit items are replaced; equipment the player found or
## bought goes back into the inventory (refused if it would not fit).
static func apply_class(player: Node, class_id: String) -> bool:
	var data = get_class_data(class_id)
	if data == null or player == null:
		return false
	if can_change_class(player) != "ok":
		return false
	var attrs := player.get_node(^"Attributes")
	var equip := player.get_node(^"Equipment")
	var inv := player.get_node_or_null(^"Inventory")
	var kit: Dictionary = equip.get(&"kit_slots")
	var equipped: Dictionary = equip.get(&"equipped")
	for slot in equipped.keys():
		var it: Resource = equipped[slot]
		if inv != null and not kit.has(slot):
			inv.call(&"add_item", it.id, 1)
	attrs.call(&"set_class", data)
	equip.call(&"unequip_all")
	for iid in data.starting_items:
		var it = Db.get_item(iid)
		if it != null and equip.call(&"equip", it, 999):
			kit[equip.call(&"target_slot_for_equipped", it)] = true
	var skills := player.get_node_or_null(^"Skills")
	if skills != null:
		skills.call(&"load_skills", data.skills)
	player.set(&"walk_speed", data.walk_speed)
	player.set(&"run_speed", data.run_speed)
	var model := player.get_node(^"Model")
	model.call(&"setup_knight_rig", Color(0.86, 0.68, 0.55), Color(0.25, 0.17, 0.1), data.tunic_color)
	attrs.call(&"recalculate")
	attrs.call(&"restore_full")
	return true
