extends SceneTree
## V4 automated tests (Phase 11): classes, target combat, damage calculator,
## skills, monster combat, player death/regen, keyboard/mouse/touch, V2/V3
## compatibility. Run with tests/run_tests.sh (runs V3 + V4 suites) or:
##   godot --headless --fixed-fps 60 --path . -s tests/v4_test_runner.gd

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const Calc = preload("res://characters/combat/damage_calculator.gd")
const ClassManager = preload("res://characters/classes/character_class_manager.gd")
const Save = preload("res://characters/save/save_manager.gd")

var passed := 0
var failed := 0
var lines: Array[String] = []
var main: Node
var forest: Node
var player: CharacterBody3D
var attrs: Node
var combat: Node
var skills: Node
var health: Node
var rig: Node3D
var hud: Node
var touch: Node
var fb: Node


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
	Save.clear()
	root.set_meta(&"skip_class_select", true)
	main = load("res://demo/Main.tscn").instantiate()
	root.add_child(main)
	await frames(2)
	forest = main.get_node("ForestMap")
	player = main.get_node("Player")
	attrs = player.get_node("Attributes")
	combat = player.get_node("Combat")
	skills = player.get_node("Skills")
	health = player.get_node("Health")
	rig = player.get_node("CameraRig")
	hud = main.get_node("CharacterHUD")
	touch = main.get_node("TouchControls")
	fb = main.get_node("CombatFeedback")
	var t := 0
	while not forest.is_map_ready and t < 3000:
		await process_frame
		t += 1
	var mons: Array = []
	t = 0
	while mons.size() < 28 and t < 1200:
		await frames(10)
		t += 10
		mons = player.get_tree().get_nodes_in_group("monster")
	check("Setup", "map ready and monsters spawned", forest.is_map_ready and mons.size() >= 28, "%d monsters" % mons.size())
	await _test_calculator()
	await _test_classes()
	await _test_class_select_and_save()
	await _test_targeting()
	await _test_basic_attack()
	await _test_skills_warrior()
	await _test_skills_mage()
	await _test_skills_priest_rogue()
	await _test_monster_combat()
	await _test_player_death_regen()
	await _test_platform_input()
	await _test_hud()
	await _test_compat()
	print("RESULT: %d/%d PASS" % [passed, passed + failed])
	Save.clear()
	quit(failed)


# ------------------------------------------------------------------ helpers
func _reset(class_id := "warrior") -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "run"]:
		Input.action_release(a)
	player.call("set_virtual_move", Vector2.ZERO)
	player.call("stop_moving")
	combat.call("set_target", null)
	skills.call("cancel_cast")
	skills.get("_cooldowns").clear()
	# V5: loot from earlier kills could sit between camera and monster.
	for l in player.get_tree().get_nodes_in_group("loot"):
		l.queue_free()
	if attrs.call("is_dead"):
		player.call("respawn")
	if attrs.call("get_class_id") != class_id:
		ClassManager.apply_class(player, class_id)
	attrs.get("modifiers").clear()
	attrs.call("recalculate")
	attrs.call("restore_full")
	await frames(5)


func _monsters(type: String, near: Vector3) -> Array:
	var out: Array = []
	for m in player.get_tree().get_nodes_in_group("monster"):
		if m.get("stats") != null and String(m.get("zone").monster_type) == type and not m.get("is_dead"):
			out.append(m)
	out.sort_custom(func(a, b): return a.global_position.distance_squared_to(near) < b.global_position.distance_squared_to(near))
	return out


## Teleport next to a monster (on its camp side) and face it with the camera.
func _approach(m: Node3D, dist := 1.8) -> void:
	var home: Vector3 = m.get("zone").global_position
	var d := home - m.global_position
	d.y = 0.0
	if d.length() < 0.5:
		d = Vector3(1, 0, 0)
	var p := m.global_position + d.normalized() * dist
	player.global_position = Vector3(p.x, Layout.sample_height(p.x, p.z) + 0.5, p.z)
	player.velocity = Vector3.ZERO
	player.call("face_towards", m.global_position - player.global_position)
	await frames(10)


## Freeze a monster in place (tests on passive targets): no AI movement.
func _pin(m: Node3D) -> void:
	m.get_node("AI").set_physics_process(false)
	m.get_node("AI").set("desired_velocity", Vector3.ZERO)


# --------------------------------------------------------------- calculator
func _test_calculator() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var atk := {"level": 10, "attack": 100.0, "magic_power": 80.0, "crit_chance": 0.0, "evasion": 0.0}
	var dfn := {"level": 10, "defense": 100.0, "magic_defense": 50.0, "evasion": 0.0}
	var r := Calc.calculate(atk, dfn, Calc.Kind.PHYSICAL, {"rng": rng, "can_miss": false})
	check("Damage", "physical: attack 100 vs defence 100 -> ~50 (+/-10%)", r["hit"] and r["amount"] >= 45.0 and r["amount"] <= 55.0, "%.1f" % r["amount"])
	r = Calc.calculate(atk, dfn, Calc.Kind.MAGIC, {"rng": rng})
	check("Damage", "magic: 80 vs magic defence 50 -> ~53", r["amount"] >= 48.0 and r["amount"] <= 59.0, "%.1f" % r["amount"])
	r = Calc.calculate(atk, dfn, Calc.Kind.PHYSICAL, {"rng": rng, "can_miss": false, "crit_bonus": 1.0})
	check("Damage", "critical hit x1.75", r["crit"] and r["amount"] >= 78.0 and r["amount"] <= 97.0, "%.1f" % r["amount"])
	var misses := 0
	for i in 400:
		if not Calc.calculate(atk, {"level": 10, "defense": 0.0, "evasion": 0.5}, Calc.Kind.PHYSICAL, {"rng": rng})["hit"]:
			misses += 1
	check("Damage", "miss chance = base 5% + evasion 50%", misses > 180 and misses < 260, "%d/400 missed" % misses)
	var m_magic := 0
	for i in 200:
		if not Calc.calculate(atk, {"level": 10, "evasion": 0.5}, Calc.Kind.MAGIC, {"rng": rng})["hit"]:
			m_magic += 1
	check("Damage", "magic never misses", m_magic == 0)
	var low := 0.0
	var high := 0.0
	for i in 200:
		low += Calc.calculate({"level": 1, "attack": 100.0}, {"level": 10}, Calc.Kind.PHYSICAL, {"rng": rng, "can_miss": false})["amount"]
		high += Calc.calculate({"level": 10, "attack": 100.0}, {"level": 1}, Calc.Kind.PHYSICAL, {"rng": rng, "can_miss": false})["amount"]
	check("Damage", "level difference: higher level hits harder", high > low * 1.5, "%.0f vs %.0f avg" % [high / 200.0, low / 200.0])
	r = Calc.calculate({"attack": NAN}, {"defense": -500.0}, Calc.Kind.PHYSICAL, {"rng": rng, "can_miss": false, "power": -3.0})
	check("Damage", "invalid inputs give >= 1 damage, never NaN/negative", r["amount"] >= 1.0 and not is_nan(r["amount"]), str(r["amount"]))
	r = Calc.calculate({"magic_power": 50.0}, {}, Calc.Kind.HEAL, {"rng": rng, "power": 2.0, "flat": 40.0})
	check("Damage", "heal = 40 + 2 x magic power (+/-10%)", r["amount"] >= 126.0 and r["amount"] <= 154.0, "%.1f" % r["amount"])


# ------------------------------------------------------------------ classes
func _test_classes() -> void:
	var stats := {}
	for cid in ["warrior", "rogue", "mage", "priest"]:
		await _reset(cid)
		var data = ClassManager.get_class_data(cid)
		var ids: Array = []
		for i in 3:
			ids.append(skills.call("get_slot", i).id)
		check("Class", "%s: skills loaded from class data" % cid, ids == Array(data.skills), str(ids))
		var eq: Dictionary = player.get_node("Equipment").call("equipped_ids")
		check("Class", "%s: starting equipment" % cid, eq.size() == data.starting_items.size(), str(eq.values()))
		var expect_hp: float = data.hp_base + data.hp_per_health * int(attrs.get("health_stat")) + float(player.get_node("Equipment").call("total_bonuses").get("max_hp", 0.0))
		check("Class", "%s: max HP from class formula" % cid, is_equal_approx(float(attrs.get("max_hp")), expect_hp), "%.0f" % attrs.get("max_hp"))
		check("Class", "%s: speeds from class data" % cid, is_equal_approx(float(player.get("run_speed")), data.run_speed))
		var pv: Dictionary = load("res://ui/class_select/class_select.gd").preview_stats(data)
		check("Class", "%s: class screen preview matches in-game stats" % cid, is_equal_approx(float(pv["max_hp"]), float(attrs.get("max_hp"))) and is_equal_approx(float(pv["max_mp"]), float(attrs.get("max_mp"))) and is_equal_approx(float(pv["attack"]), float(attrs.get("attack"))) and is_equal_approx(float(pv["defense"]), float(attrs.get("defense"))) and is_equal_approx(float(pv["magic_power"]), float(attrs.get("magic_power"))), "preview %s" % pv)
		stats[cid] = {"hp": attrs.get("max_hp"), "mp": attrs.get("max_mp"), "def": attrs.get("defense"), "atk": attrs.get("attack"),
			"mag": attrs.get("magic_power"), "crit": attrs.get("crit_chance"), "aspd": attrs.get("attack_interval"), "run": player.get("run_speed")}
	print("   class stats: ", stats)
	check("Class", "Warrior: highest HP and defence", stats["warrior"]["hp"] > stats["rogue"]["hp"] and stats["warrior"]["hp"] > stats["mage"]["hp"] and stats["warrior"]["def"] > stats["rogue"]["def"] and stats["warrior"]["def"] > stats["mage"]["def"])
	check("Class", "Warrior: highest physical attack", stats["warrior"]["atk"] >= stats["rogue"]["atk"] and stats["warrior"]["atk"] > stats["mage"]["atk"] and stats["warrior"]["atk"] > stats["priest"]["atk"])
	check("Class", "Rogue: fastest attacks, highest crit, fastest movement", stats["rogue"]["aspd"] < stats["warrior"]["aspd"] and stats["rogue"]["crit"] > stats["warrior"]["crit"] and stats["rogue"]["run"] > stats["warrior"]["run"])
	check("Class", "Mage: highest magic power and MP", stats["mage"]["mag"] > stats["priest"]["mag"] and stats["mage"]["mp"] > stats["priest"]["mp"])
	check("Class", "Priest: magic support, lower direct attack than Warrior", stats["priest"]["mag"] > stats["warrior"]["mag"] and stats["priest"]["atk"] < stats["warrior"]["atk"])
	# Class switching keeps progress, refunds stat points
	await _reset("warrior")
	attrs.call("add_exp", 2000)
	var lv: int = attrs.get("level")
	attrs.call("spend_stat_point", "strength")
	var pts: int = attrs.get("stat_points")
	ClassManager.apply_class(player, "mage")
	check("Class", "switching class keeps level and refunds stat points", int(attrs.get("level")) == lv and int(attrs.get("stat_points")) == pts + 1 and attrs.call("get_class_id") == "mage")


func _test_class_select_and_save() -> void:
	await _reset("warrior")
	main.call("open_class_select", true)
	await frames(2)
	var cs: Node = main.get("class_select")
	check("ClassSelect", "class selection screen opens and locks movement", cs != null and player.get("input_locked"))
	cs.call("select", "rogue")
	var details := ""
	for c in cs.get("_details").get_children():
		if c is Label:
			details += (c as Label).text + "\n"
	check("ClassSelect", "shows name, role, description, attributes, skills", details.contains("Rogue") and details.contains("Fast assassin") and details.contains("Dexterity") and details.contains("Starting attributes") and details.contains("Critical Shot"))
	cs.call("confirm")
	await frames(3)
	check("ClassSelect", "confirm applies class and unlocks input", attrs.call("get_class_id") == "rogue" and not player.get("input_locked"))
	check("Save", "selected class saved to user://", Save.saved_class() == "rogue")
	ClassManager.apply_class(player, "warrior")
	check("Save", "load restores the saved class", Save.load_into(player) == "rogue" and attrs.call("get_class_id") == "rogue")


# ---------------------------------------------------------------- targeting
func _test_targeting() -> void:
	await _reset("warrior")
	# A click only selects what the camera can actually see (trees/terrain
	# block the ray), so pick a monster with a clear line of sight first.
	var cam: Camera3D = rig.get_node("SpringArm3D/Camera3D")
	var m: Node3D = null
	var sp := Vector2.ZERO
	for cand in _monsters("kekoon", Vector3.ZERO) + _monsters("bandicoot", Vector3.ZERO):
		_pin(cand)
		await _approach(cand, 3.0)
		await frames(20)
		sp = cam.unproject_position(cand.global_position + Vector3.UP * 0.6)
		var from := cam.project_ray_origin(sp)
		var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(sp) * 120.0, 0xFFFFFFFF))
		if not hit.is_empty() and hit.collider == cand:
			m = cand
			break
	check("Target", "found a monster in clear view to click", m != null)
	if m == null:
		return
	_click(sp)
	await frames(2)
	check("Target", "mouse click on monster selects it", combat.get("target") == m)
	check("Target", "target indicator shown on target", combat.get("_indicator").visible and flat(combat.get("_indicator").global_position).distance_to(flat(m.global_position)) < 0.2)
	check("Target", "HUD target frame shows name and HP", hud.get("_target_panel").visible and (hud.get("_target_name") as Label).text.begins_with(String(m.get("stats").display_name)))
	check("Target", "selecting does not start attacking yet", not combat.get("_engaged"))
	var first: Node3D = combat.get("target")
	combat.call("cycle_target")
	var second: Node3D = combat.get("target")
	check("Target", "Tab/target button switches to another monster", second != null and second != first)
	combat.call("set_target", null)
	check("Target", "clear target", combat.get("target") == null and not combat.get("_indicator").visible)


func _click(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = pos
		ev.pressed = pressed
		root.push_input(ev, true)


# ------------------------------------------------------------- basic attack
func _test_basic_attack() -> void:
	await _reset("warrior")
	var m: Node3D = _monsters("kekoon", player.global_position)[0]
	_pin(m)
	await _approach(m, 6.0)
	combat.call("set_target", m, false)
	check("Attack", "out of range is rejected", combat.call("perform_attack") == "out_of_range")
	combat.call("set_target", null)
	check("Attack", "basic attack requires a target", combat.call("perform_attack") == "no_target")
	await _approach(m, 1.6)
	combat.call("set_target", m, false)
	var hits: Array = []
	var start_frame := [0]
	var fr := [0]
	combat.connect("attacked", func(_t: Node3D, d: float): hits.append([fr[0], d]))
	var hp0: float = m.get_node("Health").get("health")
	check("Attack", "attack in range starts", combat.call("perform_attack") == "ok")
	check("Attack", "immediate second attack blocked by cooldown", combat.call("perform_attack") == "cooldown")
	check("Attack", "damage not applied before the hit point", is_equal_approx(float(m.get_node("Health").get("health")), hp0))
	for i in 30:
		await frames(1)
		fr[0] += 1
	check("Attack", "damage resolved at the swing hit point (~0.2 s)", hits.size() == 1 and hits[0][0] >= 10 and hits[0][0] <= 15, str(hits))
	var interval: float = combat.call("attack_interval")
	await frames(int(interval * 60.0) + 2)
	check("Attack", "attack possible again after cooldown (%.2fs)" % interval, combat.call("perform_attack") == "ok")
	# Auto-attack until death, then stop.
	m.get_node("Health").set("health", 30.0)
	var exp0: int = attrs.get("experience")
	var lvl0: int = attrs.get("level")
	combat.call("attack_pressed")
	t_wait_dead(m)
	var t := 0
	while t < 600 and not m.get("is_dead"):
		await frames(5)
		t += 5
	check("Attack", "auto-attack kills the monster", m.get("is_dead"), "%d frames" % t)
	await frames(3)
	check("Attack", "attacking stops when target dies (target cleared)", combat.get("target") == null)
	check("Attack", "monster AI in DEAD state", m.get_node("AI").call("state_name") == "Dead")
	var reward: int = m.get("stats").exp_reward
	var gained: int = int(attrs.get("experience")) - exp0
	check("EXP", "kill reward granted exactly once (%d EXP)" % reward, gained == reward or int(attrs.get("level")) > lvl0, "gained %d" % gained)
	var exp1: int = attrs.get("experience")
	m.get_node("Health").call("take_damage", 50.0, player, true)
	m.call("_on_died", player)
	await frames(2)
	check("EXP", "no duplicate EXP from damage/death events on a dead monster", int(attrs.get("experience")) == exp1)


func t_wait_dead(_m: Node3D) -> void:
	pass


# ------------------------------------------------------------------- skills
func _test_skills_warrior() -> void:
	await _reset("warrior")
	check("Skill", "no target -> 'no_target' (enemy skill)", skills.call("use_slot", 0) == "no_target")
	var m: Node3D = _monsters("kekoon", player.global_position)[0]
	_pin(m)
	await _approach(m, 1.6)
	combat.call("set_target", m, false)
	var mp0: float = attrs.get("mp")
	var hp0: float = m.get_node("Health").get("health")
	var used := []
	skills.connect("skill_used", func(sk: Resource, amt: float): used.append([sk.id, amt]))
	check("Skill", "Sword Slash activates", skills.call("use_slot", 1) == "ok")
	check("Skill", "MP consumed (6)", is_equal_approx(float(attrs.get("mp")), mp0 - 6.0), "%.1f -> %.1f" % [mp0, attrs.get("mp")])
	check("Skill", "cooldown started", float(skills.call("cooldown_left", "sword_slash")) > 2.0)
	check("Skill", "reuse during cooldown -> 'cooldown'", skills.call("use_slot", 1) == "cooldown")
	await frames(2)
	var dealt: float = hp0 - float(m.get_node("Health").get("health"))
	check("Skill", "physical skill damage applied (or a logged miss)", dealt > 0.0 or (used.size() > 0 and used[-1][1] == 0.0), "dealt %.1f" % dealt)
	await frames(160)
	check("Skill", "cooldown expires (2.5 s)", float(skills.call("cooldown_left", "sword_slash")) == 0.0)
	attrs.set("mp", 0.0)
	check("Skill", "not enough MP -> 'no_mp'", skills.call("use_slot", 0) == "no_mp")
	attrs.call("restore_full")
	var def0: float = attrs.get("defense")
	check("Skill", "Defensive Stance (self buff) activates", skills.call("use_slot", 2) == "ok")
	check("Skill", "defence x1.6 while buffed", absf(float(attrs.get("defense")) - def0 * 1.6) < 0.01, "%.1f -> %.1f" % [def0, attrs.get("defense")])
	attrs.get("modifiers")["defensive_stance"]["time"] = 0.05
	await frames(10)
	check("Skill", "buff expires and defence returns", is_equal_approx(float(attrs.get("defense")), def0))
	var far: Node3D = _monsters("kekoon", player.global_position)[1]
	await _approach(m, 1.6)
	combat.call("set_target", far, false)
	if flat(far.global_position).distance_to(flat(player.global_position)) > 3.2:
		check("Skill", "target too far -> 'out_of_range'", skills.call("use_slot", 0) == "out_of_range")
	else:
		check("Skill", "target too far -> 'out_of_range' (skipped: second kekoon nearby)", true)


func _test_skills_mage() -> void:
	await _reset("mage")
	var m: Node3D = _monsters("kekoon", player.global_position)[0]
	_pin(m)
	await _approach(m, 8.0)
	combat.call("set_target", m, false)
	var mh: Node = m.get_node("Health")
	mh.call("reset", 2000.0)
	var mp0: float = attrs.get("mp")
	check("Skill", "Fireball starts casting (0.8 s)", skills.call("use_slot", 0) == "casting")
	check("Skill", "MP not spent until the cast completes", is_equal_approx(float(attrs.get("mp")), mp0))
	await frames(20)
	check("Skill", "cast bar visible while casting", (hud.get("_cast_bar") as Control).visible)
	var hp_before: float = mh.get("health")
	# MP regenerates while casting, so look for the single 18 MP drop when the spell fires.
	var max_drop := 0.0
	var prev_mp: float = attrs.get("mp")
	for i in 60:
		await frames(1)
		max_drop = maxf(max_drop, prev_mp - float(attrs.get("mp")))
		prev_mp = attrs.get("mp")
	check("Skill", "Fireball: 18 MP spent when the cast completes", absf(max_drop - 18.0) < 0.5, "drop %.1f" % max_drop)
	check("Skill", "Fireball: projectile hit -> magic damage", float(mh.get("health")) < hp_before, "%.0f -> %.0f" % [hp_before, mh.get("health")])
	check("Skill", "Fireball: target burning", "Burning" in m.call("get_status_names"))
	var hp_burn: float = mh.get("health")
	await frames(70)
	check("Skill", "burn deals damage over time", float(mh.get("health")) < hp_burn)
	# Ice bolt: slow
	check("Skill", "Ice Bolt casts", skills.call("use_slot", 1) == "casting")
	await frames(80)
	check("Skill", "Ice Bolt slows the target", "Slowed" in m.call("get_status_names") and float(m.get("_slow_mult")) < 1.0)
	# Lightning: stun
	await frames(10)
	check("Skill", "Lightning Strike casts (1.2 s)", skills.call("use_slot", 2) == "casting")
	await frames(80)
	check("Skill", "Lightning stuns the target", m.call("is_stunned"))
	# Cast interrupted by moving
	await frames(300)
	var mp1: float = attrs.get("mp")
	var ca: String = skills.call("use_slot", 0)
	check("Skill", "cast again", ca == "casting", "%s, mp %.0f, target %s, dist %.1f" % [ca, attrs.get("mp"), combat.get("target"), player.global_position.distance_to(m.global_position)])
	Input.action_press("move_back")
	await frames(5)
	Input.action_release("move_back")
	check("Skill", "moving interrupts the cast, no MP spent", skills.get("casting") == null and absf(float(attrs.get("mp")) - mp1) < 2.0)
	await _reset("mage")
	combat.call("set_target", m, false)
	m.get_node("Health").set("is_dead", true)
	check("Skill", "dead target -> 'no_target'", skills.call("use_slot", 0) == "no_target")
	m.get_node("Health").set("is_dead", false)


func _test_skills_priest_rogue() -> void:
	await _reset("priest")
	health.call("take_damage", 120.0, null, true)
	var hp0: float = attrs.call("get_hp")
	check("Skill", "Heal (self) casts without a target", skills.call("use_slot", 0) == "casting")
	await frames(70)
	check("Skill", "Heal restores HP", float(attrs.call("get_hp")) > hp0 + 50.0, "%.0f -> %.0f" % [hp0, attrs.call("get_hp")])
	var def0: float = attrs.get("defense")
	check("Skill", "Protection: +20 defence", skills.call("use_slot", 1) == "ok" and absf(float(attrs.get("defense")) - (def0 + 20.0)) < 0.01)
	var m: Node3D = _monsters("kekoon", player.global_position)[0]
	_pin(m)
	await _approach(m, 5.0)
	combat.call("set_target", m, false)
	m.get_node("Health").call("reset", 2000.0)
	var mhp: float = m.get_node("Health").get("health")
	check("Skill", "Holy Attack casts", skills.call("use_slot", 2) == "casting")
	await frames(30)
	check("Skill", "Holy Attack deals magic damage", float(m.get_node("Health").get("health")) < mhp)
	await _reset("rogue")
	var ev0: float = attrs.get("evasion")
	check("Skill", "Rogue Evasion buff: +35% evasion", skills.call("use_slot", 2) == "ok" and absf(float(attrs.get("evasion")) - minf(0.6, ev0 + 0.35)) < 0.01)
	await _approach(m, 9.0)
	combat.call("set_target", m, false)
	var hp_r: float = m.get_node("Health").get("health")
	var shot := []
	skills.connect("skill_used", func(sk: Resource, amt: float): if sk.id == "critical_shot": shot.append(amt))
	check("Skill", "Critical Shot from 9 m (ranged)", skills.call("use_slot", 1) == "ok")
	await frames(30)
	# Physical skills can miss (5% base + evasion), so accept a resolved miss.
	check("Skill", "Critical Shot projectile resolves on arrival (damage or miss)", shot.size() == 1 and (float(m.get_node("Health").get("health")) < hp_r or shot[0] == 0.0), str(shot))


# ----------------------------------------------------------- monster combat
func _test_monster_combat() -> void:
	await _reset("warrior")
	var wolf: Node3D = _monsters("wolf", player.global_position)[0]
	await _approach(wolf, 2.5)
	var hp0: float = attrs.call("get_hp")
	var t := 0
	while t < 600 and float(attrs.call("get_hp")) >= hp0:
		await frames(5)
		t += 5
	check("Monster", "monster attacks the player (DamageCalculator)", float(attrs.call("get_hp")) < hp0, "after %d frames" % t)
	check("Monster", "monster hit reported in combat log", hud.call("log_text").contains("hits you"))
	var ai: Node = wolf.get_node("AI")
	check("Monster", "monster AI in a combat state", ai.call("state_name") in ["Alert", "Chase", "Attack"], ai.call("state_name"))
	# Monster defence reduces player damage
	var cs: Dictionary = wolf.call("get_combat_stats")
	check("Monster", "monster has defence and level in combat stats", float(cs["defense"]) > 0.0 and int(cs["level"]) >= 1, str(cs))
	# Kill it and check respawn
	var zone: Node = wolf.get("zone")
	var alive0: int = zone.get("alive").size()
	attrs.get("allocated")["strength"] += 80
	attrs.call("recalculate")
	combat.call("set_target", wolf, true)
	t = 0
	while t < 900 and is_instance_valid(wolf) and not wolf.get("is_dead"):
		await frames(5)
		t += 5
	check("Monster", "player kills the monster", not is_instance_valid(wolf) or wolf.get("is_dead"), "%d frames" % t)
	check("Monster", "dead monster leaves the zone population", zone.get("alive").size() == alive0 - 1)
	var dead_layer: int = wolf.collision_layer if is_instance_valid(wolf) else 0
	check("Monster", "dead monster stops colliding / being targetable", dead_layer == 0 and not combat.call("is_valid_target", wolf))
	attrs.get("allocated")["strength"] -= 80
	attrs.call("recalculate")
	var resp: float = zone.get("respawn_time")
	await frames(int((resp + 1.0) * 60.0))
	check("Monster", "monster respawns after %.0f s" % resp, zone.get("alive").size() == alive0, "%d/%d" % [zone.get("alive").size(), alive0])


func _test_player_death_regen() -> void:
	await _reset("warrior")
	attrs.call("add_modifier", "test_buff", "defense", 5.0)
	health.call("take_damage", 99999.0, null, true)
	await frames(2)
	check("Player", "player dies", attrs.call("is_dead") and player.get_node("Animator").call("state_name") == "Death")
	check("Player", "skills blocked while dead", skills.call("use_slot", 2) == "dead")
	check("Player", "basic attack blocked while dead", combat.call("perform_attack") == "dead")
	var ai_m: Node3D = _monsters("wolf", player.global_position)[0]
	var ai: Node = ai_m.get_node("AI")
	ai.set("target", player)
	var log_before: String = hud.call("log_text")
	ai.call("_land_hit")
	check("Monster", "hit landing on a dead player: no '0 damage' log, target dropped", ai.get("target") == null and not String(hud.call("log_text")).contains("for 0") and hud.call("log_text") == log_before)
	await frames(260)
	check("Player", "respawns with full HP/MP, buffs cleared", not attrs.call("is_dead") and is_equal_approx(float(attrs.call("get_hp")), float(attrs.get("max_hp"))) and attrs.get("modifiers").is_empty())
	attrs.call("use_mp", 20.0)
	var mp0: float = attrs.get("mp")
	health.call("take_damage", 50.0, null, true)
	var hp0: float = attrs.call("get_hp")
	await frames(400)
	check("Player", "MP regenerates", float(attrs.get("mp")) > mp0)
	check("Player", "HP regenerates after the delay", float(attrs.call("get_hp")) > hp0)


# --------------------------------------------------------------- platforms
func _key(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		root.push_input(ev, true)


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	root.push_input(ev, true)


func _test_platform_input() -> void:
	await _reset("warrior")
	var m: Node3D = _monsters("kekoon", player.global_position)[0]
	_pin(m)
	await _approach(m, 1.6)
	combat.call("set_target", null)
	_key(KEY_TAB)
	await frames(2)
	check("Keyboard", "Tab selects a target", combat.get("target") != null)
	combat.call("set_target", m, false)
	_key(KEY_F)
	await frames(2)
	check("Keyboard", "F starts attacking the target", combat.get("_engaged"))
	combat.call("set_target", m, false)
	var mp0: float = attrs.get("mp")
	_key(KEY_2)
	await frames(2)
	check("Keyboard", "key 2 uses hotbar skill 2", float(skills.call("cooldown_left", "sword_slash")) > 0.0 and float(attrs.get("mp")) < mp0)
	var q0: int = forest.get("config").quality
	_key(KEY_F7)
	await frames(5)
	check("Keyboard", "F7 = quality LOW (moved from 1)", int(forest.get("config").quality) == 0)
	forest.call("set_quality", q0)
	await frames(5)
	# Touch: tap monster, ATK, skill buttons
	await _reset("warrior")
	m = _monsters("kekoon", player.global_position)[0]
	_pin(m)
	m.get_node("Health").call("reset", 3000.0)   # must survive ~1.5 s of auto-attack
	await _approach(m, 3.0)
	touch.call("set_shown", true)
	await frames(2)
	var cam: Camera3D = rig.get_node("SpringArm3D/Camera3D")
	var sp := cam.unproject_position(m.global_position + Vector3.UP * 0.6)
	# The monster under the finger (another camp member can stand in front).
	var tq := PhysicsRayQueryParameters3D.create(cam.project_ray_origin(sp), cam.project_ray_origin(sp) + cam.project_ray_normal(sp) * 120.0, 4 | 16 | 1)
	tq.collide_with_areas = true
	var under = player.get_world_3d().direct_space_state.intersect_ray(tq).get("collider")
	if under != null and under.is_in_group("monster"):
		m = under
		_pin(m)
		m.get_node("Health").call("reset", 3000.0)
	_touch(5, sp, true)
	_touch(5, sp, false)
	await frames(2)
	check("Touch", "tap on monster selects it", combat.get("target") == m, "tap at %s, target %s" % [sp, combat.get("target")])
	var atk: Control = touch.get("attack_button")
	var ac: Vector2 = atk.get_global_transform_with_canvas() * (atk.size * 0.5)
	_touch(6, ac, true)
	_touch(6, ac, false)
	await frames(2)
	check("Touch", "ATK button engages the target", combat.get("_engaged"))
	await frames(80)
	var b: Control = touch.get("skill_buttons")[0]
	var bc: Vector2 = b.get_global_transform_with_canvas() * (b.size * 0.5)
	var used := [0]
	skills.connect("skill_used", func(_s, _a): used[0] += 1)
	_touch(7, bc, true)
	_touch(7, bc, false)
	await frames(3)
	check("Touch", "skill button 1 uses Power Strike", float(skills.call("cooldown_left", "power_strike")) > 0.0 and used[0] >= 1,
		"used %d, cd %.1f, target %s, mp %.0f, alive %s, dist %.1f" % [used[0], skills.call("cooldown_left", "power_strike"), combat.get("target"), attrs.get("mp"), not m.get("is_dead"), player.global_position.distance_to(m.global_position)])
	await frames(2)
	check("Touch", "skill button shows cooldown overlay", float(b.get("cooldown_ratio")) > 0.0)
	check("Touch", "large touch targets (>= 88 px)", b.size.x >= 88.0 and atk.size.x >= 120.0)
	check("Touch", "desktop hotbar hidden while touch controls shown", not (hud.get("hotbar") as Control).visible)
	touch.call("set_shown", false)


func _test_hud() -> void:
	await _reset("warrior")
	check("HUD", "hotbar has the 3 class skills", (hud.get("slots") as Array).size() == 3 and hud.get("slots")[0].get("skill").id == "power_strike")
	var m: Node3D = _monsters("kekoon", player.global_position)[0]
	_pin(m)
	await _approach(m, 1.6)
	combat.call("set_target", m, false)
	skills.call("use_slot", 1)
	await frames(3)
	check("HUD", "hotbar cooldown indicator", float(hud.get("slots")[1].get("cooldown_ratio")) > 0.0)
	check("HUD", "floating damage numbers shown", int(fb.call("active_numbers")) > 0)
	check("HUD", "combat log lists the skill", hud.call("log_text").contains("Sword Slash"))
	combat.call("set_target", null)
	skills.call("use_slot", 0)
	await frames(2)
	check("HUD", "notification for invalid use", (hud.get("_notice") as Label).visible and (hud.get("_notice") as Label).text == "Select a target first")
	check("HUD", "HP / MP / EXP / level shown", (hud.get("_hp") as ProgressBar).max_value > 0.0 and (hud.get("_level") as Label).text.begins_with("Lv"))


func _test_compat() -> void:
	await _reset("warrior")
	var dbg: Node = main.get_node("DebugHUD")
	dbg.set("compact", true)
	await frames(20)
	var dl: Label = dbg.get("_label")
	check("HUD", "compact debug overlay (touch) shows only quality/FPS lines", dl.text.split("\n").size() == 2 and dl.text.contains("FPS"))
	dbg.set("compact", false)
	await frames(20)
	check("HUD", "full debug overlay on desktop includes key help", dl.text.contains("F7/F8/F9"))
	check("Compat", "V2 map: trees, navmesh, spawn zones", int(forest.get_node("Trees").get("tree_count")) > 500 and forest.is_map_ready and forest.get_spawn_manager().call("get_zones").size() == 8)
	check("Compat", "V3 character nodes intact", player.has_node("Model") and player.has_node("Equipment") and player.has_node("Animator") and player.has_node("CameraRig"))
	check("Compat", "V3 equipment sockets intact", player.get_node("Model").call("get_socket", "RightHand").get_child_count() == 1)
	for q in [0, 1, 2]:
		forest.call("set_quality", q)
		await frames(3)
	check("Compat", "quality LOW/MED/HIGH switch still works", int(forest.get("config").quality) == 2)
