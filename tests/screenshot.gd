extends SceneTree
## Renders demo/Main.tscn and saves screenshots (needs a display/GPU or Xvfb+Mesa).
##   godot --rendering-method gl_compatibility --path . -s tests/screenshot.gd -- <out_dir>
var out_dir := "user://shots"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	_run.call_deferred()

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	load("res://characters/save/save_manager.gd").clear()
	var main: Node = load("res://demo/Main.tscn").instantiate()
	root.add_child(main)
	var forest: Node = main.get_node("ForestMap")
	var player: Node3D = main.get_node("Player")
	var t := 0
	while not forest.is_map_ready and t < 4000:
		await process_frame
		t += 1
	await _frames(30)
	var rig: Node3D = player.get_node("CameraRig")
	var combat: Node = player.get_node("Combat")
	var skills: Node = player.get_node("Skills")
	# 0: V4 class selection (first launch, no save)
	var cs: Node = main.get("class_select")
	if cs != null:
		cs.call("select", "mage")
		await _frames(10)
		await _shot("00_class_select")
		cs.call("select", "warrior")
		cs.call("confirm")
		await _frames(20)
	# 1: knight from the front
	rig.set("yaw", float(rig.get("yaw")) + PI)
	rig.call("set_zoom", 3.6)
	rig.set("pitch", -0.18)
	rig.call("orbit", 0.0, 0.0, 0.0)
	await _frames(40)
	await _shot("01_knight_front")
	# 2: HUD + touch controls + target frame in the clearing
	rig.set("yaw", float(rig.get("yaw")) - PI)
	rig.call("set_zoom", 10.0)
	rig.set("pitch", -0.45)
	rig.call("orbit", 0.0, 0.0, 0.0)
	main.get_node("TouchControls").call("set_shown", true)
	combat.call("set_target", combat.call("_nearest_monster"), false)
	await _frames(30)
	await _shot("02_hud_touch")
	main.get_node("CharacterHUD").call("toggle_status")
	await _frames(10)
	await _shot("03_status_panel")
	main.get_node("CharacterHUD").call("toggle_status")
	# 6: V4 combat - attack + skill on a monster, damage numbers, target ring, touch skill arc
	var mon: Node3D = null
	for m in player.get_tree().get_nodes_in_group("monster"):
		if String(m.get("zone").monster_type) == "kekoon":
			mon = m
			break
	if mon != null:
		mon.get_node("AI").set_physics_process(false)
		mon.get_node("AI").set("desired_velocity", Vector3.ZERO)
		var home: Vector3 = mon.get("zone").global_position
		var d := (home - mon.global_position) * Vector3(1, 0, 1)
		var pp := mon.global_position + d.normalized() * 1.7
		player.global_position = Vector3(pp.x, forest.call("get_ground_height", pp.x, pp.z) + 0.5, pp.z)
		player.call("face_towards", mon.global_position - player.global_position)
		rig.call("snap_to_target")
		rig.call("set_zoom", 7.0)
		rig.set("pitch", -0.35)
		rig.call("orbit", 0.0, 0.0, 0.0)
		await _frames(20)
		player.call("face_towards", mon.global_position - player.global_position)
		mon.get_node("Health").call("reset", 2000.0)
		combat.call("set_target", mon, false)
		print("combat shot distance: ", player.global_position.distance_to(mon.global_position))
		combat.call("perform_attack")
		await _frames(16)
		skills.call("use_slot", 1)
		await _frames(6)
		await _shot("06_combat_touch")
		main.get_node("TouchControls").call("set_shown", false)
		await _frames(40)
		skills.call("use_slot", 0)
		await _frames(8)
		await _shot("07_combat_desktop_hotbar")
		# 8: mage casting Fireball (other monsters frozen so the shot is staged)
		for o in player.get_tree().get_nodes_in_group("monster"):
			o.get_node("AI").set_physics_process(false)
			o.get_node("AI").set("desired_velocity", Vector3.ZERO)
		load("res://characters/classes/character_class_manager.gd").apply_class(player, "mage")
		await _frames(10)
		var pm := mon.global_position + d.normalized() * 8.0
		player.global_position = Vector3(pm.x, forest.call("get_ground_height", pm.x, pm.z) + 0.5, pm.z)
		player.call("face_towards", mon.global_position - player.global_position)
		rig.call("snap_to_target")
		combat.call("set_target", mon, false)
		await _frames(20)
		print("fireball: ", skills.call("use_slot", 0))
		await _frames(14)
		await _shot("08_mage_fireball")
		load("res://characters/classes/character_class_manager.gd").apply_class(player, "warrior")
	main.get_node("TouchControls").call("set_shown", false)
	# V5 -------------------------------------------------------------
	var inv: Node = player.get_node("Inventory")
	inv.call("clear")
	for e in [["potion_hp_small", 14], ["potion_mp_small", 9], ["potion_hp_large", 3], ["rune_blade", 1], ["staff_crystal", 1], ["gloves_gauntlet", 1],
			["boots_iron", 1], ["ring_power", 1], ["necklace_sage", 1], ["belt_warlord", 1], ["earring_garnet", 1], ["wolf_fang", 6], ["kekoon_silk", 42],
			["werewolf_claw", 2], ["bulture_feather", 11], ["dagger_steel", 1]]:
		inv.call("add_item", e[0], e[1])
	inv.call("add_gold", 1250)
	player.get_node("Attributes").set("level", 6)
	player.get_node("Attributes").call("recalculate")
	inv.call("use_at", inv.call("find_item", "gloves_gauntlet"))
	inv.call("use_at", inv.call("find_item", "ring_power"))
	inv.call("use_at", inv.call("find_item", "belt_warlord"))
	var win: Node = main.get_node("InventoryWindow")
	# 9: loot on the ground (a monster killed next to the player)
	var lm: Node3D = null
	for m in player.get_tree().get_nodes_in_group("monster"):
		if String(m.get("zone").monster_type) == "werewolf" and not m.get("is_dead"):
			lm = m
			break
	if lm != null:
		lm.get_node("AI").set_physics_process(false)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		lm.set("_loot_rng", rng)
		var hm: Vector3 = lm.get("zone").global_position
		var dv := (hm - lm.global_position) * Vector3(1, 0, 1)
		var pl := lm.global_position + dv.normalized() * 4.5
		player.global_position = Vector3(pl.x, forest.call("get_ground_height", pl.x, pl.z) + 0.5, pl.z)
		player.call("face_towards", lm.global_position - player.global_position)
		rig.call("snap_to_target")
		rig.call("set_zoom", 7.5)
		rig.set("pitch", -0.4)
		rig.call("orbit", 0.0, 0.0, 0.0)
		lm.get_node("Health").call("take_damage", 999999.0, player, true)
		lm.call("drop_loot")
		var extra = load("res://gameplay/loot/loot_drop.gd")
		extra.spawn(main.get("loot_root"), lm.global_position + Vector3(1.4, 0, -0.6), "belt_warlord", 1, 0)
		extra.spawn(main.get("loot_root"), lm.global_position + Vector3(-1.2, 0, 0.8), "potion_hp_small", 2, 0)
		await _frames(50)
		await _shot("09_loot_drops")
	# 10: inventory + equipment window
	win.call("open")
	inv.call("select", inv.call("find_item", "rune_blade"))
	await _frames(10)
	await _shot("10_inventory_equipment")
	win.call("close")
	# 11: merchant + shop
	var vendor: Node3D = main.get("vendor")
	var vp3: Vector3 = vendor.global_position + vendor.global_transform.basis.z * 5.0
	player.global_position = vp3 + Vector3.UP * 0.5
	player.call("face_towards", vendor.global_position - player.global_position)
	rig.call("snap_to_target")
	rig.call("set_zoom", 6.0)
	rig.set("pitch", -0.2)
	rig.call("orbit", 0.0, 0.0, 0.0)
	await _frames(30)
	await _shot("11_merchant")
	win.call("open_shop", vendor)
	await _frames(10)
	await _shot("12_shop")
	win.call("close")
	# 13: touch HUD with potion / bag / pick buttons
	main.get_node("TouchControls").call("set_shown", true)
	await _frames(10)
	await _shot("13_touch_v5")
	main.get_node("TouchControls").call("set_shown", false)
	# V6 -------------------------------------------------------------
	var VL = load("res://maps/forest_clearing/Village/village_layout.gd")
	var qm: Node = player.get_node("Quests")
	var npcs: Dictionary = main.get("npcs")
	inv.call("clear")
	qm.call("from_dict", {})
	# 14: village overview from above the gate
	var gp: Vector3 = VL.world(-1.5, 9.0)
	player.global_position = gp + Vector3.UP * 0.5
	player.call("face_towards", -VL.fwd())
	rig.call("snap_to_target")
	rig.call("set_zoom", 16.0)
	rig.set("pitch", -0.85)
	rig.call("orbit", 0.0, 0.0, 0.0)
	main.call("refresh_npc_markers")
	await _frames(40)
	await _shot("14_village")
	# 15: square with NPCs + quest markers
	var sq: Vector3 = VL.world(-2.0, 3.0)
	player.global_position = sq + Vector3.UP * 0.5
	player.call("face_towards", -VL.fwd() + VL.side() * 0.3)
	rig.call("snap_to_target")
	rig.call("set_zoom", 6.0)
	rig.set("pitch", -0.28)
	rig.call("orbit", 0.0, 0.0, 0.0)
	await _frames(40)
	await _shot("15_village_square_npcs")
	# 16: dialogue with Elder Maren (offer page)
	var elder: Node3D = npcs["elder_maren"]
	var ap: Vector3 = elder.call("approach_point")
	player.global_position = ap + Vector3.UP * 0.5
	player.call("face_towards", elder.global_position - player.global_position)
	rig.call("snap_to_target")
	rig.call("set_zoom", 5.5)
	rig.set("pitch", -0.2)
	rig.set("yaw", float(rig.get("yaw")) + 0.75)     # look past the player at the elder
	rig.call("orbit", 0.0, 0.0, 0.0)
	elder.call("on_player_pick", player)
	var dm: Node = main.get("dialogue")
	await _frames(20)
	await _shot("16_dialogue_greeting")
	while not dm.call("at_last_line"):
		dm.call("next_line")
	dm.call("choose_action", "offer", "herb_collection")
	while not dm.call("at_last_line"):
		dm.call("next_line")
	await _frames(10)
	await _shot("17_dialogue_quest_offer")
	dm.call("choose_action", "accept", "herb_collection")
	dm.call("close")
	# 18: quest window + tracker
	qm.call("accept", "village_messenger")
	qm.call("on_npc_talked", "blacksmith_brom")
	qm.get("completed")["forest_patrol"] = 1
	player.get_node("Attributes").set("level", 3)
	qm.call("accept", "forest_guardian")
	inv.call("add_item", "moonleaf_herb", 3)
	var qw: Node = main.get("quest_window")
	qw.call("open")
	qw.call("select", "forest_guardian")
	await _frames(10)
	await _shot("18_quest_window")
	qw.call("close")
	await _frames(10)
	await _shot("19_quest_tracker_hud")
	# 4: camera among trees (foliage camera fade, MED/HIGH)
	forest.call("set_quality", 1)
	var p := Vector3(44.0, 0.0, -2.0)
	player.global_position = Vector3(p.x, forest.call("get_ground_height", p.x, p.z) + 0.5, p.z)
	rig.call("snap_to_target")
	rig.call("set_zoom", 11.0)
	rig.set("pitch", -0.12)
	rig.call("orbit", 0.0, 0.0, 0.0)
	await _frames(40)
	await _shot("04_forest_camera_med")
	# 5: LOW quality in the clearing (Android preset)
	forest.call("set_quality", 0)
	var spawn: Transform3D = forest.call("get_player_spawn", "karus")
	player.global_position = spawn.origin + Vector3.UP * 0.5
	rig.call("snap_to_target")
	await _frames(40)
	await _shot("05_low_quality")
	print("LOW draw calls: ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"  primitives: ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
