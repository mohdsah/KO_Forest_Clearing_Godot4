class_name MonsterAI
extends Node
## Server-side monster brain (child node "AI" of a BaseMonster).
##
## States: IDLE -> PATROL -> (sees player) ALERT -> CHASE -> ATTACK
##         CHASE/ATTACK -> RETURN when the target is lost, dead or the monster
##         is dragged beyond its zone leash (it then heals to full, MMO-style).
## Detection: radius + field of view + line-of-sight ray, evaluated at
## `think_interval` (not every frame) to keep CPU cost low on phones.
## Passive monsters only fight back when hit. Pack members in the same zone
## assist each other within `assist_radius`.
## The AI only decides; the body (base_monster.gd) moves using
## `desired_velocity` and `face_direction`.

signal state_changed(old_state: int, new_state: int)
signal target_acquired(target: Node3D)
signal target_lost
signal attack_started(target: Node3D)
signal attack_landed(target: Node3D, damage: float)
signal attack_missed(target: Node3D)

const Stats = preload("res://gameplay/monster_stats.gd")
const Calc = preload("res://characters/combat/damage_calculator.gd")

enum State { IDLE, PATROL, ALERT, CHASE, ATTACK, RETURN, DEAD }
const STATE_NAMES := ["Idle", "Patrol", "Alert", "Chase", "Attack", "Return", "Dead"]
const WORLD_MASK := 1

@export var think_interval := 0.2
@export var repath_interval := 0.35
@export var alert_time := 0.45

var state: int = State.IDLE
var stats: Stats
var level := 1
var zone: Node3D
var target: Node3D
var body: CharacterBody3D
var agent: NavigationAgent3D
var health: Node
var desired_velocity := Vector3.ZERO
var face_direction := Vector3.ZERO

var _rng := RandomNumberGenerator.new()
var _think := 0.0
var _repath := 0.0
var _wait := 0.0
var _timer := 0.0
var _cooldown := 0.0
var _windup := -1.0
var _active := true


func setup(p_body: CharacterBody3D, p_agent: NavigationAgent3D, p_health: Node, p_stats: Stats, p_level: int, p_zone: Node3D) -> void:
	body = p_body
	agent = p_agent
	health = p_health
	stats = p_stats
	level = p_level
	zone = p_zone
	_rng.randomize()
	_think = _rng.randf() * think_interval      # spread work across frames
	if health != null:
		health.connect(&"damaged", _on_damaged)
	# Only the server (or offline game) runs monster AI.
	_active = not (multiplayer.has_multiplayer_peer() and not multiplayer.is_server())
	_set_state(State.PATROL)
	_pick_patrol_point()


func state_name() -> String:
	return STATE_NAMES[state]


func is_hostile() -> bool:
	return state in [State.ALERT, State.CHASE, State.ATTACK]


func kill() -> void:
	_set_state(State.DEAD)
	target = null
	desired_velocity = Vector3.ZERO


## Called by pack mates / when hit.
func alert_to(new_target: Node3D) -> void:
	if state in [State.DEAD, State.RETURN] or new_target == null:
		return
	if target == new_target and is_hostile():
		return
	target = new_target
	target_acquired.emit(target)
	_set_state(State.CHASE)


func _set_state(s: int) -> void:
	if s == state:
		return
	var old := state
	state = s
	_timer = 0.0
	if s == State.RETURN and agent != null and zone != null:
		agent.target_position = zone.global_position
	state_changed.emit(old, s)


func _physics_process(delta: float) -> void:
	if body == null or not _active or state == State.DEAD:
		desired_velocity = Vector3.ZERO
		return
	_timer += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	_think -= delta
	if _think <= 0.0:
		_think = think_interval
		_think_tick()
	match state:
		State.IDLE:
			desired_velocity = Vector3.ZERO
			_wait -= delta
			if _wait <= 0.0:
				_set_state(State.PATROL)
				_pick_patrol_point()
		State.PATROL:
			if agent.is_navigation_finished():
				_set_state(State.IDLE)
				_wait = _rng.randf_range(2.0, 5.0)
			else:
				_steer(stats.walk_speed)
		State.ALERT:
			desired_velocity = Vector3.ZERO
			if is_instance_valid(target):
				face_direction = _flat(target.global_position - body.global_position)
			if _timer >= alert_time:
				_set_state(State.CHASE)
		State.CHASE:
			_repath -= delta
			if _repath <= 0.0 and is_instance_valid(target):
				_repath = repath_interval
				agent.target_position = target.global_position
			_steer(stats.run_speed)
		State.ATTACK:
			desired_velocity = Vector3.ZERO
			if is_instance_valid(target):
				face_direction = _flat(target.global_position - body.global_position)
			_update_attack(delta)
		State.RETURN:
			if agent.is_navigation_finished() or _dist_flat(body.global_position, zone.global_position) < 1.5:
				if health != null:
					health.call(&"reset")
				_set_state(State.IDLE)
				_wait = 1.0
			else:
				_steer(stats.run_speed * 1.1)


func _think_tick() -> void:
	match state:
		State.IDLE, State.PATROL:
			if stats.aggressive:
				var t := _find_target()
				if t != null:
					target = t
					target_acquired.emit(t)
					_set_state(State.ALERT)
					_call_pack(t)
		State.CHASE, State.ATTACK:
			if not _target_valid():
				_lose_target()
				return
			if zone != null and not zone.call(&"is_within_leash", body.global_position):
				_lose_target()
				return
			var d := _dist_flat(body.global_position, target.global_position)
			if d > stats.lose_target_radius:
				_lose_target()
			elif state == State.CHASE and d <= stats.attack_range:
				_set_state(State.ATTACK)
			elif state == State.ATTACK and d > stats.attack_range * 1.3 and _windup < 0.0:
				_set_state(State.CHASE)


func _update_attack(delta: float) -> void:
	if _windup >= 0.0:
		_windup -= delta
		if _windup < 0.0:
			# Hit lands only if the target is still in reach.
			if _target_valid() and _dist_flat(body.global_position, target.global_position) <= stats.attack_range * 1.35:
				_land_hit()
		return
	if body.has_method(&"is_stunned") and body.call(&"is_stunned"):
		return
	if _cooldown <= 0.0 and _target_valid():
		_cooldown = stats.attack_cooldown
		_windup = stats.attack_windup
		attack_started.emit(target)


## V4: monster hits go through the shared DamageCalculator (defence, miss,
## crit, level difference). Players expose Attributes.get_combat_stats().
func _land_hit() -> void:
	# The target may have died (or respawned) during the wind-up.
	var th := target.get_node_or_null(^"Health") if is_instance_valid(target) else null
	if target == null or not is_instance_valid(target) or (th != null and th.get(&"is_dead")):
		_lose_target()
		return
	var mine: Dictionary = body.call(&"get_combat_stats") if body.has_method(&"get_combat_stats") else {"level": level, "attack": stats.damage_at(level)}
	var attrs := target.get_node_or_null(^"Attributes")
	var theirs: Dictionary = attrs.call(&"get_combat_stats") if attrs != null else {"level": 1}
	var res := Calc.calculate(mine, theirs, Calc.Kind.PHYSICAL, {"rng": _rng})
	var fb := body.get_tree().get_first_node_in_group(&"combat_feedback")
	if not res["hit"]:
		attack_missed.emit(target)
		if fb != null:
			fb.call(&"show_text", target.global_position + Vector3.UP * 2.0, "MISS", Color(0.8, 0.8, 0.8))
			fb.call(&"log_line", "%s misses you" % stats.display_name, Color(0.75, 0.75, 0.75))
		return
	var dmg: float = res["amount"]
	var dealt := dmg
	if th != null:
		dealt = th.call(&"take_damage", dmg, body, true)
	elif target.has_method(&"take_damage"):
		target.call(&"take_damage", dmg, body)
	if dealt <= 0.0:
		return
	if fb != null:
		fb.call(&"show_damage", target.global_position + Vector3.UP * 2.0, dealt, res["crit"], Color(1.0, 0.3, 0.25))
		fb.call(&"log_line", "%s hits you for %d%s" % [stats.display_name, int(round(dealt)), " (critical)" if res["crit"] else ""], Color(1.0, 0.5, 0.45))
	attack_landed.emit(target, dealt)


func _lose_target() -> void:
	target = null
	_windup = -1.0
	target_lost.emit()
	_set_state(State.RETURN)


func _target_valid() -> bool:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		return false
	var th := target.get_node_or_null(^"Health")
	return th == null or not th.get(&"is_dead")


func _find_target() -> Node3D:
	var best: Node3D = null
	var best_d: float = stats.detection_radius
	var fwd := face_direction if face_direction.length() > 0.1 else -body.global_basis.z
	var half_fov := deg_to_rad(stats.fov_degrees * 0.5)
	for p in body.get_tree().get_nodes_in_group(&"player"):
		var pl := p as Node3D
		if pl == null:
			continue
		var th := pl.get_node_or_null(^"Health")
		if th != null and th.get(&"is_dead"):
			continue
		var to := pl.global_position - body.global_position
		var d := Vector2(to.x, to.z).length()
		if d > best_d:
			continue
		if d > 3.0 and absf(_flat(fwd).angle_to(_flat(to))) > half_fov:
			continue
		if not _has_line_of_sight(pl):
			continue
		best = pl
		best_d = d
	return best


func _has_line_of_sight(t: Node3D) -> bool:
	var from := body.global_position + Vector3.UP * 1.0
	var to := t.global_position + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK)
	q.exclude = [body.get_rid()]
	return body.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _call_pack(t: Node3D) -> void:
	if zone == null:
		return
	for m in zone.get(&"alive"):
		if m == body or not is_instance_valid(m):
			continue
		if _dist_flat(m.global_position, body.global_position) <= stats.assist_radius:
			var ai := (m as Node).get_node_or_null(^"AI")
			if ai != null:
				ai.call(&"alert_to", t)


func _on_damaged(_amount: float, source: Node) -> void:
	if state in [State.DEAD, State.RETURN]:
		return
	var s := source as Node3D
	if s != null and s.is_in_group(&"player"):
		alert_to(s)
		_call_pack(s)


func _pick_patrol_point() -> void:
	if zone == null or agent == null:
		return
	var pts: PackedVector3Array = zone.call(&"get_patrol_points", 1, _rng)
	if pts.size() > 0:
		agent.target_position = pts[0]


func _steer(speed: float) -> void:
	var next := agent.get_next_path_position()
	var to := _flat(next - body.global_position)
	if to.length() < 0.05 and state == State.CHASE and is_instance_valid(target):
		to = _flat(target.global_position - body.global_position)   # off-mesh fallback
	if to.length() > 0.05:
		desired_velocity = to.normalized() * speed
		face_direction = to.normalized()
	else:
		desired_velocity = Vector3.ZERO


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


static func _dist_flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
