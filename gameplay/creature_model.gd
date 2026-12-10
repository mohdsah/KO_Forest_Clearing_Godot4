class_name CreatureModel
extends Node3D
## Visual + procedural animation for knights and monsters (no skeleton).
## Reads the parent CharacterBody3D velocity for the walk cycle and drives the
## per-instance uniforms of creature.gdshader. 1 MeshInstance3D = 1 draw call.

const Builder = preload("res://gameplay/creature_mesh_builder.gd")
const MATERIAL = preload("res://gameplay/creature_material.tres")

@export var auto_build_knight := false
@export var stride_speed := 4.0        # m/s that maps to a full walk cycle amplitude
@export var hover_height := 0.0

var mesh_instance: MeshInstance3D
var _phase := 0.0
var _walk := 0.0
var _attack_t := -1.0
var _attack_len := 0.45
var _flash := 0.0
var _flap := 0.0
var _time := 0.0
var _dead := false
var _is_flyer := false


func _ready() -> void:
	if auto_build_knight:
		set_mesh(Builder.knight())


func set_mesh(mesh: Mesh) -> void:
	if mesh_instance == null:
		mesh_instance = MeshInstance3D.new()
		mesh_instance.name = "Body"
		mesh_instance.material_override = MATERIAL
		add_child(mesh_instance)
	mesh_instance.mesh = mesh


func build_creature(kind: String, variant: String, size: float, body: Color, accent: Color) -> void:
	_is_flyer = kind == "flyer"
	set_mesh(Builder.creature(kind, variant, size, body, accent))


func set_tint(c: Color) -> void:
	if mesh_instance:
		mesh_instance.set_instance_shader_parameter(&"tint", c)


func play_attack(duration := 0.45) -> void:
	_attack_len = maxf(duration, 0.1)
	_attack_t = 0.0


func play_hit() -> void:
	_flash = 1.0


func play_death() -> void:
	_dead = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "rotation:z", 1.45, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", -0.25 if not _is_flyer else -1.1, 0.8)


func reset_pose() -> void:
	_dead = false
	rotation = Vector3(0, rotation.y, 0)
	position = Vector3.ZERO


func _process(delta: float) -> void:
	if mesh_instance == null:
		return
	_time += delta
	var host := get_parent() as CharacterBody3D
	var speed := 0.0
	if host != null and not _dead:
		speed = Vector2(host.velocity.x, host.velocity.z).length()
	_walk = lerpf(_walk, clampf(speed / stride_speed, 0.0, 1.0), minf(1.0, delta * 8.0))
	_phase = fmod(_phase + delta * (1.5 + speed * 2.4), TAU * 2.0)
	var attack := 0.0
	if _attack_t >= 0.0:
		_attack_t += delta / _attack_len
		attack = sin(clampf(_attack_t, 0.0, 1.0) * PI)
		if _attack_t >= 1.0:
			_attack_t = -1.0
	_flash = maxf(0.0, _flash - delta * 5.0)
	_flap += delta * (9.0 if speed > 0.3 else 5.0)
	mesh_instance.set_instance_shader_parameter(&"walk_phase", _phase)
	mesh_instance.set_instance_shader_parameter(&"walk_amount", _walk)
	mesh_instance.set_instance_shader_parameter(&"attack_amount", attack)
	mesh_instance.set_instance_shader_parameter(&"hit_flash", _flash)
	mesh_instance.set_instance_shader_parameter(&"flap_phase", _flap)
	if not _dead:
		# Idle breathing / walking bob (flyers hover).
		var bob := sin(_time * 2.0) * 0.015 + absf(sin(_phase)) * 0.04 * _walk
		if _is_flyer:
			bob = hover_height + sin(_time * 2.2) * 0.12
		mesh_instance.position.y = bob
