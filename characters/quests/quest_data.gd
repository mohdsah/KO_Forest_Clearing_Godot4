class_name QuestData
extends Resource
## V6: one quest (characters/quests/data/<id>.tres).
## Objectives (Array of Dictionary), by "type":
##   kill:    {"type": "kill", "targets": ["kekoon", ...], "count": 3, "text": "..."}
##            targets = monster types from gameplay/monster_database.gd
##   collect: {"type": "collect", "item": "moonleaf_herb", "count": 5, "consume": true,
##             "drop_from": ["bandicoot"], "drop_chance": 0.6, "text": "..."}
##            progress = how many the player HAS (V5 inventory); optional quest
##            drops from listed monster types while the quest is active
##   talk:    {"type": "talk", "npc": "blacksmith_brom", "line": "what the NPC says", "text": "..."}
##   reach:   {"type": "reach", "location": "old_shrine", "text": "..."}
##            location ids: VillageLayout.quest_locations()
## Rewards: EXP, gold, items (all classes) + class items (per class id).

const TYPES := ["kill", "collect", "talk", "reach"]

@export var id := "quest"
@export var title := "Quest"
@export_multiline var description := ""
@export var giver_npc_id := ""
## NPC to hand the quest in to ("" = the giver).
@export var turn_in_npc_id := ""
@export var required_level := 1
@export var prerequisites: PackedStringArray = PackedStringArray()
@export var repeatable := false
@export var objectives: Array[Dictionary] = []
@export_group("Rewards")
@export var reward_exp := 0
@export var reward_gold := 0
## [{"id": "potion_hp_small", "qty": 3}, ...]
@export var reward_items: Array[Dictionary] = []
## {"warrior": [{"id": "rune_blade", "qty": 1}], ...}
@export var class_reward_items: Dictionary = {}
@export_group("Dialogue")
@export var offer_text: PackedStringArray = PackedStringArray()
@export var progress_text := "Come back when it is done."
@export var complete_text: PackedStringArray = PackedStringArray(["Well done!"])


func turn_in_npc() -> String:
	return turn_in_npc_id if turn_in_npc_id != "" else giver_npc_id


func objective_count(i: int) -> int:
	var o: Dictionary = objectives[i]
	return maxi(1, int(o.get("count", 1)))


## Reward items for a class (common + class specific).
func rewards_for(class_id: String) -> Array:
	var out: Array = []
	for r in reward_items:
		out.append({"id": str(r.get("id", "")), "qty": maxi(1, int(r.get("qty", 1)))})
	var extra = class_reward_items.get(class_id, [])
	if extra is Array:
		for r in extra:
			out.append({"id": str(r.get("id", "")), "qty": maxi(1, int(r.get("qty", 1)))})
	return out
