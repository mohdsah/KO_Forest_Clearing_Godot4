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
