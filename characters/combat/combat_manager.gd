class_name CombatManager
extends Node
## Classic target-based combat for the player (node "Combat" of PlayerCharacter).
## Replaces V3 player_combat.gd (same public API + more).
##   Click / tap a monster  : select it (target frame + ring indicator)
##   Tab / TGT button       : nearest monster, pressing again cycles targets
##   F / ATK button         : start attacking the target (needs a valid target;
##                            with none, the nearest monster is selected)
##   Esc                    : clear target
## A basic attack checks: alive, valid target, range, cooldown (class attack
## speed). The swing animation plays first; damage is applied at the hit
## point (HIT_POINT of the swing) via DamageCalculator. Auto-attack repeats
## until the target dies, becomes invalid or is cleared.

signal target_changed(target: Node3D)
signal attacked(target: Node3D, damage: float)
signal attack_result(result: String)

const Calc = preload("res://characters/combat/damage_calculator.gd")
const MONSTER_MASK := 4          # physics layer 3 = monster
const PICKABLE_MASK := 16        # V5: physics layer 5 = loot drops, NPCs
const HIT_POINT := 0.45          # fraction of the swing when damage lands
const SWING_TIME := 0.45

@export var tab_range := 25.0
@export var auto_attack := true

var target: Node3D
var _cooldown := 0.0
var _approach := false
var _engaged := false
var _pending_hit := -1.0
var _pending_target: Node3D
var _press_pos := Vector2.ZERO
var _touch_start := {}
var _indicator: Node3D
var _rng := RandomNumberGenerator.new()

@onready var player: CharacterBody3D = get_parent()
@onready var attributes: Node = get_parent().get_node(^"Attributes")
@onready var animator: Node = get_parent().get_node(^"Animator")


func _ready() -> void:
	_rng.randomize()
	_build_indicator()


func attack_range() -> float:
	return attributes.get(&"class_data").basic_attack_range


func attack_interval() -> float:
	return attributes.get(&"attack_interval")


func cooldown_left() -> float:
	return _cooldown


## Kept for BaseMonster kill rewards (falls back to Attributes anyway).
func add_experience(amount: int) -> void:
	attributes.call(&"add_exp", amount)


func set_target(t: Node3D, approach := true) -> void:
	if t != null and not is_valid_target(t):
		t = null
	target = t
	_approach = approach and t != null
	_engaged = t != null and approach
	if t == null:
		_pending_hit = -1.0
		if _indicator != null:
			_indicator.visible = false
	target_changed.emit(t)


func target_nearest() -> Node3D:
	set_target(_nearest_monster(), false)
	return target


## Tab: nearest first, then cycle through monsters in range by distance.
func cycle_target() -> Node3D:
	var list := _monsters_by_distance()
	if list.is_empty():
		set_target(null)
		return null
	var idx := list.find(target)
	set_target(list[(idx + 1) % list.size()], false)
	return target


## ATK button / F key.
func attack_pressed() -> void:
	if target == null or not is_valid_target(target):
		set_target(_nearest_monster(), true)
		if target == null:
			attack_result.emit("no_target")
			_notify("No target")
		return
	_approach = true
	_engaged = true


func is_valid_target(n: Node3D) -> bool:
	if n == null or not is_instance_valid(n) or not n.is_inside_tree() or not n.is_in_group(&"monster"):
		return false
	var h := n.get_node_or_null(^"Health")
	return h != null and not h.get(&"is_dead")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"target_nearest"):
		cycle_target()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"attack"):
		attack_pressed()
		return
	if event.is_action_pressed(&"interact"):
		interact_nearest()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pickup"):
		pickup_nearest()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"potion_hp") or event.is_action_pressed(&"potion_mp"):
		use_potion_quick(0 if event.is_action_pressed(&"potion_hp") else 1)
		get_viewport().set_input_as_handled()
		return
	var mb := event as InputEventMouseButton
	# Mouse events emulated from a touch are ignored: the touch itself is
	# handled below (otherwise one tap would select AND attack).
	if mb != null and mb.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_press_pos = mb.position
		elif mb.position.distance_to(_press_pos) < 6.0 and _try_pick(mb.position):
			get_viewport().set_input_as_handled()
		return
	var st := event as InputEventScreenTouch
	if st != null:
		if st.pressed:
			_touch_start[st.index] = st.position
		elif _touch_start.has(st.index):
			var start: Vector2 = _touch_start[st.index]
			_touch_start.erase(st.index)
			if start.distance_to(st.position) < 12.0:
				_try_pick(st.position)
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		set_target(null)


## V6: E key / touch TALK - talk to the nearest NPC within 8 m.
func interact_nearest() -> String:
	var best: Node3D = null
	var best_d := 8.0
	for n in player.get_tree().get_nodes_in_group(&"npc"):
		var d := (n as Node3D).global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = n
	if best == null:
		_notify("Nobody to talk to")
		return "none"
	return best.call(&"on_player_pick", player)


func _loot_near(pos: Vector3, radius: float) -> Node3D:
	var best: Node3D = null
	var best_d := radius
	for l in player.get_tree().get_nodes_in_group(&"loot"):
		var n := l as Node3D
		if n == null or n.get(&"taken"):
			continue
		var d := Vector2(n.global_position.x - pos.x, n.global_position.z - pos.z).length()
		if d <= best_d:
			best_d = d
			best = n
	return best


## V5: Z key / touch PICK - the nearest loot within 8 m (walks if needed).
func pickup_nearest() -> String:
	var best: Node3D = null
	var best_d := 8.0
	for l in player.get_tree().get_nodes_in_group(&"loot") + player.get_tree().get_nodes_in_group(&"gatherable"):
		var n := l as Node3D
		if n == null or n.get(&"taken"):
			continue
		var d := n.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = n
	if best == null:
		_notify("Nothing to pick up")
		return "none"
	return best.call(&"on_player_pick", player)


## V5: quick potion slot 0 = HP, 1 = MP (keys 4 / 5, touch HP / MP).
func use_potion_quick(i: int) -> String:
	var inv := player.get_node_or_null(^"Inventory")
	if inv == null:
		return "none"
	var r: String = inv.call(&"use_quick", i)
	var msg := {"none": "No %s potions" % ("HP" if i == 0 else "MP"), "hp_full": "HP is already full", "mp_full": "MP is already full",
		"cooldown": "Potion not ready", "dead": "", "level": "Level too low"}
	if msg.get(r, "") != "":
		_notify(msg[r])
	return r


func try_pick_at(screen_pos: Vector2) -> bool:
	return _try_pick(screen_pos)


func _try_pick(screen_pos: Vector2) -> bool:
	var cam := player.get_viewport().get_camera_3d()
	if cam == null:
		return false
	var from := cam.project_ray_origin(screen_pos)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(screen_pos) * 120.0, MONSTER_MASK | PICKABLE_MASK | 1)
	q.collide_with_areas = true
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var col := hit.collider as Node3D
	# V5: loot drops and NPCs (vendor) handle their own click/tap.
	if col != null and col.has_method(&"on_player_pick"):
		if not player.call(&"is_dead"):
			col.call(&"on_player_pick", player)
		return true
	# Touch-friendly: a tap on the ground right next to a loot drop picks it.
	if col != null and not col.is_in_group(&"monster"):
		var near := _loot_near(hit.position, 1.0)
		if near != null and not player.call(&"is_dead"):
			near.call(&"on_player_pick", player)
			return true
	if col != null and col.is_in_group(&"monster"):
		# Selecting the current target again = attack (classic double-tap).
		if col == target:
			attack_pressed()
		else:
			set_target(col, false)
		return true
	return false


func _monsters_by_distance() -> Array:
	var list: Array = []
	for m in player.get_tree().get_nodes_in_group(&"monster"):
		var n := m as Node3D
		if is_valid_target(n) and n.global_position.distance_to(player.global_position) <= tab_range:
			list.append(n)
	list.sort_custom(func(a: Node3D, b: Node3D): return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	return list


func _nearest_monster() -> Node3D:
	var list := _monsters_by_distance()
	return list[0] if not list.is_empty() else null


func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_update_indicator(delta)
	if attributes.call(&"is_dead"):
		if target != null:
			set_target(null)
		return
	if target != null and not is_valid_target(target):
		set_target(null)
		attack_result.emit("target_lost")
	# Pending hit lands at the swing's hit point.
	if _pending_hit >= 0.0:
		_pending_hit -= delta
		if _pending_hit < 0.0:
			_resolve_hit()
	if target == null or not _engaged:
		return
	if player.call(&"has_move_input"):
		_approach = false
	var to := target.global_position - player.global_position
	to.y = 0.0
	if to.length() > attack_range():
		if _approach:
			player.call(&"move_to", target.global_position - to.normalized() * (attack_range() * 0.7))
		return
	_approach = false
	player.call(&"stop_moving")
	player.call(&"face_towards_world", to)
	if auto_attack and _cooldown <= 0.0 and _pending_hit < 0.0:
		perform_attack()


## One basic attack. Returns "ok", "dead", "no_target", "out_of_range", "cooldown".
func perform_attack() -> String:
	var r := _check_attack()
	attack_result.emit(r)
	if r != "ok":
		return r
	_cooldown = attack_interval()
	animator.call(&"play_attack")
	_pending_target = target
	_pending_hit = SWING_TIME * HIT_POINT
	player.call(&"face_towards_world", target.global_position - player.global_position)
	return r


func _check_attack() -> String:
	if attributes.call(&"is_dead"):
		return "dead"
	if target == null or not is_valid_target(target):
		return "no_target"
	var to := target.global_position - player.global_position
	to.y = 0.0
	if to.length() > attack_range() + 0.3:
		return "out_of_range"
	if _cooldown > 0.0 or _pending_hit >= 0.0:
		return "cooldown"
	return "ok"


func _resolve_hit() -> void:
	var t := _pending_target
	_pending_target = null
	if t == null or not is_valid_target(t) or attributes.call(&"is_dead"):
		return
	var to := t.global_position - player.global_position
	to.y = 0.0
	if to.length() > attack_range() + 1.0:      # target escaped during the swing
		attacked.emit(t, 0.0)
		return
	var res := Calc.calculate(attributes.call(&"get_combat_stats"), t.call(&"get_combat_stats"), Calc.Kind.PHYSICAL, {"rng": _rng})
	var fb := get_tree().get_first_node_in_group(&"combat_feedback")
	var head := t.global_position + Vector3.UP * 1.8
	if not res["hit"]:
		if fb:
			fb.call(&"show_text", head, "MISS", Color(0.8, 0.8, 0.8))
		attacked.emit(t, 0.0)
		return
	var dealt: float = t.get_node(^"Health").call(&"take_damage", res["amount"], player, true)
	if fb:
		fb.call(&"show_damage", head, dealt, res["crit"])
		fb.call(&"log_line", "%s%d damage to %s" % ["Critical! " if res["crit"] else "", int(round(dealt)), t.call(&"get_display_name")],
			Color(1.0, 0.85, 0.4) if res["crit"] else Color(0.95, 0.9, 0.75))
	attacked.emit(t, dealt)


func _notify(text: String) -> void:
	var hud := get_tree().get_first_node_in_group(&"character_hud")
	if hud != null:
		hud.call(&"notify", text)


# ----------------------------------------------------------- target indicator
func _build_indicator() -> void:
	_indicator = Node3D.new()
	_indicator.name = "TargetIndicator"
	_indicator.top_level = true
	_indicator.visible = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.22, 0.18)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.72
	torus.rings = 24
	torus.ring_segments = 4
	torus.material = mat
	ring.mesh = torus
	ring.name = "Ring"
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_indicator.add_child(ring)
	var arrow := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.14
	cone.bottom_radius = 0.0
	cone.height = 0.3
	cone.radial_segments = 6
	cone.rings = 1
	cone.material = mat
	arrow.mesh = cone
	arrow.name = "Arrow"
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_indicator.add_child(arrow)
	add_child(_indicator)


func _update_indicator(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		_indicator.visible = false
		return
	_indicator.visible = true
	var s: float = 1.0
	var st = target.get(&"stats")
	if st != null:
		s = maxf(0.8, float(st.model_size))
	_indicator.global_position = target.global_position + Vector3.UP * 0.06
	_indicator.scale = Vector3.ONE * s
	_indicator.rotate_y(delta * 1.5)
	var arrow := _indicator.get_node(^"Arrow") as Node3D
	arrow.position.y = 2.6 + sin(Time.get_ticks_msec() * 0.006) * 0.12
