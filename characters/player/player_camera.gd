extends Node3D
## Third-person follow camera (CameraRig of PlayerCharacter).
##  Desktop: right-drag orbit, mouse wheel zoom.
##  Touch  : drag with a finger that is not used by a control = orbit,
##           two fingers = pinch zoom.
## Smooth follow (top_level rig), SpringArm3D keeps the camera out of walls.

@export var target_path: NodePath = ^".."
@export var height := 1.6
@export var follow_speed := 14.0
@export var zoom := 9.0
@export var min_zoom := 3.0
@export var max_zoom := 18.0
@export var mouse_sensitivity := 0.006
@export var touch_sensitivity := 0.008
@export var pitch_min := -1.3
@export var pitch_max := 0.25

var yaw := 0.0
var pitch := -0.45
var _rotating := false
var _touches: Dictionary = {}          # index -> position (unhandled touches only)
var _pinch_dist := 0.0
var target: Node3D

@onready var arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D


func _ready() -> void:
	target = get_node_or_null(target_path) as Node3D
	top_level = true
	if target != null:
		global_position = target.global_position + Vector3.UP * height
		if target is CollisionObject3D:
			arm.add_excluded_object((target as CollisionObject3D).get_rid())
	arm.spring_length = zoom
	_apply()


func snap_to_target() -> void:
	if target != null:
		global_position = target.global_position + Vector3.UP * height


func set_far(d: float) -> void:
	camera.far = d


## Horizontal basis used for camera-relative movement.
func get_yaw_basis() -> Basis:
	return Basis(Vector3.UP, yaw)


func set_zoom(z: float) -> void:
	zoom = clampf(z, min_zoom, max_zoom)
	arm.spring_length = zoom


func orbit(dx: float, dy: float, sens: float) -> void:
	yaw -= dx * sens
	pitch = clampf(pitch - dy * sens, pitch_min, pitch_max)
	_apply()


func _apply() -> void:
	rotation = Vector3(0, yaw, 0)
	arm.rotation = Vector3(pitch, 0, 0)


func _process(delta: float) -> void:
	if target == null:
		return
	var goal := target.global_position + Vector3.UP * height
	global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null:
		match mb.button_index:
			MOUSE_BUTTON_RIGHT:
				_rotating = mb.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					set_zoom(zoom - 1.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					set_zoom(zoom + 1.0)
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		if _rotating:
			orbit(mm.relative.x, mm.relative.y, mouse_sensitivity)
		return
	var st := event as InputEventScreenTouch
	if st != null:
		if st.pressed and not _is_reserved(st.index):
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		_pinch_dist = _pinch_distance()
		return
	var sd := event as InputEventScreenDrag
	if sd != null and _touches.has(sd.index):
		_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			var d := _pinch_distance()
			if _pinch_dist > 0.0:
				set_zoom(zoom - (d - _pinch_dist) * 0.03)
			_pinch_dist = d
		else:
			orbit(sd.relative.x, sd.relative.y, touch_sensitivity)


## Finger used by the player's legacy invisible stick?
func _is_reserved(index: int) -> bool:
	return target != null and target.has_method(&"get_stick_index") and target.call(&"get_stick_index") == index


func _pinch_distance() -> float:
	if _touches.size() < 2:
		return 0.0
	var pts: Array = _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1])
