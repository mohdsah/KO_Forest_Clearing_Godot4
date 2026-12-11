class_name PlayerCharacter
extends CharacterBody3D
## Reusable third-person MMORPG player (root of PlayerCharacter.tscn).
##  Keyboard : WASD / arrows move (camera-relative), Shift hold = run,
##             R = walk/run toggle, Space = jump, left click = click-to-move
##  Touch    : on-screen joystick (TouchControls) -> set_virtual_move(),
##             run button -> toggle_run(); legacy invisible left-half stick when
##             no TouchControls are present.
## Death locks input; respawn after `respawn_delay` at the map spawn point.
## Contract with V2 systems: group "player", child "Health" (monster AI).

signal respawned

@export var walk_speed := 3.5
@export var run_speed := 6.5
@export var jump_velocity := 5.0
@export var enable_jump := true
@export var turn_speed := 12.0
@export var respawn_delay := 4.0
## Invisible left-half touch stick (V2 behaviour); TouchControls disables it.
@export var legacy_touch_stick := true
@export var spawn_faction := "karus"

var run_toggled := false
## V4: true while a full-screen menu (class select) is open.
var input_locked := false
var virtual_move := Vector2.ZERO
var _click_target = null
var _path := PackedVector3Array()
var _press_pos := Vector2.ZERO
var _stick_index := -1
var _stick_origin := Vector2.ZERO
var _stick_vec := Vector2.ZERO
var _gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))

@onready var model: Node3D = $Model
@onready var health: Node = $Health
@onready var attributes: Node = $Attributes
@onready var animator: Node = $Animator
@onready var camera_rig: Node3D = $CameraRig


func _ready() -> void:
	add_to_group(&"player")
	ensure_input_actions()
	var cd = attributes.get(&"class_data")
	if cd != null:
		walk_speed = cd.walk_speed
		run_speed = cd.run_speed
	health.connect(&"damaged", func(_a: float, _s: Node): animator.call(&"play_hit"))
	attributes.connect(&"died", _on_died)


static func ensure_input_actions() -> void:
	var map := {
		&"move_forward": [KEY_W, KEY_UP], &"move_back": [KEY_S, KEY_DOWN],
		&"move_left": [KEY_A, KEY_LEFT], &"move_right": [KEY_D, KEY_RIGHT],
		&"jump": [KEY_SPACE], &"run": [KEY_SHIFT], &"toggle_run": [KEY_R],
		&"attack": [KEY_F], &"target_nearest": [KEY_TAB], &"status_panel": [KEY_C],
		&"skill_1": [KEY_1], &"skill_2": [KEY_2], &"skill_3": [KEY_3],
		# V5
		&"potion_hp": [KEY_4], &"potion_mp": [KEY_5], &"inventory": [KEY_I, KEY_B], &"pickup": [KEY_Z],
		# V6
		&"interact": [KEY_E], &"quest_log": [KEY_L, KEY_J]}
	for action in map:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


# ------------------------------------------------------------------ API
func set_virtual_move(v: Vector2) -> void:
	virtual_move = v.limit_length(1.0)


func toggle_run() -> void:
	run_toggled = not run_toggled


func set_run(on: bool) -> void:
	run_toggled = on


## Shift inverts the toggle (hold to run while walking, or to walk while running).
func is_running() -> bool:
	return run_toggled != Input.is_action_pressed(&"run")


func is_dead() -> bool:
	return attributes.call(&"is_dead")


## Click-to-move. V6: follows a navmesh path (around the village well,
## houses and fences) when the navigation map is ready; straight line otherwise.
func move_to(world_pos: Vector3) -> void:
	_click_target = world_pos
	_path = PackedVector3Array()
	var map := get_world_3d().navigation_map
	if map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0:
		var p := NavigationServer3D.map_get_path(map, global_position, world_pos, true)
		if p.size() >= 2 and Vector2(p[-1].x - world_pos.x, p[-1].z - world_pos.z).length() < 1.6:
			p.remove_at(0)
			_path = p


func stop_moving() -> void:
	_click_target = null
	_path = PackedVector3Array()


func get_move_path() -> PackedVector3Array:
	return _path


func get_move_input() -> Vector2:
	if input_locked:
		return Vector2.ZERO
	var v := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if virtual_move != Vector2.ZERO:
		v = virtual_move
	elif _stick_vec != Vector2.ZERO:
		v = _stick_vec
	return v


func has_move_input() -> bool:
	return get_move_input() != Vector2.ZERO


func get_stick_index() -> int:
	return _stick_index


func face_towards_world(dir: Vector3) -> void:
	if Vector2(dir.x, dir.z).length() > 0.01:
		model.rotation.y = atan2(-dir.x, -dir.z)


## Face a direction and point the camera behind it (spawning).
func face_towards(dir: Vector3) -> void:
	face_towards_world(dir)
	camera_rig.set(&"yaw", atan2(-dir.x, -dir.z))
	camera_rig.call(&"orbit", 0.0, 0.0, 0.0)
	camera_rig.call(&"snap_to_target")


func set_view_distance(d: float) -> void:
	camera_rig.call(&"set_far", d)


# ---------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_run"):
		toggle_run()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_press_pos = mb.position
		elif mb.position.distance_to(_press_pos) < 6.0:
			_click_move(mb.position)
		return
	if not legacy_touch_stick:
		return
	var t := event as InputEventScreenTouch
	if t != null:
		var half := get_viewport().get_visible_rect().size.x * 0.5
		if t.pressed and t.position.x < half and _stick_index == -1:
			_stick_index = t.index
			_stick_origin = t.position
		elif not t.pressed and t.index == _stick_index:
			_stick_index = -1
			_stick_vec = Vector2.ZERO
		return
	var d := event as InputEventScreenDrag
	if d != null and d.index == _stick_index:
		_stick_vec = ((d.position - _stick_origin) / 80.0).limit_length(1.0)


func _click_move(screen_pos: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or is_dead():
		return
	var from := cam.project_ray_origin(screen_pos)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(screen_pos) * 200.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		move_to(hit.position)


# -------------------------------------------------------------- physics
func _physics_process(delta: float) -> void:
	var dead := is_dead()
	var input := Vector2.ZERO if dead else get_move_input()
	var dir := Vector3.ZERO
	if input != Vector2.ZERO:
		_click_target = null
		_path = PackedVector3Array()
		var b: Basis = camera_rig.call(&"get_yaw_basis")
		var fwd := -b.z
		var right := b.x
		dir = (right * input.x - fwd * input.y)
		dir.y = 0.0
		dir = dir.normalized() * minf(1.0, input.length())
	elif _click_target != null and not dead:
		while _path.size() > 1 and Vector2(_path[0].x - global_position.x, _path[0].z - global_position.z).length() < 0.45:
			_path.remove_at(0)
		var goal: Vector3 = _path[0] if _path.size() > 1 else _click_target
		var to: Vector3 = goal - global_position
		to.y = 0.0
		var to_final: Vector3 = _click_target - global_position
		to_final.y = 0.0
		if to_final.length() < 0.35:
			_click_target = null
			_path = PackedVector3Array()
		else:
			dir = to.normalized()
	var speed := run_speed if is_running() else walk_speed
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif enable_jump and not dead and not input_locked and Input.is_action_just_pressed(&"jump"):
		velocity.y = jump_velocity
	move_and_slide()
	if dir.length() > 0.05:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * turn_speed))
	if global_position.y < -50.0:
		respawn()


func _on_died() -> void:
	_click_target = null
	_path = PackedVector3Array()
	virtual_move = Vector2.ZERO
	animator.call(&"play_death")
	await get_tree().create_timer(respawn_delay).timeout
	if is_inside_tree() and is_dead():
		respawn()


func respawn() -> void:
	var forest := get_tree().get_first_node_in_group(&"forest_map")
	var spawn := Transform3D(Basis.IDENTITY, Vector3(0, 2, 6))
	if forest != null:
		spawn = forest.call(&"get_player_spawn", spawn_faction)
	global_position = spawn.origin + Vector3.UP * 0.5
	velocity = Vector3.ZERO
	attributes.call(&"respawn")
	animator.call(&"revive")
	face_towards(-spawn.basis.z)
	respawned.emit()
