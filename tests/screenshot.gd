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
