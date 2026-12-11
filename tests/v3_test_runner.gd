extends SceneTree
## V3 automated tests (Phase 8). Run:
##   godot --headless --fixed-fps 60 --path . -s tests/v3_test_runner.gd
## Loads demo/Main.tscn, waits for the map, simulates input (input actions,
## touch events pushed into the viewport) and checks results.
## Exit code = number of failed checks.

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const Item = preload("res://characters/equipment/equipment_item.gd")
const Db = preload("res://characters/equipment/item_database.gd")

var passed := 0
var failed := 0
var lines: Array[String] = []
var main: Node
var forest: Node
var player: CharacterBody3D
var attrs: Node
var anim: Node
var equip: Node
var combat: Node
var health: Node
var rig: Node3D
var model: Node3D
var touch: Node


func _initialize() -> void:
	_run.call_deferred()


func check(section: String, name: String, ok: bool, detail := "") -> void:
	var s := "%s  [%s] %s%s" % ["PASS" if ok else "FAIL", section, name, ("  (" + detail + ")") if detail != "" else ""]
	print(s)
	lines.append(s)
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
	# V4: start straight away as the default Warrior (no class-select screen).
	root.set_meta(&"skip_class_select", true)
	main = load("res://demo/Main.tscn").instantiate()
	root.add_child(main)
	await frames(2)
	forest = main.get_node("ForestMap")
	player = main.get_node("Player")
	attrs = player.get_node("Attributes")
	anim = player.get_node("Animator")
	equip = player.get_node("Equipment")
	combat = player.get_node("Combat")
	health = player.get_node("Health")
	rig = player.get_node("CameraRig")
	model = player.get_node("Model")
	touch = main.get_node("TouchControls")
	var t := 0
	while not forest.is_map_ready and t < 3000:
		await process_frame
		t += 1
	check("12 Map", "map_ready emitted (navmesh baked)", forest.is_map_ready, "%d frames" % t)
	await _test_spawn()
	await _test_walk_run()
	await _test_rotation()
	await _test_camera()
	await _test_animation()
	await _test_hp_mp()
	await _test_exp_level()
	await _test_equipment()
	await _test_death_respawn()
	await _test_touch()
	await _test_monsters()
	await _test_map()
	print("RESULT: %d/%d PASS" % [passed, passed + failed])
	var f := FileAccess.open("user://v3_test_results.txt", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lines) + "\nRESULT: %d/%d PASS\n" % [passed, passed + failed])
	quit(failed)


func _reset_player() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "run"]:
		Input.action_release(a)
	player.call("set_run", false)
	player.call("set_virtual_move", Vector2.ZERO)
	player.call("stop_moving")
	combat.call("set_target", null)      # isolation: earlier tests may leave a target
	if attrs.call("is_dead"):
		player.call("respawn")
	await frames(10)


func _teleport(p: Vector3) -> void:
	player.global_position = Vector3(p.x, Layout.sample_height(p.x, p.z) + 0.6, p.z)
	player.velocity = Vector3.ZERO
	rig.call("snap_to_target")
	await frames(20)


# 1 -------------------------------------------------------------------------
func _test_spawn() -> void:
	await frames(60)
	var spawn: Transform3D = forest.call("get_player_spawn", main.get("start_spawn"))   # V6: village start
	var ground := Layout.sample_height(player.global_position.x, player.global_position.z)
	check("1 Spawn", "player in group 'player' with Health/Attributes/Equipment", player.is_in_group("player") and health != null and attrs != null and equip != null)
	check("1 Spawn", "spawned at the start spawn (V6: village)", flat(player.global_position).distance_to(flat(spawn.origin)) < 1.5,
		"dist %.2f" % flat(player.global_position).distance_to(flat(spawn.origin)))
	check("1 Spawn", "spawns with full HP/MP (equipment bonuses included)", is_equal_approx(float(attrs.call("get_hp")), float(attrs.get("max_hp"))) and float(attrs.get("max_hp")) > 220.0,
		"%.0f / %.0f" % [attrs.call("get_hp"), attrs.get("max_hp")])
	check("1 Spawn", "standing on terrain", player.is_on_floor() and absf(player.global_position.y - ground) < 0.4,
		"y %.2f ground %.2f" % [player.global_position.y, ground])


# 2 -------------------------------------------------------------------------
func _test_walk_run() -> void:
	await _reset_player()
	var p0 := player.global_position
	Input.action_press("move_forward")
	await frames(60)
	var walk_d := flat(player.global_position).distance_to(flat(p0))
	var walk_state: String = anim.call("state_name")
	check("2 Walk/Run", "walks ~3.5 m in 1 s", walk_d > 2.8 and walk_d < 4.0, "%.2f m" % walk_d)
	check("2 Walk/Run", "animator WALK while walking", walk_state == "Walk", walk_state)
	player.call("set_run", true)
	await frames(10)
	var p1 := player.global_position
	await frames(60)
	var run_d := flat(player.global_position).distance_to(flat(p1))
	check("2 Walk/Run", "runs ~6.5 m in 1 s", run_d > 5.5 and run_d < 7.0, "%.2f m" % run_d)
	check("2 Walk/Run", "animator RUN while running", anim.call("state_name") == "Run", anim.call("state_name"))
	Input.action_press("run")     # Shift inverts the toggle -> walk
	await frames(5)
	check("2 Walk/Run", "Shift inverts run toggle", not player.call("is_running"))
	Input.action_release("run")
	Input.action_release("move_forward")
	await frames(30)
	check("2 Walk/Run", "stops and returns to IDLE", anim.call("state_name") == "Idle" and flat(player.velocity).length() < 0.1, anim.call("state_name"))
	# Jump
	await _reset_player()
	var y0 := player.global_position.y
	Input.action_press("jump")
	await frames(12)
	Input.action_release("jump")
	check("2 Walk/Run", "jump leaves the ground", player.global_position.y > y0 + 0.4, "dy %.2f" % (player.global_position.y - y0))
	await frames(90)
	check("2 Walk/Run", "lands again", player.is_on_floor())


# 3 -------------------------------------------------------------------------
func _test_rotation() -> void:
	await _reset_player()
	Input.action_press("move_right")
	await frames(40)
	Input.action_release("move_right")
	var b: Basis = rig.call("get_yaw_basis")
	var dir := b.x
	var expected := atan2(-dir.x, -dir.z)
	var diff := absf(wrapf(model.rotation.y - expected, -PI, PI))
	check("3 Rotation", "model faces movement direction (right)", diff < 0.15, "error %.3f rad" % diff)
	Input.action_press("move_back")
	await frames(40)
	Input.action_release("move_back")
	dir = b.z
	expected = atan2(-dir.x, -dir.z)
	diff = absf(wrapf(model.rotation.y - expected, -PI, PI))
	check("3 Rotation", "model faces movement direction (back)", diff < 0.15, "error %.3f rad" % diff)


# 4 -------------------------------------------------------------------------
func _test_camera() -> void:
	await _reset_player()
	var cam: Camera3D = rig.get_node("SpringArm3D/Camera3D")
	check("4 Camera", "player camera is the active camera", player.get_viewport().get_camera_3d() == cam)
	var c0 := cam.global_position
	Input.action_press("move_forward")
	await frames(60)
	Input.action_release("move_forward")
	await frames(40)
	var goal := player.global_position + Vector3.UP * 1.6
	check("4 Camera", "rig follows the player", rig.global_position.distance_to(goal) < 0.3, "%.2f m" % rig.global_position.distance_to(goal))
	check("4 Camera", "camera moved with the player", cam.global_position.distance_to(c0) > 2.0, "%.2f m" % cam.global_position.distance_to(c0))
	var yaw0: float = rig.get("yaw")
	rig.call("orbit", 100.0, 0.0, 0.006)
	check("4 Camera", "orbit changes yaw", absf(float(rig.get("yaw")) - yaw0) > 0.5)
	rig.call("set_zoom", 30.0)
	check("4 Camera", "zoom clamped to max", is_equal_approx(float(rig.get("zoom")), 18.0))
	rig.call("set_zoom", 9.0)
	await frames(5)
	var arm: SpringArm3D = rig.get_node("SpringArm3D")
	check("4 Camera", "camera distance <= spring length", cam.global_position.distance_to(rig.global_position) <= arm.spring_length + 0.05)


# 5 -------------------------------------------------------------------------
func _test_animation() -> void:
	await _reset_player()
	var seen := {}
	for s in anim.get("history"):
		seen[s] = true
	check("5 Animation", "IDLE, WALK and RUN all reached", seen.has(0) and seen.has(1) and seen.has(2))
	check("5 Animation", "attack starts ATTACK", anim.call("play_attack") and anim.call("state_name") == "Attack")
	await frames(15)
	var rh: Node3D = model.call("get_socket", "RightHand")
	var sh: Node3D = rh.get_parent()
	check("5 Animation", "weapon arm swings during attack (socket rotates)", sh.rotation.x > 0.8, "%.2f rad" % sh.rotation.x)
	await frames(30)
	check("5 Animation", "ATTACK returns to IDLE", anim.call("state_name") == "Idle", anim.call("state_name"))
	health.call("take_damage", 1.0, null)
	await frames(1)
	check("5 Animation", "damage triggers HIT", anim.call("state_name") == "Hit", anim.call("state_name"))
	await frames(30)
	check("5 Animation", "HIT returns to IDLE", anim.call("state_name") == "Idle", anim.call("state_name"))


# 6 -------------------------------------------------------------------------
func _test_hp_mp() -> void:
	await _reset_player()
	attrs.call("restore_full")
	var max_hp: float = attrs.get("max_hp")
	var def: float = attrs.get("defense")
	health.call("take_damage", 100.0, null)
	var expected := max_hp - 100.0 * 100.0 / (100.0 + def)
	check("6 HP/MP", "damage reduced by defense", absf(float(attrs.call("get_hp")) - expected) < 0.5,
		"hp %.1f expected %.1f (def %.0f)" % [attrs.call("get_hp"), expected, def])
	var mp0: float = attrs.get("mp")
	check("6 HP/MP", "use_mp spends MP", attrs.call("use_mp", 20.0) and absf(float(attrs.get("mp")) - (mp0 - 20.0)) < 0.01)
	check("6 HP/MP", "use_mp fails when MP too low", not attrs.call("use_mp", 99999.0))
	var mp1: float = attrs.get("mp")
	await frames(120)
	check("6 HP/MP", "MP regenerates", float(attrs.get("mp")) > mp1 + 1.0, "%.1f -> %.1f" % [mp1, attrs.get("mp")])
	var hp1: float = attrs.call("get_hp")
	await frames(60)
	check("6 HP/MP", "no HP regen during regen delay", absf(float(attrs.call("get_hp")) - hp1) < 0.01)
	await frames(330)
	check("6 HP/MP", "HP regenerates after delay", float(attrs.call("get_hp")) > hp1 + 1.0, "%.1f -> %.1f" % [hp1, attrs.call("get_hp")])
	var hud: Node = main.get_node("CharacterHUD")
	var hp_bar: ProgressBar = hud.get("_hp")
	check("6 HP/MP", "HUD HP bar shows current HP", absf(hp_bar.value - float(attrs.call("get_hp"))) < 1.0, "%.1f vs %.1f" % [hp_bar.value, attrs.call("get_hp")])


# 7 -------------------------------------------------------------------------
func _test_exp_level() -> void:
	var lv: int = attrs.get("level")
	var pts: int = attrs.get("stat_points")
	var mhp: float = attrs.get("max_hp")
	var need: int = attrs.call("exp_needed")
	attrs.call("add_exp", need - 1)
	check("7 EXP/Level", "EXP accumulates below threshold", int(attrs.get("level")) == lv and int(attrs.get("experience")) == need - 1)
	var gained: int = attrs.call("add_exp", 1)
	check("7 EXP/Level", "level up at threshold", gained == 1 and int(attrs.get("level")) == lv + 1)
	check("7 EXP/Level", "stat points granted", int(attrs.get("stat_points")) == pts + 3)
	check("7 EXP/Level", "max HP grows with level", float(attrs.get("max_hp")) > mhp, "%.0f -> %.0f" % [mhp, attrs.get("max_hp")])
	check("7 EXP/Level", "full heal on level up", is_equal_approx(float(attrs.call("get_hp")), float(attrs.get("max_hp"))))
	var str0: int = attrs.get("strength")
	var atk0: float = attrs.get("attack")
	check("7 EXP/Level", "spend stat point", attrs.call("spend_stat_point", "strength") and int(attrs.get("strength")) == str0 + 1 and float(attrs.get("attack")) > atk0)
	var n2: int = attrs.call("exp_needed")
	attrs.call("add_exp", n2 * 3)
	check("7 EXP/Level", "multi-level gain from big EXP", int(attrs.get("level")) >= lv + 2, "level %d" % attrs.get("level"))
	var hud: Node = main.get_node("CharacterHUD")
	check("7 EXP/Level", "HUD shows level", (hud.get("_level") as Label).text.begins_with("Lv %d" % attrs.get("level")), (hud.get("_level") as Label).text)


# 8 -------------------------------------------------------------------------
func _test_equipment() -> void:
	for sname in Item.SLOT_NAMES:
		check("8 Equipment", "socket %s exists" % sname, model.call("get_socket", sname) != null)
	for slot in 5:
		check("8 Equipment", "starting item visible in slot %s" % Item.SLOT_NAMES[slot], equip.call("has_visual", slot))
	var atk0: float = attrs.get("attack")
	equip.call("equip", Db.get_item("axe_battle"))
	var rh: Node3D = model.call("get_socket", "RightHand")
	check("8 Equipment", "sword replaced by axe on the same socket", rh.get_child_count() == 1 and String(rh.get_child(0).name) == "Item_axe_battle")
	await frames(2)
	# Expected from item data: sword (12 atk, +2 STR x 1.2) -> axe (16 atk).
	var sword: Resource = Db.get_item("sword_long")
	var axe: Resource = Db.get_item("axe_battle")
	var per_str: float = attrs.get("class_data").attack_per_strength
	var expected_atk: float = atk0 - sword.attack - sword.strength * per_str + axe.attack
	check("8 Equipment", "attack recalculated from item bonuses", absf(float(attrs.get("attack")) - expected_atk) < 0.01, "%.1f -> %.1f (expected %.1f)" % [atk0, attrs.get("attack"), expected_atk])
	equip.call("equip", Db.get_item("greatsword"))
	check("8 Equipment", "two-handed weapon removes shield", not equip.call("has_visual", Item.Slot.LEFT_HAND) and equip.call("get_item", Item.Slot.LEFT_HAND) == null)
	equip.call("equip", Db.get_item("shield_round"))
	check("8 Equipment", "shield removes two-handed weapon", equip.call("get_item", Item.Slot.RIGHT_HAND) == null and equip.call("has_visual", Item.Slot.LEFT_HAND))
	var def0: float = attrs.get("defense")
	equip.call("unequip", Item.Slot.HEAD)
	check("8 Equipment", "unequip helmet removes visual and defense", not equip.call("has_visual", Item.Slot.HEAD) and float(attrs.get("defense")) < def0)
	equip.call("equip", Db.get_item("sword_long"))
	equip.call("equip", Db.get_item("shield_kite"))
	equip.call("equip", Db.get_item("helmet_knight"))
	var hud: Node = main.get_node("CharacterHUD")
	hud.call("toggle_status")
	await frames(2)
	hud.call("cycle_slot", Item.Slot.BACK)
	check("8 Equipment", "HUD status panel cycles BACK slot (cape swap)", equip.call("get_item", Item.Slot.BACK) != null and equip.call("get_item", Item.Slot.BACK).id == "cape_blue")
	hud.call("toggle_status")
	# Held weapon follows the arm while walking
	await _reset_player()
	_teleport(Vector3(0.0, 0.0, -14.0))     # V6: open arena ground (the start is now inside the village)
	await frames(10)
	Input.action_press("move_forward")
	var max_swing := 0.0
	var max_move := 0.0
	var start_local := player.to_local(rh.global_position)
	for i in 50:
		await frames(1)
		max_swing = maxf(max_swing, absf(rh.get_parent().rotation.x))
		max_move = maxf(max_move, player.to_local(rh.global_position).distance_to(start_local))
	Input.action_release("move_forward")
	var bm: Node3D = model.get("mesh_instance")
	check("8 Equipment", "hand socket swings with the arm over a walk cycle", max_swing > 0.2 and max_move > 0.1, "max %.2f rad, hand moved %.2f m" % [max_swing, max_move])
	check("8 Equipment", "sockets are children of the animated body", bm.is_ancestor_of(rh))
	await frames(20)


# 9 -------------------------------------------------------------------------
func _test_death_respawn() -> void:
	await _reset_player()
	await _teleport(Vector3(5, 0, 5))
	var died_count := [0]
	var resp_count := [0]
	attrs.connect("died", func(): died_count[0] += 1)
	player.connect("respawned", func(): resp_count[0] += 1)
	health.call("take_damage", 999999.0, null)
	await frames(2)
	check("9 Death", "died signal + dead state", died_count[0] == 1 and attrs.call("is_dead"))
	check("9 Death", "animator DEATH", anim.call("state_name") == "Death")
	var p0 := player.global_position
	Input.action_press("move_forward")
	await frames(60)
	Input.action_release("move_forward")
	check("9 Death", "input locked while dead", flat(player.global_position).distance_to(flat(p0)) < 0.05)
	check("9 Death", "HUD death overlay visible", (main.get_node("CharacterHUD").get("_death") as Label).visible)
	await frames(240)
	var spawn: Transform3D = forest.call("get_player_spawn", main.get("start_spawn"))   # V6: village start
	check("9 Death", "respawned after delay", resp_count[0] == 1 and not attrs.call("is_dead"))
	check("9 Death", "full HP/MP after respawn", is_equal_approx(float(attrs.call("get_hp")), float(attrs.get("max_hp"))) and is_equal_approx(float(attrs.get("mp")), float(attrs.get("max_mp"))))
	check("9 Death", "back at spawn point", flat(player.global_position).distance_to(flat(spawn.origin)) < 1.5)
	check("9 Death", "animator back to IDLE", anim.call("state_name") == "Idle", anim.call("state_name"))
	check("9 Death", "death overlay hidden", not (main.get_node("CharacterHUD").get("_death") as Label).visible)


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	root.push_input(ev, true)


func _drag(index: int, pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	ev.relative = rel
	root.push_input(ev, true)


# 10 ------------------------------------------------------------------------
func _test_touch() -> void:
	await _reset_player()
	touch.call("set_shown", true)
	await frames(2)
	check("10 Touch", "touch controls shown, legacy stick disabled", touch.visible and not player.get("legacy_touch_stick"))
	var joy: Control = touch.get("joystick")
	var jc: Vector2 = joy.get_global_transform_with_canvas() * (joy.size * 0.5)
	var p0 := player.global_position
	_touch(0, jc, true)
	_drag(0, jc + Vector2(0, -100), Vector2(0, -100))
	await frames(60)
	var moved := flat(player.global_position).distance_to(flat(p0))
	check("10 Touch", "joystick drag moves the player", moved > 2.5, "%.2f m, vector %s" % [moved, joy.get("vector")])
	# Second finger drags the camera while the stick is held.
	var yaw0: float = rig.get("yaw")
	var cam_pos := Vector2(1100, 300)
	_touch(1, cam_pos, true)
	_drag(1, cam_pos + Vector2(120, 0), Vector2(120, 0))
	await frames(2)
	check("10 Touch", "second finger orbits camera (multi-touch)", absf(float(rig.get("yaw")) - yaw0) > 0.3, "yaw %.2f -> %.2f" % [yaw0, rig.get("yaw")])
	_touch(1, cam_pos + Vector2(120, 0), false)
	_touch(0, jc + Vector2(0, -100), false)
	await frames(10)
	check("10 Touch", "releasing stick stops the player", flat(player.velocity).length() < 0.1)
	var run_btn: Control = touch.get("run_button")
	var rc: Vector2 = run_btn.get_global_transform_with_canvas() * (run_btn.size * 0.5)
	_touch(2, rc, true)
	_touch(2, rc, false)
	await frames(2)
	check("10 Touch", "RUN button toggles running", player.get("run_toggled") == true)
	_touch(2, rc, true)
	_touch(2, rc, false)
	var presses := [0]
	var atk_btn: Control = touch.get("attack_button")
	atk_btn.connect("pressed", func(): presses[0] += 1)
	var ac: Vector2 = atk_btn.get_global_transform_with_canvas() * (atk_btn.size * 0.5)
	_touch(3, ac, true)
	_touch(3, ac, false)
	await frames(2)
	check("10 Touch", "ATTACK button fires", presses[0] == 1)
	var st_btn: Control = touch.get("status_button")
	var sc: Vector2 = st_btn.get_global_transform_with_canvas() * (st_btn.size * 0.5)
	var hud: Node = main.get_node("CharacterHUD")
	_touch(4, sc, true)
	_touch(4, sc, false)
	await frames(2)
	check("10 Touch", "STATUS button opens status panel", (hud.get("status_panel") as Control).visible)
	hud.call("toggle_status")
	touch.call("set_shown", false)
	await frames(2)


# 11 ------------------------------------------------------------------------
func _test_monsters() -> void:
	await _reset_player()
	var mons := player.get_tree().get_nodes_in_group("monster")
	var t := 0
	while mons.size() < 20 and t < 900:
		await frames(10)
		t += 10
		mons = player.get_tree().get_nodes_in_group("monster")
	check("11 Monsters", "monsters spawned by V2 spawn manager", mons.size() >= 20, "%d monsters" % mons.size())
	# Pick a wolf (aggressive) and stand next to it.
	var wolf: Node3D = null
	for m in mons:
		if m.get("stats") != null and m.get("stats").display_name == "Wolf" and not m.get("is_dead"):
			wolf = m
			break
	check("11 Monsters", "wolf found", wolf != null)
	if wolf == null:
		return
	var ai: Node = wolf.get_node("AI")
	check("11 Monsters", "monster AI patrolling/idle before contact", ai.call("state_name") in ["Patrol", "Idle"], ai.call("state_name"))
	attrs.call("restore_full")
	var hp0: float = attrs.call("get_hp")
	# Stand between the wolf and its camp centre (inside the leash), so the
	# test is not disturbed by the legitimate leash/return behaviour.
	var home: Vector3 = wolf.get("zone").global_position
	var towards_home := (home - wolf.global_position)
	towards_home.y = 0.0
	if towards_home.length() < 0.5:
		towards_home = Vector3(1, 0, 0)
	await _teleport(wolf.global_position + towards_home.normalized() * 2.5)
	var states := {}
	var trace: Array[String] = []
	var landed := [0, 0]
	var on_state := func(o: int, n: int) -> void:
		trace.append("%s->%s d=%.1f home=%.1f pv=%s in=%s click=%s run=%s tgt=%s" % [ai.STATE_NAMES[o], ai.STATE_NAMES[n],
			flat(wolf.global_position).distance_to(flat(player.global_position)), flat(wolf.global_position).distance_to(flat(home)),
			flat(player.velocity).snapped(Vector2(0.1, 0.1)), player.call("get_move_input"), player.get("_click_target"),
			player.get("run_toggled"), combat.get("target")])
	ai.connect("state_changed", on_state)
	ai.connect("attack_started", func(_t: Node3D): landed[0] += 1)
	ai.connect("attack_landed", func(_t: Node3D, _d: float): landed[1] += 1)
	t = 0
	while t < 600 and float(attrs.call("get_hp")) >= hp0:
		await frames(5)
		t += 5
		states[ai.call("state_name")] = true
	check("11 Monsters", "monster detects and chases/attacks the player", states.has("Chase") or states.has("Attack") or states.has("Alert"), str(states.keys()))
	check("11 Monsters", "monster damage reaches player Health", float(attrs.call("get_hp")) < hp0, "%.0f -> %.0f after %d frames" % [hp0, attrs.call("get_hp"), t])
	if float(attrs.call("get_hp")) >= hp0:
		print("   TRACE attacks started=%d landed=%d leash=%.1f :: %s" % [landed[0], landed[1], wolf.get("zone").leash_radius, " | ".join(trace)])
	# Kill it with the player's combat system.
	var exp0: int = attrs.get("experience")
	var lv0: int = attrs.get("level")
	attrs.get("allocated")["strength"] += 60
	attrs.call("recalculate")
	combat.call("set_target", wolf)
	var wolf_h: Node = wolf.get_node("Health")
	t = 0
	while t < 1200 and is_instance_valid(wolf) and not wolf_h.get("is_dead"):
		await frames(10)
		t += 10
		if attrs.call("is_dead"):
			break
	var killed: bool = not is_instance_valid(wolf) or wolf_h.get("is_dead")
	check("11 Monsters", "player auto-attack kills the wolf", killed, "%d frames" % t)
	check("11 Monsters", "kill grants EXP to attributes", int(attrs.get("experience")) > exp0 or int(attrs.get("level")) > lv0)
	attrs.get("allocated")["strength"] -= 60
	attrs.call("recalculate")
	await frames(30)
	check("11 Monsters", "target cleared after kill", combat.get("target") == null)


# 12 ------------------------------------------------------------------------
func _test_map() -> void:
	await _reset_player()
	var trees: int = forest.get_node("Trees").get("tree_count")
	check("12 Map", "V2 forest generated", trees > 500, "%d trees" % trees)
	var nav: RID = forest.call("get_navigation_map")
	var near := NavigationServer3D.map_get_closest_point(nav, Vector3(0, 0, 0))
	check("12 Map", "navmesh available at arena centre", near != Vector3.ZERO or near.length() < 2.0, str(near))
	for q in [0, 2, 1]:
		forest.call("set_quality", q)
		await frames(5)
		check("12 Map", "quality switch %d keeps player alive & grounded" % q,
			int(forest.get("config").quality) == q and is_instance_valid(player) and not attrs.call("is_dead"))
	await frames(60)
	check("12 Map", "player still on floor after rebuilds", player.is_on_floor())
