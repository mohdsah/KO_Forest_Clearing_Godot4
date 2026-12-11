class_name QuestDatabase
extends RefCounted
## V6: quest catalogue + validation against the real item, monster, NPC and
## location ids (explicit preload list - works in exported builds).

const ItemDb = preload("res://characters/equipment/item_database.gd")
const MonsterDb = preload("res://gameplay/monster_database.gd")
const VillageLayout = preload("res://maps/forest_clearing/Village/village_layout.gd")

const QUESTS := {
	"forest_patrol": preload("res://characters/quests/data/forest_patrol.tres"),
	"herb_collection": preload("res://characters/quests/data/herb_collection.tres"),
	"lost_supplies": preload("res://characters/quests/data/lost_supplies.tres"),
	"village_messenger": preload("res://characters/quests/data/village_messenger.tres"),
	"shrine_scouting": preload("res://characters/quests/data/shrine_scouting.tres"),
	"forest_guardian": preload("res://characters/quests/data/forest_guardian.tres"),
	"wolf_culling": preload("res://characters/quests/data/wolf_culling.tres"),
}
## Display order in lists.
const ORDER := ["forest_patrol", "herb_collection", "village_messenger", "lost_supplies", "shrine_scouting", "forest_guardian", "wolf_culling"]
const NPC_IDS := ["elder_maren", "merchant_aldric", "blacksmith_brom", "guard_tomas", "villager_lina"]
const NPC_DATA := {
	"elder_maren": preload("res://gameplay/npc/data/elder_maren.tres"),
	"merchant_aldric": preload("res://gameplay/npc/data/merchant_aldric.tres"),
	"blacksmith_brom": preload("res://gameplay/npc/data/blacksmith_brom.tres"),
	"guard_tomas": preload("res://gameplay/npc/data/guard_tomas.tres"),
	"villager_lina": preload("res://gameplay/npc/data/villager_lina.tres"),
}


static func get_quest(id: String) -> Resource:
	return QUESTS.get(id)


static func exists(id: String) -> bool:
	return QUESTS.has(id)


static func all_ids() -> Array:
	return ORDER.duplicate()


static func npc_name(npc_id: String) -> String:
	var d: Resource = NPC_DATA.get(npc_id)
	return d.display_name if d != null else npc_id


## Human-readable target names for objective texts.
static func monster_name(mtype: String) -> String:
	var st: Resource = MonsterDb.get_stats(mtype)
	return st.display_name if st != null else mtype


## Returns a list of problems ([] = every id used by quests is real).
static func validate() -> PackedStringArray:
	var out := PackedStringArray()
	var locations := VillageLayout.quest_locations()
	for qid in QUESTS:
		var q: Resource = QUESTS[qid]
		if q.id != qid:
			out.append("%s: id mismatch" % qid)
		if not NPC_DATA.has(q.giver_npc_id) or not NPC_DATA.has(q.turn_in_npc()):
			out.append("%s: unknown NPC" % qid)
		for p in q.prerequisites:
			if not QUESTS.has(p):
				out.append("%s: unknown prerequisite %s" % [qid, p])
		if q.objectives.is_empty():
			out.append("%s: no objectives" % qid)
		for o in q.objectives:
			match str(o.get("type", "")):
				"kill":
					for t in o.get("targets", []):
						if not MonsterDb.STATS.has(str(t)):
							out.append("%s: unknown monster %s" % [qid, t])
				"collect":
					if not ItemDb.exists(str(o.get("item", ""))):
						out.append("%s: unknown item %s" % [qid, o.get("item")])
					for t in o.get("drop_from", []):
						if not MonsterDb.STATS.has(str(t)):
							out.append("%s: unknown drop monster %s" % [qid, t])
				"talk":
					if not NPC_DATA.has(str(o.get("npc", ""))):
						out.append("%s: unknown talk NPC %s" % [qid, o.get("npc")])
				"reach":
					if not locations.has(str(o.get("location", ""))):
						out.append("%s: unknown location %s" % [qid, o.get("location")])
				_:
					out.append("%s: bad objective type %s" % [qid, o.get("type")])
		var all_rewards: Array = q.reward_items.duplicate()
		for c in q.class_reward_items:
			all_rewards.append_array(q.class_reward_items[c])
		for r in all_rewards:
			if not ItemDb.exists(str(r.get("id", ""))):
				out.append("%s: unknown reward item %s" % [qid, r.get("id")])
	return out
