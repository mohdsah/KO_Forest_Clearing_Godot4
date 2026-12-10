class_name EquipmentItem
extends Resource
## One piece of equipment (data only). Visual source, in priority order:
##   1. `scene`  - PackedScene (e.g. an imported GLB) instanced on the socket
##   2. `mesh`   - any Mesh (uses its own materials)
##   3. `placeholder_kind` - procedural stand-in from equipment_meshes.gd
## So real art can replace placeholders without touching the character scene.

enum Slot { HEAD, BODY, RIGHT_HAND, LEFT_HAND, BACK }
const SLOT_NAMES := ["Head", "Body", "RightHand", "LeftHand", "Back"]

@export var id := "item"
@export var display_name := "Item"
@export var slot: Slot = Slot.RIGHT_HAND
## Two-handed weapons also occupy LEFT_HAND (the shield is removed).
@export var two_handed := false
@export_group("Visual")
@export var placeholder_kind := ""
@export var mesh: Mesh
@export var scene: PackedScene
@export var tint := Color.WHITE
@export var offset := Transform3D.IDENTITY
@export_group("Bonuses")
@export var strength := 0
@export var dexterity := 0
@export var intelligence := 0
@export var health := 0
@export var attack := 0.0
@export var defense := 0.0
@export var max_hp := 0.0
@export var max_mp := 0.0
@export var required_level := 1


func socket_name() -> String:
	return SLOT_NAMES[slot]


func bonuses() -> Dictionary:
	return {"strength": strength, "dexterity": dexterity, "intelligence": intelligence, "health": health,
		"attack": attack, "defense": defense, "max_hp": max_hp, "max_mp": max_mp}
