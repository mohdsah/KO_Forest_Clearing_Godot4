class_name ItemDatabase
extends RefCounted
## Item catalogue (id -> ItemData / EquipmentItem). V5 adds consumables,
## quest and misc items. Add an item: create a .tres (equipment in
## characters/equipment/items/, other items in characters/items/data/) and list
## it here. The list is explicit (not a folder scan) so it also works in
## exported Android builds.

const ITEMS := {
	# Equipment (V3/V4)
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
	# Equipment (V5)
	"dagger_steel": preload("res://characters/equipment/items/dagger_steel.tres"),
	"rune_blade": preload("res://characters/equipment/items/rune_blade.tres"),
	"staff_crystal": preload("res://characters/equipment/items/staff_crystal.tres"),
	"gloves_leather": preload("res://characters/equipment/items/gloves_leather.tres"),
	"gloves_gauntlet": preload("res://characters/equipment/items/gloves_gauntlet.tres"),
	"boots_leather": preload("res://characters/equipment/items/boots_leather.tres"),
	"boots_iron": preload("res://characters/equipment/items/boots_iron.tres"),
	"earring_garnet": preload("res://characters/equipment/items/earring_garnet.tres"),
	"necklace_sage": preload("res://characters/equipment/items/necklace_sage.tres"),
	"ring_power": preload("res://characters/equipment/items/ring_power.tres"),
	"ring_wisdom": preload("res://characters/equipment/items/ring_wisdom.tres"),
	"belt_leather": preload("res://characters/equipment/items/belt_leather.tres"),
	"belt_warlord": preload("res://characters/equipment/items/belt_warlord.tres"),
	# Consumables, quest and misc items (V5)
	"potion_hp_small": preload("res://characters/items/data/potion_hp_small.tres"),
	"potion_hp_large": preload("res://characters/items/data/potion_hp_large.tres"),
	"potion_mp_small": preload("res://characters/items/data/potion_mp_small.tres"),
	"potion_mp_large": preload("res://characters/items/data/potion_mp_large.tres"),
	"wolf_fang": preload("res://characters/items/data/wolf_fang.tres"),
	"kekoon_silk": preload("res://characters/items/data/kekoon_silk.tres"),
	"bandicoot_hide": preload("res://characters/items/data/bandicoot_hide.tres"),
	"bulture_feather": preload("res://characters/items/data/bulture_feather.tres"),
	"werewolf_claw": preload("res://characters/items/data/werewolf_claw.tres"),
	# V6 quest items
	"moonleaf_herb": preload("res://characters/items/data/moonleaf_herb.tres"),
	"lost_supplies": preload("res://characters/items/data/lost_supplies.tres"),
}


static func get_item(id: String) -> Resource:
	return ITEMS.get(id)


static func exists(id: String) -> bool:
	return ITEMS.has(id)


static func all_ids() -> Array:
	return ITEMS.keys()


## Equipment that goes into `slot` (V3 API, used by the status panel).
static func items_for_slot(slot: int) -> Array:
	var out: Array = []
	for id in ITEMS:
		var it: Resource = ITEMS[id]
		if it.is_equipment() and it.slot == slot:
			out.append(it)
	return out
