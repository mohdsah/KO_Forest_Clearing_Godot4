class_name EquipmentItem
extends "res://characters/items/item_data.gd"
## One piece of equipment. V5: extends ItemData (description, rarity, icon,
## prices, class restrictions, bonuses live there).
## Visual source, in priority order:
##   1. `scene`  - PackedScene (e.g. an imported GLB) instanced on the socket
##   2. `mesh`   - any Mesh (uses its own materials)
##   3. `placeholder_kind` - procedural stand-in from equipment_meshes.gd
## So real art can replace placeholders without touching the character scene.

## V3 slots 0-4 have model sockets. V5 slots 5-11 change stats only (the
## procedural knight has no hand/feet/jewellery sockets).
enum Slot { HEAD, BODY, RIGHT_HAND, LEFT_HAND, BACK, GLOVES, BOOTS, EARRING, NECKLACE, RING_1, RING_2, BELT }
## Socket names of the visual slots (V3 API - unchanged).
const SLOT_NAMES := ["Head", "Body", "RightHand", "LeftHand", "Back"]
## Every equipment slot (V5) - also the keys used in the save file.
const ALL_SLOT_NAMES := ["Head", "Body", "RightHand", "LeftHand", "Back", "Gloves", "Boots", "Earring", "Necklace", "Ring1", "Ring2", "Belt"]
const SLOT_LABELS := ["Helmet", "Chest Armor", "Main Hand", "Off Hand", "Cape", "Gloves", "Boots", "Earrings", "Necklace", "Ring 1", "Ring 2", "Belt"]

@export var slot: Slot = Slot.RIGHT_HAND
## Two-handed weapons also occupy LEFT_HAND (the shield is removed).
@export var two_handed := false
@export_group("Visual")
@export var placeholder_kind := ""
@export var mesh: Mesh
@export var scene: PackedScene
@export var tint := Color.WHITE
@export var offset := Transform3D.IDENTITY


func is_equipment() -> bool:
	return true


static func has_socket(s: int) -> bool:
	return s < SLOT_NAMES.size()


func socket_name() -> String:
	return SLOT_NAMES[slot] if has_socket(slot) else ""


## Slots this item may go into (rings fit either ring slot).
func fits_slots() -> Array:
	if slot == Slot.RING_1 or slot == Slot.RING_2:
		return [Slot.RING_1, Slot.RING_2]
	return [slot]
