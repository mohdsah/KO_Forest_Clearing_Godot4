extends Node
## Knight Online-style targeting + auto-attack for the test player.
## Child of the player; works alongside test_player.gd without replacing it.
##   Click / tap a monster : select target and walk to it, then auto-attack
##   Tab                   : target the nearest monster
##   Esc                   : clear target
## Moving with WASD / the stick cancels the auto-walk but keeps the target.
## Input reaches this child BEFORE the controller, so a click on a monster is
## consumed here and does not trigger click-to-move.

signal target_changed(target: Node3D)
signal experience_changed(total: int)

const MONSTER_MASK := 4          # physics layer 3 = monster

@export var attack_range := 2.4
@export var attack_interval := 1.1
@export var damage_min := 18.0
@export var damage_max := 28.0
@export var respawn_delay := 4.0
@export var tab_range := 25.0

var target: Node3D
var experience := 0
var _cooldown := 0.0
var _approach := false
var _press_pos := Vector2.ZERO
var _touch_start := {}

@onready var player: CharacterBody3D = get_parent()
@onready var health: Node = get_parent().get_node(^"Health")
@onready var model: Node3D = get_parent().get_node(^"Model")


func _ready() -> void:
	health.connect(&"died", _on_player_died)
	player.add_to_group(&"player")


func add_experience(amount: int) -> void:
	experience += amount
	experience_changed.emit(experience)


func set_target(t: Node3D, approach := true) -> void:
	target = t
	_approach = approach and t != null
	target_changed.emit(t)


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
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
	if key != null and key.pressed and not key.echo:
		if key.keycode == KEY_TAB:
			set_target(_nearest_monster())
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_ESCAPE:
			set_target(null)


func _try_pick(screen_pos: Vector2) -> bool:
	var cam := player.get_viewport().get_camera_3d()
	if cam == null:
		return false
	var from := cam.project_ray_origin(screen_pos)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(screen_pos) * 120.0, MONSTER_MASK | 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var col := hit.collider as Node
	if col != null and col.is_in_group(&"monster"):
		set_target(col as Node3D)
		return true
	return false


func _nearest_monster() -> Node3D:
	var best: Node3D = null
	var best_d := tab_range
	for m in player.get_tree().get_nodes_in_group(&"monster"):
		var n := m as Node3D
		if n == null or not _alive(n):
			continue
		var d := n.global_position.distance_to(player.global_position)
		if d < best_d:
			best = n
			best_d = d
	return best


func _alive(n: Node3D) -> bool:
	if n == null or not is_instance_valid(n) or not n.is_inside_tree():
		return false
	var h := n.get_node_or_null(^"Health")
	return h != null and not h.get(&"is_dead")


func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if health.get(&"is_dead"):
		return
	if target != null and not _alive(target):
		set_target(null)
	if target == null:
		return
	if player.call(&"has_move_input"):
		_approach = false
	var to := target.global_position - player.global_position
	to.y = 0.0
	var d := to.length()
	if d > attack_range:
		if _approach:
			player.call(&"move_to", target.global_position - to.normalized() * (attack_range * 0.7))
		return
	_approach = false
	player.call(&"stop_moving")
	player.call(&"face_towards_world", to)
	if _cooldown <= 0.0:
		_cooldown = attack_interval
		model.call(&"play_attack", 0.4)
		var th := target.get_node_or_null(^"Health")
		if th != null:
			th.call(&"take_damage", randf_range(damage_min, damage_max), player)


func _on_player_died(_source: Node) -> void:
	set_target(null)
	model.call(&"play_death")
	await get_tree().create_timer(respawn_delay).timeout
	var forest := get_tree().get_first_node_in_group(&"forest_map")
	var spawn := Transform3D(Basis.IDENTITY, Vector3(0, 2, 6))
	if forest != null:
		spawn = forest.call(&"get_player_spawn", "karus")
	player.global_position = spawn.origin + Vector3.UP * 0.5
	player.velocity = Vector3.ZERO
	model.call(&"reset_pose")
	health.call(&"reset")
