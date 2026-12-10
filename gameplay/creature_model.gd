class_name CreatureModel
extends Node3D
## Visual + procedural animation for knights and monsters (no skeleton).
## Reads the parent CharacterBody3D velocity for the walk cycle and drives the
## per-instance uniforms of creature.gdshader. 1 MeshInstance3D = 1 draw call.
##
## V3 additions (V2 API unchanged):
##  * build_knight_rig: equipment-free knight body + sockets Head, Body, Back,
##    RightHand, LeftHand. The hand sockets sit on shoulder nodes rotated on the
##    CPU with the SAME formula as the shader, so held items follow the arms.
##  * run_blend (bigger stride + forward lean), hit pose, death/revive.
##  * Animation LOD: beyond anim_lod_distance from the camera the uniforms are
##    updated every 4th frame (cheap crowds on phones).
## PLACEHOLDER ART: all meshes are procedural stand-ins, not final assets.

const Builder = preload("res://gameplay/creature_mesh_builder.gd")
const MATERIAL = preload("res://gameplay/creature_material.tres")

@export var auto_build_knight := false     # V2 legacy: knight with baked-in gear
@export var build_knight_rig := false      # V3: base body + equipment sockets
@export var stride_speed := 4.0            # m/s that maps to a full walk cycle amplitude
@export var hover_height := 0.0
@export var anim_lod_distance := 35.0
@export var cast_shadows := true:
	set(v):
		cast_shadows = v
		_apply_shadows()

var mesh_instance: MeshInstance3D
var sockets: Dictionary = {}               # name -> Node3D
## 0 = walk, 1 = run (set by CharacterAnimator).
var run_blend := 0.0
var _shoulder_r: Node3D
var _shoulder_l: Node3D
var _phase := 0.0
var _walk := 0.0
var _attack_t := -1.0
var _attack_len := 0.45
var _hit_t := -1.0
var _flash := 0.0
var _flap := 0.0
var _time := 0.0
var _dead := false
var _is_flyer := false
var _frame := 0
var _pending_delta := 0.0
var _lod_slot := 0


func _ready() -> void:
	_lod_slot = randi() % 4
	if build_knight_rig:
		setup_knight_rig()
	elif auto_build_knight:
		set_mesh(Builder.knight())


func set_mesh(mesh: Mesh) -> void:
	if mesh_instance == null:
		mesh_instance = MeshInstance3D.new()
		mesh_instance.name = "Body"
		mesh_instance.material_override = MATERIAL
		add_child(mesh_instance)
	mesh_instance.mesh = mesh
	_apply_shadows()


func build_creature(kind: String, variant: String, size: float, body: Color, accent: Color) -> void:
	_is_flyer = kind == "flyer"
	set_mesh(Builder.creature(kind, variant, size, body, accent))


## V3: equipment-free knight + sockets. Safe to call again (e.g. new skin colours).
func setup_knight_rig(skin := Color(0.86, 0.68, 0.55), hair := Color(0.25, 0.17, 0.1), tunic := Color(0.3, 0.33, 0.42)) -> void:
	set_mesh(Builder.knight_base(skin, hair, tunic))
	if not sockets.is_empty():
		return
	var root := Node3D.new()
	root.name = "Sockets"
	mesh_instance.add_child(root)
	for pair in [["Head", Builder.SOCKET_HEAD], ["Body", Builder.SOCKET_BODY], ["Back", Builder.SOCKET_BACK]]:
		var s := Node3D.new()
		s.name = pair[0]
		s.position = pair[1]
		root.add_child(s)
		sockets[pair[0]] = s
	var pivot := Vector3(0, Builder.SHOULDER_Y, 0)
	_shoulder_r = Node3D.new()
	_shoulder_r.name = "ShoulderR"
	_shoulder_r.position = pivot
	root.add_child(_shoulder_r)
	var rh := Node3D.new()
	rh.name = "RightHand"
	rh.position = Builder.HAND_R - pivot
	_shoulder_r.add_child(rh)
	sockets["RightHand"] = rh
	_shoulder_l = Node3D.new()
	_shoulder_l.name = "ShoulderL"
	_shoulder_l.position = pivot
	root.add_child(_shoulder_l)
	var lh := Node3D.new()
	lh.name = "LeftHand"
	lh.position = Builder.HAND_L - pivot
	_shoulder_l.add_child(lh)
	sockets["LeftHand"] = lh


func get_socket(socket_name: String) -> Node3D:
	return sockets.get(socket_name)


func set_tint(c: Color) -> void:
	if mesh_instance:
		mesh_instance.set_instance_shader_parameter(&"tint", c)


func play_attack(duration := 0.45) -> void:
	_attack_len = maxf(duration, 0.1)
	_attack_t = 0.0


## pose = true adds a short flinch (V3 player); monsters keep the V2 flash only.
func play_hit(pose := false) -> void:
	_flash = 1.0
	if pose:
		_hit_t = 0.0


func is_attacking() -> bool:
	return _attack_t >= 0.0


func play_death() -> void:
	_dead = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "rotation:z", 1.45, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", -0.25 if not _is_flyer else -1.1, 0.8)


func reset_pose() -> void:
	_dead = false
	_attack_t = -1.0
	_hit_t = -1.0
	rotation = Vector3(0, rotation.y, 0)
	position = Vector3.ZERO


func _apply_shadows() -> void:
	if mesh_instance == null:
		return
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.cast_shadow = mode
	for gi in mesh_instance.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = mode


func _process(delta: float) -> void:
	if mesh_instance == null:
		return
	_frame += 1
	_pending_delta += delta
	# Animation LOD for distant creatures.
	var cam := get_viewport().get_camera_3d()
	if cam != null and anim_lod_distance > 0.0 and _frame % 4 != _lod_slot:
		if cam.global_position.distance_squared_to(global_position) > anim_lod_distance * anim_lod_distance:
			return
	var dt := _pending_delta
	_pending_delta = 0.0
	_time += dt
	var host := get_parent() as CharacterBody3D
	var speed := 0.0
	if host != null and not _dead:
		speed = Vector2(host.velocity.x, host.velocity.z).length()
	_walk = lerpf(_walk, clampf(speed / stride_speed, 0.0, 1.0), minf(1.0, dt * 8.0))
	_phase = fmod(_phase + dt * (1.5 + speed * 2.4), TAU * 2.0)
	var attack := 0.0
	if _attack_t >= 0.0:
		_attack_t += dt / _attack_len
		attack = sin(clampf(_attack_t, 0.0, 1.0) * PI)
		if _attack_t >= 1.0:
			_attack_t = -1.0
	var hit_lean := 0.0
	if _hit_t >= 0.0:
		_hit_t += dt / 0.35
		hit_lean = sin(clampf(_hit_t, 0.0, 1.0) * PI) * 0.28
		if _hit_t >= 1.0:
			_hit_t = -1.0
	_flash = maxf(0.0, _flash - dt * 5.0)
	_flap += dt * (9.0 if speed > 0.3 else 5.0)
	var swing := lerpf(1.0, 1.35, run_blend)
	mesh_instance.set_instance_shader_parameter(&"walk_phase", _phase)
	mesh_instance.set_instance_shader_parameter(&"walk_amount", _walk)
	mesh_instance.set_instance_shader_parameter(&"attack_amount", attack)
	mesh_instance.set_instance_shader_parameter(&"hit_flash", _flash)
	mesh_instance.set_instance_shader_parameter(&"flap_phase", _flap)
	mesh_instance.set_instance_shader_parameter(&"swing_scale", swing)
	# Sockets follow the arms: identical to creature.gdshader groups 1 and 3.
	if _shoulder_l != null:
		_shoulder_l.rotation.x = sin(_phase) * Builder.LIMB_SWING * swing * _walk
		_shoulder_r.rotation.x = -sin(_phase) * Builder.LIMB_SWING * swing * 0.6 * _walk * (1.0 - attack) + attack * 1.9
	if not _dead:
		var bob := sin(_time * 2.0) * 0.015 + absf(sin(_phase)) * 0.04 * _walk
		if _is_flyer:
			bob = hover_height + sin(_time * 2.2) * 0.12
		mesh_instance.position.y = bob
		rotation.x = -0.12 * run_blend * _walk + hit_lean
