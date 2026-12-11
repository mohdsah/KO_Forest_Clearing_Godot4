class_name QuestManager
extends Node
## V6: the player's quest log (node "Quests" on the PlayerCharacter).
## States per quest: locked / available / active / ready / done.
##   accept -> active -> (objectives done) ready -> turn_in -> done
##   (repeatable quests go back to available after the turn-in)
## Hooks into existing systems - no duplicates:
##   kill    <- BaseMonster._on_died (V4, once per death) -> on_monster_killed()
##   collect <- InventoryManager.changed (V5) - progress = items in the bag
##   talk    <- NPC.open_for -> on_npc_talked()
##   reach   <- QuestLocation area -> on_location_reached()
## Rewards are granted exactly once: the quest leaves `active` and is recorded
## in `completed` BEFORE anything is paid out. Items that do not fit go to
## `pending_rewards` (claim later from the quest window) - never deleted.

signal changed
signal quest_accepted(quest_id: String)
signal quest_ready(quest_id: String)
signal quest_turned_in(quest_id: String)
signal quest_abandoned(quest_id: String)
signal notice(text: String)

const Db = preload("res://characters/quests/quest_database.gd")
const ItemDb = preload("res://characters/equipment/item_database.gd")
const LootDropScript = preload("res://gameplay/loot/loot_drop.gd")

## quest id -> {"progress": [int per objective], "ready": bool}
var active: Dictionary = {}
## quest id -> times turned in
var completed: Dictionary = {}
## free-form flags (e.g. "declined:herb_collection"); saved
var flags: Dictionary = {}
## [{"quest": id, "id": item id, "qty": n}]
var pending_rewards: Array = []
var _rng := RandomNumberGenerator.new()
var _inv: Node
var _attrs: Node


func _ready() -> void:
	_rng.randomize()
	_inv = get_parent().get_node_or_null(^"Inventory")
	_attrs = get_parent().get_node_or_null(^"Attributes")
	if _inv != null:
		_inv.connect(&"changed", _recount_collect)


# ------------------------------------------------------------------ state
## "unknown", "locked", "available", "active", "ready" or "done".
func get_state(qid: String) -> String:
	var q: Resource = Db.get_quest(qid)
	if q == null:
		return "unknown"
	if active.has(qid):
		return "ready" if active[qid]["ready"] else "active"
	if completed.has(qid) and not q.repeatable:
		return "done"
	return "available" if can_accept(qid) == "ok" else "locked"


## "ok" or why not: unknown, active, done, level, prereq.
func can_accept(qid: String) -> String:
	var q: Resource = Db.get_quest(qid)
	if q == null:
		return "unknown"
	if active.has(qid):
		return "active"
	if completed.has(qid) and not q.repeatable:
		return "done"
	for p in q.prerequisites:
		if not completed.has(p):
			return "prereq"
	if _level() < q.required_level:
		return "level"
	return "ok"


func _level() -> int:
	return int(_attrs.get(&"level")) if _attrs != null else 1


func _class_id() -> String:
	return String(_attrs.call(&"get_class_id")) if _attrs != null else ""


func is_ready(qid: String) -> bool:
	return active.has(qid) and active[qid]["ready"]


func progress_of(qid: String, i: int) -> int:
	if not active.has(qid):
		return Db.get_quest(qid).objective_count(i) if completed.has(qid) else 0
	return int(active[qid]["progress"][i])


func active_ids() -> Array:
	var out: Array = []
	for qid in Db.ORDER:
		if active.has(qid):
			out.append(qid)
	return out


func completed_ids() -> Array:
	var out: Array = []
	for qid in Db.ORDER:
		if completed.has(qid):
			out.append(qid)
	return out


func available_ids() -> Array:
	var out: Array = []
	for qid in Db.ORDER:
		if get_state(qid) == "available":
			out.append(qid)
	return out


## Quests an NPC offers right now (available) or would offer at a higher
## level / after prerequisites (locked) - for dialogue choices.
func offered_by(npc_id: String) -> Array:
	var out: Array = []
	for qid in Db.ORDER:
		var q: Resource = Db.get_quest(qid)
		if q.giver_npc_id == npc_id and get_state(qid) in ["available", "locked"]:
			if get_state(qid) == "available" or can_accept(qid) == "level":
				out.append(qid)
	return out


## "?" a quest can be handed in here, "!" a quest is available, "…" one of
## this NPC's quests is in progress, "" nothing.
func marker_for(npc_id: String) -> String:
	var m := ""
	for qid in Db.ORDER:
		var q: Resource = Db.get_quest(qid)
		var st := get_state(qid)
		if st == "ready" and q.turn_in_npc() == npc_id:
			return "?"
		if st == "available" and q.giver_npc_id == npc_id:
			m = "!"
		elif st == "active" and q.turn_in_npc() == npc_id and m == "":
			m = "…"
	return m


# ----------------------------------------------------------------- actions
func accept(qid: String) -> String:
	var why := can_accept(qid)
	if why != "ok":
		return why
	var q: Resource = Db.get_quest(qid)
	var prog: Array = []
	for i in q.objectives.size():
		prog.append(0)
	active[qid] = {"progress": prog, "ready": false}
	flags.erase("declined:" + qid)
	_recount_collect(false)
	_update_ready(qid, false)
	quest_accepted.emit(qid)
	notice.emit("Quest accepted: %s" % q.title)
	changed.emit()
	return "ok"


func decline(qid: String) -> void:
	if Db.exists(qid) and not active.has(qid):
		flags["declined:" + qid] = true
		changed.emit()


## Cancel an active quest (progress is lost, collected items stay in the bag).
func abandon(qid: String) -> bool:
	if not active.has(qid):
		return false
	active.erase(qid)
	quest_abandoned.emit(qid)
	notice.emit("Quest abandoned: %s" % Db.get_quest(qid).title)
	changed.emit()
	return true


# ------------------------------------------------------------------- hooks
## From BaseMonster._on_died (once per death). `pos` = where quest drops land.
func on_monster_killed(monster_type: String, pos := Vector3.INF) -> void:
	var touched := false
	for qid in active.keys():
		var q: Resource = Db.get_quest(qid)
		for i in q.objectives.size():
			var o: Dictionary = q.objectives[i]
			var t := str(o.get("type", ""))
			if t == "kill" and Array(o.get("targets", [])).has(monster_type):
				var cnt: int = q.objective_count(i)
				if int(active[qid]["progress"][i]) < cnt:
					active[qid]["progress"][i] = int(active[qid]["progress"][i]) + 1
					touched = true
					_update_ready(qid)
			elif t == "collect" and Array(o.get("drop_from", [])).has(monster_type) and pos != Vector3.INF:
				_maybe_quest_drop(str(o.get("item", "")), q.objective_count(i), float(o.get("drop_chance", 0.5)), pos)
	if touched:
		changed.emit()


func _maybe_quest_drop(item_id: String, needed: int, chance: float, pos: Vector3) -> void:
	var have: int = _inv.call(&"count", item_id) if _inv != null else 0
	for l in get_tree().get_nodes_in_group(&"loot"):
		if l.get(&"item_id") == item_id and not l.get(&"taken"):
			have += int(l.get(&"qty"))
	if have >= needed or _rng.randf() >= chance:
		return
	var parent: Node = get_tree().get_first_node_in_group(&"loot_root")
	if parent == null:
		return
	LootDropScript.spawn(parent, pos + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8)), item_id, 1, 0)


## From NPC interaction. Returns the lines the NPC says for talk objectives.
func on_npc_talked(npc_id: String) -> PackedStringArray:
	var lines := PackedStringArray()
	var touched := false
	for qid in active.keys():
		var q: Resource = Db.get_quest(qid)
		for i in q.objectives.size():
			var o: Dictionary = q.objectives[i]
			if str(o.get("type", "")) == "talk" and str(o.get("npc", "")) == npc_id and int(active[qid]["progress"][i]) < 1:
				active[qid]["progress"][i] = 1
				touched = true
				if str(o.get("line", "")) != "":
					lines.append(str(o["line"]))
				notice.emit("%s: %s" % [q.title, str(o.get("text", "Talked"))])
				_update_ready(qid)
	if touched:
		changed.emit()
	set_meta(&"last_talk_lines", lines)
	return lines


func on_location_reached(location_id: String) -> void:
	var touched := false
	for qid in active.keys():
		var q: Resource = Db.get_quest(qid)
		for i in q.objectives.size():
			var o: Dictionary = q.objectives[i]
			if str(o.get("type", "")) == "reach" and str(o.get("location", "")) == location_id and int(active[qid]["progress"][i]) < 1:
				active[qid]["progress"][i] = 1
				touched = true
				notice.emit("%s: %s" % [q.title, str(o.get("text", "Location reached"))])
				_update_ready(qid)
	if touched:
		changed.emit()


func _recount_collect(emit := true) -> void:
	if _inv == null:
		return
	var touched := false
	for qid in active.keys():
		var q: Resource = Db.get_quest(qid)
		for i in q.objectives.size():
			var o: Dictionary = q.objectives[i]
			if str(o.get("type", "")) == "collect":
				var n: int = mini(int(_inv.call(&"count", str(o.get("item", "")))), q.objective_count(i))
				if n != int(active[qid]["progress"][i]):
					active[qid]["progress"][i] = n
					touched = true
		if touched:
			_update_ready(qid, emit)
	if touched and emit:
		changed.emit()


func _update_ready(qid: String, announce := true) -> void:
	var q: Resource = Db.get_quest(qid)
	var done := true
	for i in q.objectives.size():
		if int(active[qid]["progress"][i]) < q.objective_count(i):
			done = false
	var was: bool = active[qid]["ready"]
	active[qid]["ready"] = done
	if done and not was and announce:
		quest_ready.emit(qid)
		notice.emit("Quest complete: %s - return to %s" % [q.title, Db.npc_name(q.turn_in_npc())])


# ------------------------------------------------------------------ turn in
## Hands the quest in. {"result": "ok"|"not_active"|"not_ready"|"wrong_npc"|
## "missing_items", "pending": n items that went to pending rewards,
## "exp": n, "gold": n, "items": [...]}.
func turn_in(qid: String, npc_id := "") -> Dictionary:
	var q: Resource = Db.get_quest(qid)
	if q == null or not active.has(qid):
		return {"result": "not_active"}
	if npc_id != "" and npc_id != q.turn_in_npc():
		return {"result": "wrong_npc"}
	_recount_collect(false)
	_update_ready(qid, false)
	if not active[qid]["ready"]:
		return {"result": "not_ready"}
	# Take the collected items (all-or-nothing check first).
	for i in q.objectives.size():
		var o: Dictionary = q.objectives[i]
		if str(o.get("type", "")) == "collect" and bool(o.get("consume", true)):
			if int(_inv.call(&"count", str(o["item"]))) < q.objective_count(i):
				return {"result": "missing_items"}
	for i in q.objectives.size():
		var o: Dictionary = q.objectives[i]
		if str(o.get("type", "")) == "collect" and bool(o.get("consume", true)):
			_inv.call(&"remove_item", str(o["item"]), q.objective_count(i))
	# Record completion BEFORE paying: a second call finds nothing to pay.
	active.erase(qid)
	completed[qid] = int(completed.get(qid, 0)) + 1
	var items: Array = q.rewards_for(_class_id())
	if q.reward_gold > 0 and _inv != null:
		_inv.call(&"add_gold", q.reward_gold)
	var pend := 0
	for r in items:
		if not ItemDb.exists(r["id"]):
			continue
		var added: int = _inv.call(&"add_item", r["id"], r["qty"]) if _inv != null else 0
		if added < int(r["qty"]):
			pending_rewards.append({"quest": qid, "id": r["id"], "qty": int(r["qty"]) - added})
			pend += int(r["qty"]) - added
	if q.reward_exp > 0 and _attrs != null:
		_attrs.call(&"add_exp", q.reward_exp)
	quest_turned_in.emit(qid)
	notice.emit("Quest turned in: %s  (+%d EXP, +%d gold)" % [q.title, q.reward_exp, q.reward_gold])
	if pend > 0:
		notice.emit("Inventory full: %d reward item(s) kept - claim them in the Quest window (L)" % pend)
	changed.emit()
	return {"result": "ok", "pending": pend, "exp": q.reward_exp, "gold": q.reward_gold, "items": items}


## Tries to move pending reward items into the bag. Returns how many moved.
func claim_pending() -> int:
	var moved := 0
	var keep: Array = []
	for p in pending_rewards:
		var added: int = _inv.call(&"add_item", p["id"], p["qty"]) if _inv != null else 0
		moved += added
		if added < int(p["qty"]):
			keep.append({"quest": p["quest"], "id": p["id"], "qty": int(p["qty"]) - added})
	pending_rewards = keep
	if moved > 0:
		notice.emit("Claimed %d reward item(s)" % moved)
	elif not keep.is_empty():
		notice.emit("Inventory full - make room to claim your rewards")
	changed.emit()
	return moved


func pending_count() -> int:
	var n := 0
	for p in pending_rewards:
		n += int(p["qty"])
	return n


# ------------------------------------------------------------------- texts
func objective_text(qid: String, i: int) -> String:
	var q: Resource = Db.get_quest(qid)
	var o: Dictionary = q.objectives[i]
	var cnt: int = q.objective_count(i)
	var have: int = progress_of(qid, i)
	var base := str(o.get("text", ""))
	match str(o.get("type", "")):
		"kill":
			var names := PackedStringArray()
			for t in o.get("targets", []):
				names.append(Db.monster_name(str(t)))
			if base == "":
				base = "Slay " + " / ".join(names)
			return "%s  %d/%d" % [base, have, cnt]
		"collect":
			var it: Resource = ItemDb.get_item(str(o.get("item", "")))
			return "%s (%s)  %d/%d" % [base, it.display_name if it else "?", have, cnt]
		_:
			return "%s  %s" % [base, "✓" if have >= cnt else "…"]


# -------------------------------------------------------------------- save
func to_dict() -> Dictionary:
	var act := {}
	for qid in active:
		act[qid] = {"progress": active[qid]["progress"].duplicate()}
	return {"active": act, "completed": completed.duplicate(), "flags": flags.duplicate(), "pending": pending_rewards.duplicate(true)}


## Validated load (call after the inventory is loaded). Unknown quest ids,
## bad progress values and unknown pending items are dropped/clamped. Returns
## the number of dropped entries.
func from_dict(d: Dictionary) -> int:
	active.clear()
	completed.clear()
	flags.clear()
	pending_rewards.clear()
	var dropped := 0
	var comp = d.get("completed", {})
	if comp is Dictionary:
		for qid in comp:
			var n = comp[qid]
			if Db.exists(str(qid)) and (n is int or n is float) and int(n) > 0:
				completed[str(qid)] = int(n)
			else:
				dropped += 1
	var act = d.get("active", {})
	if act is Dictionary:
		for qid in act:
			var q: Resource = Db.get_quest(str(qid))
			var e = act[qid]
			if q == null or not (e is Dictionary) or (completed.has(str(qid)) and not q.repeatable):
				dropped += 1
				continue
			var prog: Array = []
			var src = e.get("progress", [])
			for i in q.objectives.size():
				var v = src[i] if src is Array and i < src.size() else 0
				prog.append(clampi(int(v) if (v is int or v is float) else 0, 0, q.objective_count(i)))
			active[str(qid)] = {"progress": prog, "ready": false}
	var fl = d.get("flags", {})
	if fl is Dictionary:
		for k in fl:
			flags[str(k)] = fl[k]
	var pend = d.get("pending", [])
	if pend is Array:
		for p in pend:
			if p is Dictionary and ItemDb.exists(str(p.get("id", ""))) and int(p.get("qty", 0)) > 0:
				pending_rewards.append({"quest": str(p.get("quest", "")), "id": str(p["id"]), "qty": int(p["qty"])})
			else:
				dropped += 1
	_recount_collect(false)
	for qid in active:
		_update_ready(qid, false)
	changed.emit()
	return dropped
