class_name ItemDatabase
extends RefCounted
## Demo item catalogue (id -> EquipmentItem). Add an item: create a .tres in
## characters/equipment/items/ and list it here.

const ITEMS := {
	"helmet_knight": preload("res://characters/equipment/items/helmet_knight.tres"),
	"helmet_cap": preload("res://characters/equipment/items/helmet_cap.tres"),
	"armor_plate": preload("res://characters/equipment/items/armor_plate.tres"),
	"armor_leather": preload("res://characters/equipment/items/armor_leather.tres"),
	"sword_long": preload("res://characters/equipment/items/sword_long.tres"),
	"greatsword": preload("res://characters/equipment/items/greatsword.tres"),
	"axe_battle": preload("res://characters/equipment/items/axe_battle.tres"),
	"mace": preload("res://characters/equipment/items/mace.tres"),
	"shield_kite": preload("res://characters/equipment/items/shield_kite.tres"),
	"shield_round": preload("res://characters/equipment/items/shield_round.tres"),
	"cape_red": preload("res://characters/equipment/items/cape_red.tres"),
	"cape_blue": preload("res://characters/equipment/items/cape_blue.tres"),
	"staff_oak": preload("res://characters/equipment/items/staff_oak.tres"),
	"robe_mage": preload("res://characters/equipment/items/robe_mage.tres"),
	"robe_priest": preload("res://characters/equipment/items/robe_priest.tres"),
}


static func get_item(id: String) -> Resource:
	return ITEMS.get(id)


static func items_for_slot(slot: int) -> Array:
	var out: Array = []
	for id in ITEMS:
		if ITEMS[id].slot == slot:
			out.append(ITEMS[id])
	return out
