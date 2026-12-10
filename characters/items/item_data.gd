class_name ItemData
extends Resource
## V5: base data for every item (equipment, potions, quest and misc items).
## EquipmentItem extends this with slot + 3D visual. Icons are generated
## procedurally from `icon_kind` + `icon_color` (item_icons.gd) unless an
## `icon` texture is assigned.

enum Type { WEAPON, ARMOR, HELMET, SHIELD, GLOVES, BOOTS, ACCESSORY, HP_POTION, MP_POTION, QUEST, MISC }
enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }

const TYPE_NAMES := ["Weapon", "Armor", "Helmet", "Shield", "Gloves", "Boots", "Accessory", "HP Potion", "MP Potion", "Quest Item", "Miscellaneous"]
const RARITY_NAMES := ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
const RARITY_COLORS := [Color(0.92, 0.9, 0.86), Color(0.35, 0.9, 0.35), Color(0.35, 0.6, 1.0), Color(0.75, 0.4, 1.0), Color(1.0, 0.6, 0.15)]

@export var id := "item"
@export var display_name := "Item"
@export_multiline var description := ""
@export var item_type: Type = Type.MISC
@export var rarity: Rarity = Rarity.COMMON
@export var max_stack := 1
@export var buy_price := 0
## 0 = the vendor will not buy it (quest items).
@export var sell_price := 0
@export var required_level := 1
## Empty = every class. Otherwise class ids, e.g. ["warrior", "rogue"].
@export var allowed_classes: PackedStringArray = PackedStringArray()
@export_group("Icon")
@export var icon: Texture2D
@export var icon_kind := ""
@export var icon_color := Color(0.75, 0.75, 0.78)
@export_group("Bonuses")
@export var strength := 0
@export var dexterity := 0
@export var intelligence := 0
@export var health := 0
@export var attack := 0.0
@export var defense := 0.0
@export var max_hp := 0.0
@export var max_mp := 0.0
@export var magic_power := 0.0
@export_group("Consumable")
@export var restore_hp := 0.0
@export var restore_mp := 0.0
## Shared cooldown per potion type (HP or MP), seconds.
@export var use_cooldown := 0.0


func is_equipment() -> bool:
	return false


func is_potion() -> bool:
	return item_type == Type.HP_POTION or item_type == Type.MP_POTION


func is_stackable() -> bool:
	return max_stack > 1


func type_name() -> String:
	return TYPE_NAMES[item_type]


func rarity_name() -> String:
	return RARITY_NAMES[rarity]


func rarity_color() -> Color:
	return RARITY_COLORS[rarity]


func class_allowed(class_id: String) -> bool:
	return allowed_classes.is_empty() or allowed_classes.has(class_id)


func bonuses() -> Dictionary:
	return {"strength": strength, "dexterity": dexterity, "intelligence": intelligence, "health": health,
		"attack": attack, "defense": defense, "max_hp": max_hp, "max_mp": max_mp, "magic_power": magic_power}


## Human-readable non-zero bonuses, e.g. ["+12 Attack", "+2 Strength"].
func bonus_lines() -> PackedStringArray:
	var names := {"attack": "Attack", "defense": "Defence", "magic_power": "Magic power", "max_hp": "Max HP", "max_mp": "Max MP",
		"strength": "Strength", "dexterity": "Dexterity", "intelligence": "Intelligence", "health": "Health"}
	var out := PackedStringArray()
	var b := bonuses()
	for k in names:
		var v = b[k]
		if v != 0:
			out.append("%s%d %s" % ["+" if v > 0 else "", int(v), names[k]])
	return out
