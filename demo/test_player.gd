extends CharacterBody3D
## Minimal Knight Online-style test controller (replace with your own).
##  WASD / arrows : move (camera relative)     Shift : run     Space : jump
##  Left click    : click-to-move (KO style)   Right drag : orbit camera
##  Mouse wheel   : zoom
##  Touch         : left half = virtual stick, right half drag = orbit

@export var walk_speed := 5.0
@export var run_multiplier := 1.6
@export var jump_velocity := 5.0
@export var mouse_sensitivity := 0.006
@export var min_zoom := 3.0
@export var max_zoom := 18.0

var _yaw := 0.0
var _pitch := -0.45
var _gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
var _click_target = null
var _rotating := false
var _press_pos := Vector2.ZERO
var _stick_index := -1
var _stick_origin := Vector2.ZERO
var _stick_vec := Vector2.ZERO
var _look_index := -1

@onready var _pivot: Node3D = $CameraPivot
@onready var _arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var _camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var _model: Node3D = $Model


func _ready() -> void:
	add_to_group(&"player")
	_ensure_actions()
	_arm.add_excluded_object(get_rid())
	_apply_camera()


func set_view_distance(d: float) -> void:
	_camera.far = d


# --- V2 API used by player_combat.gd (movement code below is unchanged) ---
func move_to(world_pos: Vector3) -> void:
	_click_target = world_pos


func stop_moving() -> void:
	_click_target = null


func has_move_input() -> bool:
	return _stick_vec != Vector2.ZERO or Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back") != Vector2.ZERO


## Turn the model (not the camera) towards a world direction.
func face_towards_world(dir: Vector3) -> void:
	if Vector2(dir.x, dir.z).length() > 0.01:
		_model.rotation.y = atan2(-dir.x, -dir.z)


func face_towards(dir: Vector3) -> void:
	_yaw = atan2(-dir.x, -dir.z)
	_model.rotation.y = _yaw
	_apply_camera()


static func _ensure_actions() -> void:
	var map := {
		&"move_forward": [KEY_W, KEY_UP], &"move_back": [KEY_S, KEY_DOWN],
		&"move_left": [KEY_A, KEY_LEFT], &"move_right": [KEY_D, KEY_RIGHT],
		&"jump": [KEY_SPACE], &"run": [KEY_SHIFT]}
	for action in map:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_RIGHT:
				_rotating = mb.pressed
			MOUSE_BUTTON_WHEEL_UP:
				_arm.spring_length = clampf(_arm.spring_length - 1.0, min_zoom, max_zoom)
			MOUSE_BUTTON_WHEEL_DOWN:
				_arm.spring_length = clampf(_arm.spring_length + 1.0, min_zoom, max_zoom)
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_press_pos = mb.position
				elif mb.position.distance_to(_press_pos) < 6.0:
					_click_move(mb.position)
	elif event is InputEventMouseMotion and _rotating:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * mouse_sensitivity
		_pitch = clampf(_pitch - mm.relative.y * mouse_sensitivity, -1.3, 0.25)
		_apply_camera()
	elif event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var half := get_viewport().get_visible_rect().size.x * 0.5
		if t.pressed:
			if t.position.x < half and _stick_index == -1:
				_stick_index = t.index
				_stick_origin = t.position
			elif _look_index == -1:
				_look_index = t.index
		else:
			if t.index == _stick_index:
				_stick_index = -1
				_stick_vec = Vector2.ZERO
			elif t.index == _look_index:
				_look_index = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _stick_index:
			_stick_vec = ((d.position - _stick_origin) / 80.0).limit_length(1.0)
		elif d.index == _look_index:
			_yaw -= d.relative.x * mouse_sensitivity
			_pitch = clampf(_pitch - d.relative.y * mouse_sensitivity, -1.3, 0.25)
			_apply_camera()


func _apply_camera() -> void:
	_pivot.rotation = Vector3(0, _yaw, 0)
	_arm.rotation = Vector3(_pitch, 0, 0)


func _click_move(screen_pos: Vector2) -> void:
	var from := _camera.project_ray_origin(screen_pos)
	var to := from + _camera.project_ray_normal(screen_pos) * 200.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_click_target = hit.position


func _physics_process(delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var hp := get_node_or_null(^"Health")
	if hp != null and hp.get(&"is_dead"):
		input = Vector2.ZERO
		_click_target = null
		_stick_vec = Vector2.ZERO
	if _stick_vec != Vector2.ZERO:
		input = _stick_vec
	var dir := Vector3.ZERO
	if input != Vector2.ZERO:
		_click_target = null
		var b := _pivot.global_transform.basis
		var fwd := Vector3(-b.z.x, 0, -b.z.z).normalized()
		var right := Vector3(b.x.x, 0, b.x.z).normalized()
		dir = (right * input.x - fwd * input.y).normalized()
	elif _click_target != null:
		var to: Vector3 = _click_target - global_position
		to.y = 0
		if to.length() < 0.35:
			_click_target = null
		else:
			dir = to.normalized()
	var speed := walk_speed * (run_multiplier if Input.is_action_pressed(&"run") else 1.0)
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed(&"jump"):
		velocity.y = jump_velocity
	move_and_slide()
	if dir != Vector3.ZERO:
		var target_yaw := atan2(-dir.x, -dir.z)
		_model.rotation.y = lerp_angle(_model.rotation.y, target_yaw, minf(1.0, delta * 12.0))
