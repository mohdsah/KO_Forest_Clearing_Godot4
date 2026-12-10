extends Node
## Knight Online-style targeting + auto-attack for PlayerCharacter (V3).
##   Click / tap a monster : select target, walk to it, auto-attack
##   Tab / target button   : nearest monster
##   F / attack button     : attack current target (or target nearest first)
##   Esc                   : clear target
## Damage comes from CharacterAttributes.roll_damage(); EXP from kills goes to
## the attributes. Input reaches this child before the player root, so a click
## on a monster is consumed here and does not trigger click-to-move.

signal target_changed(target: Node3D)
signal attacked(target: Node3D, damage: float)

const MONSTER_MASK := 4          # physics layer 3 = monster

@export var attack_range := 2.4
@export var attack_interval := 1.1
@export var tab_range := 25.0
@export var auto_attack := true

var target: Node3D
var _cooldown := 0.0
var _approach := false
var _engaged := false
var _press_pos := Vector2.ZERO
var _touch_start := {}

@onready var player: CharacterBody3D = get_parent()
@onready var attributes: Node = get_parent().get_node(^"Attributes")
@onready var animator: Node = get_parent().get_node(^"Animator")


## Kept for BaseMonster kill rewards (it looks for add_experience).
func add_experience(amount: int) -> void:
	attributes.call(&"add_exp", amount)


func set_target(t: Node3D, approach := true) -> void:
	target = t
	_approach = approach and t != null
	_engaged = t != null
	target_changed.emit(t)


func target_nearest() -> Node3D:
	set_target(_nearest_monster())
	return target


## Attack button: engage current target, or pick the nearest one.
func attack_pressed() -> void:
	if target == null or not _alive(target):
		target_nearest()
	elif target != null:
		_approach = true
		_engaged = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"target_nearest"):
		target_nearest()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"attack"):
		attack_pressed()
		return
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
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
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
	if attributes.call(&"is_dead"):
		if target != null:
			set_target(null)
		return
	if target != null and not _alive(target):
		set_target(null)
	if target == null or not _engaged:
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
	if auto_attack and _cooldown <= 0.0:
		perform_attack()


func perform_attack() -> float:
	if target == null or not _alive(target):
		return 0.0
	_cooldown = attack_interval
	animator.call(&"play_attack")
	var dmg: float = attributes.call(&"roll_damage")
	var th := target.get_node_or_null(^"Health")
	var dealt := 0.0
	if th != null:
		dealt = th.call(&"take_damage", dmg, player)
	attacked.emit(target, dealt)
	return dealt
