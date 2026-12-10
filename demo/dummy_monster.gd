extends CharacterBody3D
## Placeholder monster that proves the spawn -> navmesh -> patrol -> leash
## pipeline. Swap for your real monster scene; keep setup_spawn() + `died`.

signal died(killer: Node)

@export var walk_speed := 2.2
@export var return_speed := 4.0

var zone: Node3D
var level := 1
var _rng := RandomNumberGenerator.new()
var _wait := 0.0
var _returning := false
var _gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))

@onready var _agent: NavigationAgent3D = $NavigationAgent3D
@onready var _label: Label3D = $Label3D
@onready var _body: Node3D = $Body


## Called by MonsterSpawnManager right after the monster enters the tree.
func setup_spawn(spawn_zone: Node3D, spawn_level: int, _manager: Node) -> void:
	zone = spawn_zone
	level = spawn_level
	_rng.randomize()
	_label.text = "%s  Lv.%d" % [String(zone.get(&"monster_type")).capitalize(), level]
	var tint := Color.from_hsv(_rng.randf(), 0.35, 0.55)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	(_body.get_child(0) as MeshInstance3D).material_override = mat
	# Emerge from cover: first walk into the patrol area.
	_wait = 0.3
	_pick_next()


func _pick_next() -> void:
	if zone == null:
		return
	var pts: PackedVector3Array = zone.call(&"get_patrol_points", 1, _rng)
	_agent.target_position = pts[0]
	_returning = false


func kill(killer: Node = null) -> void:
	died.emit(killer)
	queue_free()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0
	var horizontal := Vector3.ZERO
	if zone != null:
		if not _returning and not zone.call(&"is_within_leash", global_position):
			_returning = true
			_agent.target_position = zone.global_position
		if _wait > 0.0:
			_wait -= delta
		elif _agent.is_navigation_finished():
			_wait = _rng.randf_range(1.5, 4.5)
			_pick_next()
		else:
			var next := _agent.get_next_path_position()
			var to := next - global_position
			to.y = 0.0
			if to.length() > 0.05:
				horizontal = to.normalized() * (return_speed if _returning else walk_speed)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	move_and_slide()
	if horizontal.length() > 0.1:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-horizontal.x, -horizontal.z), minf(1.0, delta * 8.0))
