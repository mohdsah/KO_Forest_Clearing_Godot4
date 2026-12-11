class_name NPCData
extends Resource
## V6: data for one NPC (gameplay/npc/data/<id>.tres). The NPC scene
## (gameplay/npc/NPC.tscn) reads it for name, look, dialogue and shop.
## Which quests an NPC gives / takes back is defined in the quests
## (QuestData.giver_npc_id / turn_in_npc_id), so it stays in one place.

enum Type { QUEST_GIVER, MERCHANT, BLACKSMITH, GUARD, GENERAL }
const TYPE_NAMES := ["Quest Giver", "Merchant", "Blacksmith", "Village Guard", "Villager"]

@export var id := "npc"
@export var display_name := "Villager"
@export var title := ""
@export var npc_type: Type = Type.GENERAL
## Dialogue shown when the player talks to the NPC (one page per line).
@export var greeting: PackedStringArray = PackedStringArray(["Hello, traveller."])
## Short lines said over the head now and then.
@export var idle_lines: PackedStringArray = PackedStringArray()
@export var interact_range := 3.5
@export_group("Look")
@export var skin := Color(0.86, 0.68, 0.55)
@export var hair := Color(0.25, 0.17, 0.1)
@export var tunic := Color(0.3, 0.33, 0.42)
## Placeholder kinds from equipment_meshes.gd ("" = none).
@export var head_item := ""
@export var right_hand_item := ""
@export var left_hand_item := ""
@export var item_tint := Color.WHITE
@export_group("Shop")
## Items for sale (empty = no shop).
@export var stock: PackedStringArray = PackedStringArray()
## Merchant behaviour from V5: a click opens the shop straight away.
@export var opens_shop_directly := false


func type_name() -> String:
	return TYPE_NAMES[npc_type]


func has_shop() -> bool:
	return not stock.is_empty()
