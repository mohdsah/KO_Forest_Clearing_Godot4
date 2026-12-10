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


## Applies class stats, starting equipment, skills, speeds and tunic colour.
## Keeps level/EXP (stat points are refunded by Attributes.set_class).
static func apply_class(player: Node, class_id: String) -> bool:
	var data = get_class_data(class_id)
	if data == null or player == null:
		return false
	var attrs := player.get_node(^"Attributes")
	var equip := player.get_node(^"Equipment")
	attrs.call(&"set_class", data)
	for slot in Item.SLOT_NAMES.size():
		equip.call(&"unequip", slot)
	for iid in data.starting_items:
		var it = Db.get_item(iid)
		if it != null:
			equip.call(&"equip", it, 999)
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
