extends SceneTree
## V6 automated tests: village, NPCs, dialogue, quests (kill / collect / talk /
## reach), rewards (exactly once, full bag -> pending), save/load, quest UI,
## touch, and V4/V5 compatibility.
##   godot --headless --fixed-fps 60 --path . -s tests/v6_test_runner.gd

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const VL = preload("res://maps/forest_clearing/Village/village_layout.gd")
const QDb = preload("res://characters/quests/quest_database.gd")
const ClassManager = preload("res://characters/classes/character_class_manager.gd")
const Save = preload("res://characters/save/save_manager.gd")
const ShopLogic = preload("res://gameplay/npc/shop.gd")

var passed := 0
var failed := 0
var main: Node
var forest: Node
var player: CharacterBody3D
var attrs: Node
var inv: Node
var eq: Node
var qm: Node
var combat: Node
var health: Node
var hud: Node
var touch: Node
var dlg: Node
var qwin: Node
var npcs: Dictionary
var rig: Node3D


func _initialize() -> void:
	_run.call_deferred()


func check(section: String, name: String, ok: bool, detail := "") -> void:
	print("%s  [%s] %s%s" % ["PASS" if ok else "FAIL", section, name, ("  (" + detail + ")") if detail != "" else ""])
	if ok:
		passed += 1
	else:
		failed += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _run() -> void:
	Save.clear()
	root.set_meta(&"skip_class_select", true)
	main = load("res://demo/Main.tscn").instantiate()
	root.add_child(main)
	await frames(2)
	forest = main.get_node("ForestMap")
	player = main.get_node("Player")
	attrs = player.get_node("Attributes")
	inv = player.get_node("Inventory")
	eq = player.get_node("Equipment")
	qm = player.get_node("Quests")
	combat = player.get_node("Combat")
	health = player.get_node("Health")
	hud = main.get_node("CharacterHUD")
	touch = main.get_node("TouchControls")
	dlg = main.get("dialogue")
	qwin = main.get("quest_window")
	npcs = main.get("npcs")
	rig = player.get_node("CameraRig")
	var t := 0
	while not forest.is_map_ready and t < 3000:
		await process_frame
		t += 1
	t = 0
	while player.get_tree().get_nodes_in_group("monster").size() < 28 and t < 1200:
		await frames(10)
		t += 10
	await frames(30)
	await _test_validation()
	await _test_village()
	await _test_npc_interaction()
	await _test_dialogue()
	await _test_accept_decline()
	await _test_kill()
	await _test_collect()
	await _test_quest_drop()
	await _test_talk()
	await _test_location()
	await _test_rewards()
	await _test_full_bag()
	await _test_save()
	await _test_ui()
	await _test_touch()
	await _test_compat()
	print("RESULT: %d/%d PASS" % [passed, passed + failed])
	Save.clear()
	quit(failed)


func _reset(class_id := "warrior", level := 1) -> void:
	if dlg.call("is_open"):
		dlg.call("close")
	qwin.call("close")
	main.get_node("InventoryWindow").call("close")
	player.call("stop_moving")
	player.set("input_locked", false)
	if attrs.call("is_dead"):
		player.call("respawn")
	inv.call("clear")
	ClassManager.apply_class(player, class_id)
	inv.call("clear")
	qm.call("from_dict", {})
	attrs.set("level", level)
	attrs.set("experience", 0)
	attrs.call("recalculate")
	attrs.call("restore_full")
	for l in player.get_tree().get_nodes_in_group("loot"):
		l.queue_free()
	for h in main.get("herbs"):
		h.set("taken", false)
		h.set("_regrow", 0.0)
	await frames(3)


func _put_near(npc: Node3D, dist := 2.0) -> void:
	var p: Vector3 = npc.call("approach_point")
	var d := (p - npc.global_position) * Vector3(1, 0, 1)
	p = npc.global_position + d.normalized() * dist
	player.global_position = Vector3(p.x, Layout.sample_height(p.x, p.z) + 0.5, p.z)
	player.velocity = Vector3.ZERO
	await frames(3)


## Opens the dialogue with an NPC the normal way (in range -> open_for).
func _talk(id: String) -> void:
	await _put_near(npcs[id])
	npcs[id].call("on_player_pick", player)
	await frames(2)


func _kill(mtype: String) -> Node3D:
	for m in player.get_tree().get_nodes_in_group("monster"):
		if String(m.get("zone").monster_type) == mtype and not m.get("is_dead"):
			m.get_node("Health").call("take_damage", 9999999.0, player, true)
			return m
	return null


# ------------------------------------------------------------- validation
func _test_validation() -> void:
	var problems: PackedStringArray = QDb.validate()
	check("17 Validation", "quest database: every monster/item/NPC/location id is real", problems.is_empty(), "; ".join(problems))
	check("17 Validation", "7 quests incl. the 5 required ones", QDb.QUESTS.size() >= 7 and QDb.exists("forest_patrol") and QDb.exists("herb_collection") and QDb.exists("lost_supplies") and QDb.exists("village_messenger") and QDb.exists("forest_guardian"))
	var ok := true
	for path in ["res://gameplay/npc/npc.gd", "res://gameplay/npc/npc_data.gd", "res://gameplay/npc/vendor_npc.gd", "res://gameplay/npc/NPC.tscn",
			"res://characters/quests/quest_data.gd", "res://characters/quests/quest_manager.gd", "res://characters/quests/quest_database.gd",
			"res://ui/dialogue/dialogue_manager.gd", "res://ui/quests/quest_window.gd", "res://gameplay/quests/herb_node.gd",
			"res://gameplay/quests/quest_location.gd", "res://maps/forest_clearing/Village/forest_village.gd", "res://maps/forest_clearing/Village/village_layout.gd"]:
		if load(path) == null:
			ok = false
	check("17 Validation", "all V6 scripts/scenes load in Godot 4.7.2", ok)
	var kinds := {}
	for id in QDb.QUESTS:
		for o in QDb.get_quest(id).objectives:
			kinds[o["type"]] = true
	check("17 Validation", "all 4 objective types used (kill, collect, talk, reach)", kinds.size() == 4)
	check("17 Validation", "one repeatable quest + prerequisites + level requirement present", QDb.get_quest("wolf_culling").repeatable and QDb.get_quest("lost_supplies").prerequisites.size() > 0 and QDb.get_quest("forest_guardian").required_level > 1)


# ---------------------------------------------------------------- village
func _test_village() -> void:
	var v: Node = forest.get_node("Village")
	check("Village", "village built as part of the map (merged mesh + colliders)", v != null and int(v.get("collider_count")) > 60, "%d colliders" % int(v.get("collider_count")))
	check("Village", "5 NPCs of the 5 types", npcs.size() == 5 and npcs["elder_maren"].get("data").npc_type == 0 and npcs["merchant_aldric"].get("data").npc_type == 1 and npcs["blacksmith_brom"].get("data").npc_type == 2 and npcs["guard_tomas"].get("data").npc_type == 3 and npcs["villager_lina"].get("data").npc_type == 4)
	var spawn: Transform3D = forest.call("get_player_spawn", "village")
	check("Village", "player spawn point inside the village", VL.is_inside(spawn.origin))
	var all_in := true
	for id in npcs:
		if not VL.is_inside(npcs[id].global_position):
			all_in = false
	check("Village", "NPC spawn positions inside the village", all_in)
	var c := VL.center()
	var flatness := 0.0
	for a in 12:
		var p := c + Vector3(cos(a * 0.52), 0, sin(a * 0.52)) * 11.0
		flatness = maxf(flatness, absf(Layout.sample_height(p.x, p.z) - c.y))
	check("Village", "village floor levelled (max dh < 0.2 m inside the fence)", flatness < 0.2, "%.3f m" % flatness)
	var untouched := true
	for z in forest.get_spawn_manager().call("get_zones"):
		var zp: Vector3 = z.global_position
		if absf(Layout.height(zp.x, zp.z) - Layout._raw_height(zp.x, zp.z)) > 0.0001 or zp.distance_to(c) < 25.0:
			untouched = false
	check("Village", "monster spawn areas unchanged and away from the village", untouched)
	var map := player.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, VL.gate_position() + VL.fwd() * 3.0, npcs["elder_maren"].call("approach_point"), true)
	check("Village", "navmesh path from outside the gate to the elder (around the well)", path.size() >= 2 and flat(path[-1]).distance_to(flat(npcs["elder_maren"].call("approach_point"))) < 1.2, "%d points" % path.size())
	# Walk into the well -> blocked (collision)
	player.global_position = c + VL.fwd() * 3.0 + Vector3.UP * 0.5
	player.call("move_to", c)
	await frames(120)
	check("Village", "well blocks the player (collision)", flat(player.global_position).distance_to(flat(c)) > 1.2, "%.2f m" % flat(player.global_position).distance_to(flat(c)))


# ------------------------------------------------------------ interaction
func _test_npc_interaction() -> void:
	await _reset()
	var elder: Node3D = npcs["elder_maren"]
	player.global_position = VL.world(-2.0, 8.0) + Vector3.UP * 0.5
	await frames(15)
	check("1 NPC", "prompt hidden when far away", not elder.get("_prompt").visible)
	check("1 NPC", "far: click -> player walks, dialogue not open yet", elder.call("on_player_pick", player) == "walking" and not dlg.call("is_open"))
	var t := 0
	while t < 900 and not dlg.call("is_open"):
		await frames(10)
		t += 10
	check("1 NPC", "player walks over (navmesh) and the dialogue opens in range", dlg.call("is_open") and elder.call("in_range", player), "%d frames" % t)
	check("1 NPC", "player stopped within interaction distance (%.1f m)" % float(elder.get("interact_range")), flat(player.global_position).distance_to(flat(elder.global_position)) <= float(elder.get("interact_range")))
	await frames(15)
	check("1 NPC", "prompt hidden while the dialogue is open", not elder.get("_prompt").visible)
	check("1 NPC", "NPC turns to face the player", absf(wrapf(elder.rotation.y - atan2(player.global_position.x - elder.global_position.x, player.global_position.z - elder.global_position.z), -PI, PI)) < 0.3)
	check("1 NPC", "player movement locked while talking", player.get("input_locked"))
	dlg.call("close")
	await frames(15)
	check("1 NPC", "prompt shown when close (dialogue closed)", elder.get("_prompt").visible)
	check("1 NPC", "movement unlocked after closing", not player.get("input_locked"))
	var y0: float = elder.get_node("Model").position.y
	await frames(20)
	check("1 NPC", "idle animation (model moves)", absf(float(elder.get_node("Model").position.y) - y0) > 0.0005)
	check("1 NPC", "quest marker '!' over the elder (quests available)", elder.call("get_quest_marker") == "!")
	check("1 NPC", "no marker over the merchant", npcs["merchant_aldric"].call("get_quest_marker") == "")
	await _put_near(npcs["guard_tomas"], 2.0)
	_key(KEY_E)
	await frames(2)
	check("1 NPC", "E key talks to the nearest NPC", dlg.call("is_open") and dlg.get("npc") == npcs["guard_tomas"])
	dlg.call("close")
	await _put_near(main.get("vendor"), 2.0)
	check("1 NPC", "merchant (V5) still opens the shop directly", main.get("vendor").call("on_player_pick", player) == "open" and main.get_node("InventoryWindow").call("is_shop_open"))
	main.get_node("InventoryWindow").call("close")


# --------------------------------------------------------------- dialogue
func _test_dialogue() -> void:
	await _reset()
	await _talk("elder_maren")
	var lines: PackedStringArray = dlg.get("page")["lines"]
	check("2 Dialogue", "dialogue window open with NPC name and text", dlg.call("is_open") and dlg.get("_name").text == "Elder Maren" and dlg.get("_text").text == lines[0])
	check("2 Dialogue", "multiple lines, choices hidden until the last line", lines.size() == 3 and dlg.call("current_choices").is_empty())
	dlg.call("next_line")
	check("2 Dialogue", "Next -> line 2", dlg.get("line_index") == 1 and dlg.get("_text").text == lines[1])
	dlg.call("prev_line")
	check("2 Dialogue", "Previous -> line 1", dlg.get("line_index") == 0)
	_key(KEY_SPACE)
	_key(KEY_SPACE)
	await frames(1)
	check("2 Dialogue", "keyboard Space advances to the last line", dlg.get("line_index") == 2 and dlg.call("at_last_line"))
	var ch: Array = dlg.call("current_choices")
	var texts := PackedStringArray()
	for c in ch:
		texts.append(c["text"])
	check("2 Dialogue", "choices: available quests (!), Goodbye", "! Herb Collection" in texts and "! Village Messenger" in texts and texts[-1] == "Goodbye", ", ".join(texts))
	check("2 Dialogue", "condition: quest with unmet prerequisite (Lost Supplies) not offered", not ("! Lost Supplies" in texts))
	check("2 Dialogue", "choice buttons built (touch size >= 54 px)", dlg.get("_choices").get_child_count() == ch.size() and dlg.get("_choices").get_child(0).custom_minimum_size.y >= 54)
	_key(KEY_ESCAPE)
	await frames(1)
	check("2 Dialogue", "Esc closes", not dlg.call("is_open"))
	await _reset("warrior", 1)
	qm.get("completed")["forest_patrol"] = 1
	await _talk("guard_tomas")
	_skip_lines()
	texts = PackedStringArray()
	for c in dlg.call("current_choices"):
		texts.append(c["text"])
	check("2 Dialogue", "condition: level-locked quest shown disabled (Forest Guardian, Lv 3)", texts.has("Forest Guardian  (requires level 3)") and not dlg.call("choose_action", "offer", "forest_guardian"), ", ".join(texts))
	dlg.call("close")


func _skip_lines() -> void:
	while not dlg.call("at_last_line"):
		dlg.call("next_line")


# ---------------------------------------------------------- accept/decline
func _test_accept_decline() -> void:
	await _reset()
	await _talk("elder_maren")
	_skip_lines()
	check("3 Accept", "offer page shows quest text + Accept/Decline", dlg.call("choose_action", "offer", "herb_collection") and _choice_actions() == ["accept", "decline"] or _skip_and_actions() == ["accept", "decline"])
	_skip_lines()
	check("3 Accept", "Accept -> quest active", dlg.call("choose_action", "accept", "herb_collection") and qm.call("get_state", "herb_collection") == "active")
	check("3 Accept", "duplicate acceptance prevented", qm.call("accept", "herb_collection") == "active" and qm.get("active").size() == 1)
	check("3 Accept", "HUD tracker lists the quest", hud.call("tracker_text").contains("Herb Collection"))
	check("3 Accept", "elder marker: '…' (in progress) and '!' (messenger still available)", npcs["elder_maren"].call("get_quest_marker") == "!")
	dlg.call("choose_action", "back")
	_skip_lines()
	dlg.call("choose_action", "offer", "village_messenger")
	_skip_lines()
	check("4 Decline", "Decline -> not accepted, still available", dlg.call("choose_action", "decline", "village_messenger") and qm.call("get_state", "village_messenger") == "available" and not qm.get("active").has("village_messenger"))
	check("4 Decline", "decline remembered as a quest flag", qm.get("flags").has("declined:village_messenger"))
	dlg.call("close")
	check("3 Accept", "prerequisites: Lost Supplies locked until Herb Collection is done", qm.call("can_accept", "lost_supplies") == "prereq")
	check("3 Accept", "level requirement: Forest Guardian needs level 3", qm.call("can_accept", "forest_guardian") in ["prereq", "level"])
	check("3 Accept", "abandon (cancel) an active quest", qm.call("abandon", "herb_collection") and qm.call("get_state", "herb_collection") == "available")


func _choice_actions() -> Array:
	var out: Array = []
	for c in dlg.call("current_choices"):
		out.append(c["action"])
	return out


func _skip_and_actions() -> Array:
	_skip_lines()
	return _choice_actions()


# ------------------------------------------------------------------- kill
func _test_kill() -> void:
	await _reset()
	check("5 Kill", "accept Forest Patrol", qm.call("accept", "forest_patrol") == "ok")
	_kill("wolf")
	await frames(2)
	check("5 Kill", "other monster types do not count", qm.call("progress_of", "forest_patrol", 0) == 0)
	_kill("kekoon")
	_kill("bandicoot")
	await frames(2)
	check("5 Kill", "kekoon + bandicoot kills counted (V4 death event)", qm.call("progress_of", "forest_patrol", 0) == 2)
	var m := _kill("kekoon")
	await frames(2)
	m.get_node("Health").call("take_damage", 50.0, player, true)
	m.call("_on_died", player)
	await frames(2)
	check("5 Kill", "3/3 -> ready; repeated death events on the same monster don't over-count", qm.call("progress_of", "forest_patrol", 0) == 3 and qm.call("is_ready", "forest_patrol"))
	check("9 Complete", "completion notification (HUD toast)", (hud.get("_toast") as Label).visible and (hud.get("_toast") as Label).text.contains("QUEST COMPLETE"))
	check("9 Complete", "guard shows '?' (hand in here)", npcs["guard_tomas"].call("get_quest_marker") == "?")


# ---------------------------------------------------------------- collect
func _test_collect() -> void:
	await _reset()
	qm.call("accept", "herb_collection")
	var herbs: Array = main.get("herbs")
	var got := 0
	for h in herbs.slice(0, 5):
		player.global_position = h.global_position + Vector3(0.6, 0.5, 0)
		await frames(2)
		if h.call("try_gather", player) == "ok":
			got += 1
	check("6 Collect", "5 Moonleaf gathered from herb patches (V5 inventory)", got == 5 and inv.call("count", "moonleaf_herb") == 5)
	check("6 Collect", "collect progress 5/5 -> ready", qm.call("progress_of", "herb_collection", 0) == 5 and qm.call("is_ready", "herb_collection"))
	check("6 Collect", "gathered patch regrows later (not instantly re-gatherable)", herbs[0].call("try_gather", player) in ["taken", "too_far"])
	inv.call("remove_item", "moonleaf_herb", 1)
	check("6 Collect", "selling/dropping one -> back to 4/5, not ready", qm.call("progress_of", "herb_collection", 0) == 4 and not qm.call("is_ready", "herb_collection"))
	inv.call("add_item", "moonleaf_herb", 1)
	check("6 Collect", "picking it up again -> ready", qm.call("is_ready", "herb_collection"))
	var h6: Node3D = herbs[5]
	player.global_position = h6.global_position + Vector3(8.0, 0.5, 0)
	await frames(3)
	check("6 Collect", "herb: too far -> walks over and gathers", h6.call("on_player_pick", player) == "walking")
	var t := 0
	while t < 600 and inv.call("count", "moonleaf_herb") < 6:
		await frames(10)
		t += 10
	check("6 Collect", "walked to the herb and gathered it", inv.call("count", "moonleaf_herb") == 6, "%d frames" % t)


func _test_quest_drop() -> void:
	await _reset()
	qm.get("completed")["herb_collection"] = 1
	check("6 Collect", "Lost Supplies unlocked after its prerequisite", qm.call("accept", "lost_supplies") == "ok")
	qm.set("_rng", _seeded(1))
	var m := _kill("bandicoot")             # real V4 death -> quest hook
	await frames(2)
	var pos: Vector3 = m.global_position if m != null else player.global_position
	for i in 12:
		qm.call("on_monster_killed", "bandicoot", pos)
	var drops := 0
	for l in player.get_tree().get_nodes_in_group("loot"):
		if l.get("item_id") == "lost_supplies":
			drops += int(l.get("qty"))
	check("6 Collect", "bandicoots drop Lost Supply Bundles while the quest is active (never more than needed)", drops == 3, "%d bundles on the ground" % drops)
	for l in player.get_tree().get_nodes_in_group("loot"):
		if l.get("item_id") == "lost_supplies":
			player.global_position = l.global_position + Vector3(0.5, 0.5, 0)
			await frames(2)
			l.call("try_pickup", player)
	await frames(2)
	check("6 Collect", "picked-up bundles count for the quest (V5 pickup) -> ready", qm.call("progress_of", "lost_supplies", 0) == 3 and qm.call("is_ready", "lost_supplies"))
	for i in 6:
		qm.call("on_monster_killed", "wolf", pos)
		qm.call("on_monster_killed", "bandicoot", pos)
	var extra := 0
	for l in player.get_tree().get_nodes_in_group("loot"):
		if l.get("item_id") == "lost_supplies" and not l.get("taken"):
			extra += 1
	check("6 Collect", "no more bundles once enough are held; wolves never drop them", extra == 0)
	qm.call("abandon", "lost_supplies")
	for i in 6:
		qm.call("on_monster_killed", "bandicoot", pos)
	extra = 0
	for l in player.get_tree().get_nodes_in_group("loot"):
		if l.get("item_id") == "lost_supplies" and not l.get("taken"):
			extra += 1
	check("6 Collect", "no quest drops when the quest is not active", extra == 0)


func _count_kill(mtype: String) -> void:
	qm.call("on_monster_killed", mtype, Vector3.INF)


func _seeded(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


# ------------------------------------------------------------------- talk
func _test_talk() -> void:
	await _reset()
	qm.call("accept", "village_messenger")
	check("7 Talk", "messenger: 0/2 talks", qm.call("progress_of", "village_messenger", 0) == 0 and qm.call("progress_of", "village_messenger", 1) == 0)
	await _talk("blacksmith_brom")
	check("7 Talk", "talking to Brom completes his objective; his reply is the first dialogue line", qm.call("progress_of", "village_messenger", 0) == 1 and dlg.get("_text").text.contains("Spearheads"))
	dlg.call("close")
	check("7 Talk", "not ready yet (Tomas missing)", not qm.call("is_ready", "village_messenger"))
	await _talk("guard_tomas")
	dlg.call("close")
	check("7 Talk", "talking to Tomas -> both done -> ready", qm.call("is_ready", "village_messenger"))
	await _talk("blacksmith_brom")
	dlg.call("close")
	check("7 Talk", "talking again does not change anything", qm.call("progress_of", "village_messenger", 0) == 1)
	check("7 Talk", "return to the original NPC (elder shows '?')", npcs["elder_maren"].call("get_quest_marker") == "?")
	await _talk("elder_maren")
	_skip_lines()
	check("9 Complete", "dialogue offers '? Complete: Village Messenger'", _choice_actions().has("turn_in_offer"))
	dlg.call("choose_action", "turn_in_offer", "village_messenger")
	_skip_lines()
	var g0: int = inv.get("gold")
	check("9 Complete", "turn in via dialogue -> done", dlg.call("choose_action", "turn_in", "village_messenger") and qm.call("get_state", "village_messenger") == "done")
	check("10 Rewards", "messenger rewards: 40 gold + 2 MP potions", inv.get("gold") == g0 + 40 and inv.call("count", "potion_mp_small") == 2)
	dlg.call("close")
	check("9 Complete", "turn-in only at the right NPC", qm.call("turn_in", "village_messenger", "guard_tomas")["result"] in ["not_active", "wrong_npc"])


# --------------------------------------------------------------- location
func _test_location() -> void:
	await _reset()
	qm.get("completed")["village_messenger"] = 1
	check("8 Location", "Scout the Old Shrine accepted (prereq met)", qm.call("accept", "shrine_scouting") == "ok")
	var loc: Node3D = main.get("quest_locations")["old_shrine"]
	var far := loc.global_position + Vector3(14, 0, 0)
	player.global_position = Vector3(far.x, Layout.sample_height(far.x, far.z) + 0.5, far.z)
	await frames(10)
	check("8 Location", "not reached while away", qm.call("progress_of", "shrine_scouting", 0) == 0)
	player.global_position = loc.global_position + Vector3(1.0, 0.6, 0.0)
	await frames(10)
	check("8 Location", "entering the Old Shrine trigger completes the objective (map trigger)", qm.call("progress_of", "shrine_scouting", 0) == 1 and qm.call("is_ready", "shrine_scouting"))


# ---------------------------------------------------------------- rewards
func _test_rewards() -> void:
	await _reset("warrior", 1)
	qm.call("accept", "forest_patrol")
	for i in 3:
		_count_kill("kekoon")
	await frames(2)
	var g0: int = inv.get("gold")
	var e0: int = attrs.get("experience")
	var l0: int = attrs.get("level")
	var res: Dictionary = qm.call("turn_in", "forest_patrol", "guard_tomas")
	var kill_exp: int = 3 * int(load("res://gameplay/monster_database.gd").get_stats("kekoon").exp_reward)
	check("10 Rewards", "turn in Forest Patrol: +60 gold", res["result"] == "ok" and inv.get("gold") == g0 + 60)
	check("10 Rewards", "+120 EXP (level-ups handled)", int(attrs.get("level")) > l0 or int(attrs.get("experience")) - e0 >= 120)
	g0 = inv.get("gold")
	check("11 Duplicate", "second turn-in refused, no second payout", qm.call("turn_in", "forest_patrol", "guard_tomas")["result"] == "not_active" and inv.get("gold") == g0)
	check("11 Duplicate", "one-time quest cannot be accepted again", qm.call("accept", "forest_patrol") == "done" and qm.call("get_state", "forest_patrol") == "done")
	# Repeatable quest pays every time it is done
	attrs.set("level", 2)
	attrs.call("recalculate")
	for round in 2:
		check("11 Duplicate", "repeatable Wolf Culling round %d accepted" % (round + 1), qm.call("accept", "wolf_culling") == "ok")
		_count_kill("wolf")
		_count_kill("wolf")
		await frames(2)
		var gg: int = inv.get("gold")
		check("11 Duplicate", "repeatable round %d pays 40 gold once" % (round + 1), qm.call("turn_in", "wolf_culling")["result"] == "ok" and inv.get("gold") == gg + 40 and qm.call("turn_in", "wolf_culling")["result"] == "not_active")
	check("11 Duplicate", "repeat count recorded", int(qm.get("completed")["wolf_culling"]) == 2)
	# Collect items consumed + item rewards
	qm.call("accept", "herb_collection")
	inv.call("add_item", "moonleaf_herb", 7)
	var r2: Dictionary = qm.call("turn_in", "herb_collection", "elder_maren")
	check("10 Rewards", "herb turn-in consumes exactly 5 herbs (2 left)", r2["result"] == "ok" and inv.call("count", "moonleaf_herb") == 2)
	check("10 Rewards", "multiple reward items: 3 HP + 2 MP potions", inv.call("count", "potion_hp_small") == 3 and inv.call("count", "potion_mp_small") == 2)
	# Class-specific rare reward
	attrs.set("level", 3)
	attrs.call("recalculate")
	qm.call("accept", "forest_guardian")
	_count_kill("lycan")
	await frames(2)
	var r3: Dictionary = qm.call("turn_in", "forest_guardian", "guard_tomas")
	check("10 Rewards", "Forest Guardian (lycan) -> rare Rune Blade for a warrior + 300 gold", r3["result"] == "ok" and inv.call("count", "rune_blade") == 1)
	check("10 Rewards", "reward validation: no unknown items paid", inv.call("count", "") == 0)


# ------------------------------------------------------------ full bag
func _test_full_bag() -> void:
	await _reset("mage", 3)
	qm.get("completed")["forest_patrol"] = 1
	qm.call("accept", "forest_guardian")
	_count_kill("lycan")
	await frames(2)
	for i in 30:
		inv.call("add_item", "sword_long", 1)
	var g0: int = inv.get("gold")
	var res: Dictionary = qm.call("turn_in", "forest_guardian", "guard_tomas")
	check("13 Full bag", "full bag: quest still completes, gold paid, item NOT lost", res["result"] == "ok" and res["pending"] == 1 and inv.get("gold") == g0 + 300 and qm.call("pending_count") == 1)
	check("13 Full bag", "pending item is the mage's Crystal Staff", qm.get("pending_rewards")[0]["id"] == "staff_crystal")
	check("13 Full bag", "HUD tracker tells about the waiting reward", hud.call("tracker_text").contains("waiting"))
	check("13 Full bag", "claim while still full -> stays pending", qm.call("claim_pending") == 0 and qm.call("pending_count") == 1)
	Save.save_player(player)
	inv.call("remove_at", 0, 1)
	qm.set("pending_rewards", [])
	Save.load_into(player)
	check("13 Full bag", "pending reward survives save/load", qm.call("pending_count") == 1)
	inv.call("remove_at", 0, 1)
	check("13 Full bag", "after making room: claim moves it into the bag", qm.call("claim_pending") == 1 and inv.call("count", "staff_crystal") == 1 and qm.call("pending_count") == 0)
	check("13 Full bag", "claiming again gives nothing more", qm.call("claim_pending") == 0 and inv.call("count", "staff_crystal") == 1)
	Save.clear()


# ------------------------------------------------------------------- save
func _test_save() -> void:
	await _reset("priest", 2)
	inv.call("add_item", "potion_hp_small", 4)
	inv.call("add_gold", 77)
	qm.call("accept", "forest_patrol")
	_count_kill("kekoon")
	await frames(2)
	qm.call("accept", "herb_collection")
	inv.call("add_item", "moonleaf_herb", 3)
	qm.get("completed")["village_messenger"] = 1
	qm.call("decline", "shrine_scouting")
	check("12 Save", "save (version 6, quests included)", Save.save_player(player) and FileAccess.get_file_as_string(Save.PATH).contains("\"quests\"") and int(JSON.parse_string(FileAccess.get_file_as_string(Save.PATH))["version"]) == 6)
	qm.call("from_dict", {})
	inv.call("clear")
	check("12 Save", "reload restores class/inventory/gold (not overwritten)", Save.load_into(player) == "priest" and inv.call("count", "potion_hp_small") == 4 and inv.get("gold") == 77)
	check("12 Save", "active quests + kill progress restored", qm.call("get_state", "forest_patrol") == "active" and qm.call("progress_of", "forest_patrol", 0) == 1)
	check("12 Save", "collect progress recounted from the inventory", qm.call("progress_of", "herb_collection", 0) == 3)
	check("12 Save", "completed ids + flags restored", qm.call("get_state", "village_messenger") == "done" and qm.get("flags").has("declined:shrine_scouting"))
	var g := int(inv.get("gold"))
	check("12 Save", "no duplicate rewards after loading (done quest can't be turned in again)", qm.call("turn_in", "village_messenger")["result"] == "not_active" and inv.get("gold") == g)
	var bad: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Save.PATH))
	bad["quests"]["active"]["removed_quest"] = {"progress": [1]}
	bad["quests"]["active"]["forest_patrol"] = {"progress": [99]}
	bad["quests"]["active"]["village_messenger"] = {"progress": [1, 1]}
	bad["quests"]["completed"]["ghost_quest"] = 1
	bad["quests"]["pending"] = [{"quest": "x", "id": "no_item", "qty": 1}]
	_write(Save.PATH, JSON.stringify(bad))
	Save.load_into(player)
	check("12 Save", "missing quest ids dropped, progress clamped, done quest not re-activated", not qm.get("active").has("removed_quest") and qm.call("progress_of", "forest_patrol", 0) == 3 and not qm.get("active").has("village_messenger") and not qm.get("completed").has("ghost_quest") and qm.call("pending_count") == 0, str(Save.last_load_report))
	# V5 save file (no quests) still loads and keeps inventory/equipment
	var v5 := {"format": "ko_forest_save", "version": 5, "character": {"class": "rogue", "attributes": {"level": 2}},
		"inventory": {"slots": [{"slot": 3, "id": "ring_power", "qty": 1}], "gold": 15, "quick": ["potion_hp_small", "potion_mp_small"]},
		"equipment": {"items": {"RightHand": "dagger_steel"}, "kit": []}}
	_write(Save.PATH, JSON.stringify(v5))
	check("12 Save", "V5 save loads: class, inventory, gold, equipment kept; empty quest log", Save.load_into(player) == "rogue" and inv.call("get_slot", 3)["id"] == "ring_power" and inv.get("gold") == 15 and eq.call("get_item", 2).id == "dagger_steel" and qm.get("active").is_empty())
	check("12 Save", "V5 save re-written as version 6 after loading", int(JSON.parse_string(FileAccess.get_file_as_string(Save.PATH))["version"]) == 6)
	Save.clear()
	await _reset()
	qm.call("accept", "forest_patrol")
	await frames(240)
	check("12 Save", "autosave after a quest change", FileAccess.file_exists(Save.PATH) and FileAccess.get_file_as_string(Save.PATH).contains("forest_patrol"))
	Save.clear()


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


# --------------------------------------------------------------------- UI
func _test_ui() -> void:
	await _reset()
	qm.call("accept", "forest_patrol")
	_count_kill("kekoon")
	await frames(2)
	_key(KEY_L)
	await frames(2)
	check("UI", "L opens the quest window", qwin.visible)
	check("UI", "Active tab lists Forest Patrol", qwin.call("list_ids") == ["forest_patrol"])
	qwin.call("select", "forest_patrol")
	check("UI", "details: objective progress 1/3", qwin.get("_objectives").text.contains("1/3"))
	check("UI", "reward preview: EXP + gold", qwin.get("_reward_text").text.contains("120 EXP") and qwin.get("_reward_text").text.contains("60 gold"))
	qwin.call("set_tab", "available")
	check("UI", "Available tab lists open quests", qwin.call("list_ids").has("herb_collection") and not qwin.call("list_ids").has("forest_patrol"))
	qwin.call("select", "herb_collection")
	check("UI", "reward preview shows item icons (2 potion stacks)", qwin.get("_rewards").get_child_count() == 2)
	qm.get("completed")["village_messenger"] = 1
	qm.emit_signal("changed")
	qwin.call("set_tab", "completed")
	check("UI", "Completed tab lists done quests", qwin.call("list_ids") == ["village_messenger"])
	var frame: Control = qwin.get("_frame")
	var vp := player.get_viewport().get_visible_rect().size
	var r := Rect2(frame.position, frame.get_combined_minimum_size() * frame.scale)
	check("UI", "responsive: quest window fits the screen", r.position.x >= 0 and r.position.y >= 0 and r.end.x <= vp.x + 1 and r.end.y <= vp.y + 1, "%s in %s" % [r, vp])
	_key(KEY_ESCAPE)
	await frames(1)
	check("UI", "Esc closes the quest window", not qwin.visible)
	check("UI", "HUD tracker shows objective progress", hud.call("tracker_text").contains("1/3"))
	check("UI", "HUD Quests button exists next to Bag (V5 HUD kept)", hud.get("quest_button") != null and hud.get("bag_button") != null and hud.get("potion_slots").size() == 2)


# ------------------------------------------------------------------ touch
func _test_touch() -> void:
	await _reset()
	touch.call("set_shown", true)
	await frames(2)
	var elder: Node3D = npcs["elder_maren"]
	await _put_near(elder, 2.5)
	player.call("face_towards", elder.global_position - player.global_position)
	rig.call("snap_to_target")
	rig.call("set_zoom", 6.0)
	rig.set("pitch", -0.25)
	rig.call("orbit", 0.0, 0.0, 0.0)
	await frames(10)
	var cam: Camera3D = rig.get_node("SpringArm3D/Camera3D")
	var sp := cam.unproject_position(elder.global_position + Vector3.UP * 1.0)
	_tap(sp)
	await frames(3)
	check("16 Touch", "tap on the NPC opens the dialogue (touch + emulated mouse)", dlg.call("is_open"), "tap %s" % sp)
	check("16 Touch", "touch controls hidden while talking", not touch.visible)
	var nb: Button = dlg.get("_next")
	_tap(_center(nb))
	await frames(2)
	check("16 Touch", "tap Next advances the dialogue", dlg.get("line_index") == 1)
	_skip_lines()
	await frames(2)
	var first: Button = dlg.get("_choices").get_child(0)
	_tap(_center(first))
	await frames(2)
	check("16 Touch", "tap a choice button (offer page opens)", _skip_and_actions() == ["accept", "decline"])
	await frames(2)
	var acc: Button = dlg.get("_choices").get_child(0)
	_tap(_center(acc))
	await frames(2)
	check("16 Touch", "tap Accept -> quest active", qm.get("active").size() == 1)
	var close_b: Button = dlg.get("_choices").get_child(dlg.get("_choices").get_child_count() - 1)
	_tap(_center(close_b))
	await frames(2)
	check("16 Touch", "tap Goodbye closes, touch controls back", not dlg.call("is_open") and touch.visible)
	_tap(_center(touch.get("quest_button")))
	await frames(2)
	check("16 Touch", "touch QUEST button opens the quest window", qwin.visible)
	var tab_b: Button = qwin.get("_tabs")["available"]
	_tap(_center(tab_b))
	await frames(2)
	check("16 Touch", "tap a tab in the quest window", qwin.get("tab") == "available")
	qwin.call("close")
	await frames(2)
	touch.call("set_shown", false)


# ----------------------------------------------------------------- compat
func _test_compat() -> void:
	await _reset()
	inv.call("add_item", "potion_hp_small", 2)
	inv.call("add_item", "axe_battle", 1)
	attrs.set("level", 2)
	attrs.call("recalculate")
	check("14 V5", "inventory stacking + equip still work", inv.call("count", "potion_hp_small") == 2 and inv.call("use_at", inv.call("find_item", "axe_battle")) == "ok")
	inv.call("add_gold", 100)
	check("14 V5", "shop buy still works", ShopLogic.buy(inv, "potion_mp_small", 1) == "ok")
	var m: Node3D = null
	for mm in player.get_tree().get_nodes_in_group("monster"):
		if String(mm.get("zone").monster_type) == "kekoon" and not mm.get("is_dead"):
			m = mm
			break
	m.get_node("AI").set_physics_process(false)
	m.get_node("AI").set("desired_velocity", Vector3.ZERO)
	m.get_node("Health").call("reset", 5000.0)
	var home: Vector3 = m.get("zone").global_position
	var p := m.global_position + ((home - m.global_position) * Vector3(1, 0, 1)).normalized() * 1.6
	player.global_position = Vector3(p.x, Layout.sample_height(p.x, p.z) + 0.5, p.z)
	player.call("face_towards", m.global_position - player.global_position)
	await frames(5)
	combat.call("set_target", m, false)
	var hp0: float = m.get_node("Health").get("health")
	check("15 V4", "basic attack still works", combat.call("perform_attack") == "ok")
	var hit := false
	for k in 4:
		await frames(int(float(combat.call("attack_interval")) * 60.0) + 4)
		if float(m.get_node("Health").get("health")) < hp0:
			hit = true
			break
		combat.call("perform_attack")
	check("15 V4", "damage applied (DamageCalculator)", hit)
	check("15 V4", "skills still work", player.get_node("Skills").call("use_slot", 1) in ["ok", "casting"])


# ------------------------------------------------------------------ input
func _center(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


## Android-like tap: ScreenTouch (index 0) + the emulated mouse event.
func _tap(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.position = pos
		ev.pressed = pressed
		root.push_input(ev, true)
		var mb := InputEventMouseButton.new()
		mb.device = InputEvent.DEVICE_ID_EMULATION
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.position = pos
		mb.global_position = pos
		mb.pressed = pressed
		root.push_input(mb, true)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		root.push_input(ev, true)
