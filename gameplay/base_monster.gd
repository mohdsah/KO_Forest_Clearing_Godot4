class_name BaseMonster
extends CharacterBody3D
## Generic monster body: procedural model + HealthComponent + MonsterAI +
## NavigationAgent3D. MonsterSpawnManager calls setup_spawn(); the monster type
## comes from the zone's `monster_type` -> MonsterDatabase -> MonsterStats.
## Emits `died(killer)` (used by the spawn manager for respawning) and frees
## itself a few seconds later.

signal died(killer: Node)

const DB = preload("res://gameplay/monster_database.gd")
const Stats = preload("res://gameplay/monster_stats.gd")

@export var corpse_time := 3.0
@export var label_distance := 28.0

var stats: Stats
var level := 1
var zone: Node3D
var is_dead := false
var _gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
var _last_hp := -1.0

@onready var model: Node3D = $Model
@onready var health: Node = $Health
@onready var ai: Node = $AI
@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var label: Label3D = $Label3D
@onready var shape_node: CollisionShape3D = $CollisionShape3D


func setup_spawn(spawn_zone: Node3D, spawn_level: int, _manager: Node) -> void:
	zone = spawn_zone
	level = spawn_level
	stats = DB.get_stats(String(zone.get(&"monster_type"))) as Stats
	model.call(&"build_creature", stats.body_kind, stats.model_variant, stats.model_size, stats.body_color, stats.accent_color)
	model.set(&"hover_height", stats.hover_height)
	model.set(&"stride_speed", stats.run_speed * 0.7)
	health.call(&"reset", stats.max_health_at(level))
	var capsule := (shape_node.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	capsule.radius = stats.collision_radius
	capsule.height = maxf(capsule.radius * 2.0 + 0.1, 1.2 * stats.model_size)
	shape_node.shape = capsule
	shape_node.position.y = capsule.height * 0.5
	ai.call(&"setup", self, agent, health, stats, level, zone)
	ai.connect(&"attack_started", func(_t: Node3D): model.call(&"play_attack", stats.attack_windup + 0.25))
	health.connect(&"damaged", _on_damaged)
	health.connect(&"died", _on_died)
	label.position.y = (1.25 + stats.hover_height) * stats.model_size + 0.6
	label.visibility_range_end = label_distance
	# V3: no monster shadows on LOW quality (performance).
	var forest := get_tree().get_first_node_in_group(&"forest_map")
	if forest != null and forest.get(&"config") != null:
		model.set(&"cast_shadows", int(forest.get(&"config").quality) > 0)
	_update_label()


func get_display_name() -> String:
	return "%s Lv.%d" % [stats.display_name if stats else "Monster", level]


## Convenience for combat code that targets the body directly.
func take_damage(amount: float, source: Node = null) -> float:
	return health.call(&"take_damage", amount, source)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0
	var dv: Vector3 = Vector3.ZERO if is_dead or ai == null else ai.get(&"desired_velocity")
	velocity.x = dv.x
	velocity.z = dv.z
	move_and_slide()
	if not is_dead and ai != null:
		var fd: Vector3 = ai.get(&"face_direction")
		if fd.length() > 0.1:
			model.rotation.y = lerp_angle(model.rotation.y, atan2(-fd.x, -fd.z), minf(1.0, delta * 10.0))
	var hp: float = health.get(&"health")
	if hp != _last_hp:
		_update_label()


func _update_label() -> void:
	if stats == null:
		return
	_last_hp = health.get(&"health")
	var ratio: float = health.call(&"ratio")
	var bars := int(round(ratio * 10.0))
	label.text = "%s\n[%s%s]" % [get_display_name(), "#".repeat(bars), "-".repeat(10 - bars)]
	# KO-style name colour: aggressive = red, passive = yellow.
	label.modulate = Color(1.0, 0.45, 0.38) if stats.aggressive else Color(1.0, 0.9, 0.5)


func _on_damaged(_amount: float, _source: Node) -> void:
	model.call(&"play_hit")


func _on_died(killer: Node) -> void:
	if is_dead:
		return
	is_dead = true
	ai.call(&"kill")
	collision_layer = 0
	label.visible = false
	model.call(&"play_death")
	if killer != null and is_instance_valid(killer):
		var receiver: Node = killer if killer.has_method(&"add_experience") else killer.get_node_or_null(^"Attributes")
		if receiver == null:
			receiver = killer.get_node_or_null(^"Combat")
		if receiver != null and receiver.has_method(&"add_experience"):
			receiver.call(&"add_experience", stats.exp_reward)
	died.emit(killer)
	await get_tree().create_timer(corpse_time).timeout
	queue_free()
