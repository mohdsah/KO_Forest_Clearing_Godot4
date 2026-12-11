class_name BaseMonster
extends CharacterBody3D
## Generic monster body: procedural model + HealthComponent + MonsterAI +
## NavigationAgent3D. MonsterSpawnManager calls setup_spawn(); the monster type
## comes from the zone's `monster_type` -> MonsterDatabase -> MonsterStats.
## Emits `died(killer)` (used by the spawn manager for respawning) and frees
## itself a few seconds later.

signal died(killer: Node)

const DB = preload("res://gameplay/monster_database.gd")
const Calc = preload("res://characters/combat/damage_calculator.gd")
const Stats = preload("res://gameplay/monster_stats.gd")
const Loot = preload("res://gameplay/loot/loot_database.gd")
const LootDropScript = preload("res://gameplay/loot/loot_drop.gd")

@export var corpse_time := 3.0
@export var label_distance := 28.0

var stats: Stats
var level := 1
var zone: Node3D
var is_dead := false
var _gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
var _last_hp := -1.0
var killed_by: Node
# V4 status effects
var _slow_mult := 1.0
var _slow_t := 0.0
var _stun_t := 0.0
var _burn_t := 0.0
var _burn_dps := 0.0
var _burn_tick := 0.0
var _burn_source: Node

@onready var model: Node3D = $Model
@onready var health: Node = $Health
@onready var ai: Node = $AI
@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var label: Label3D = $Label3D
@onready var shape_node: CollisionShape3D = $CollisionShape3D


func setup_spawn(spawn_zone: Node3D, spawn_level: int, _manager: Node) -> void:
	zone = spawn_zone
	level = spawn_level
	_loot_rng.randomize()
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
	_update_statuses(delta)
	var dv: Vector3 = Vector3.ZERO if is_dead or ai == null or _stun_t > 0.0 else ai.get(&"desired_velocity") * _slow_mult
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
	model.call(&"play_hit", true)          # V4: flash + flinch


# -------------------------------------------------------------- V4: combat
func get_combat_stats() -> Dictionary:
	if stats == null:
		return {"level": level}
	var def := stats.defense_at(level)
	return {"level": level, "attack": stats.damage_at(level), "magic_power": stats.damage_at(level),
		"defense": def, "magic_defense": def * stats.magic_defense_ratio,
		"crit_chance": stats.crit_chance, "evasion": stats.evasion}


func is_stunned() -> bool:
	return _stun_t > 0.0


func apply_slow(mult: float, duration: float) -> void:
	_slow_mult = clampf(mult, 0.1, 1.0)
	_slow_t = maxf(_slow_t, duration)
	model.call(&"set_tint", Color(0.6, 0.8, 1.3))


func apply_stun(duration: float) -> void:
	_stun_t = maxf(_stun_t, duration)


## Damage over time; ticks once per second, credited to `source`.
func apply_burn(dps: float, duration: float, source: Node) -> void:
	_burn_dps = maxf(0.0, dps)
	_burn_t = maxf(_burn_t, duration)
	_burn_source = source
	model.call(&"set_tint", Color(1.4, 0.75, 0.5))


func get_status_names() -> PackedStringArray:
	var out := PackedStringArray()
	if _slow_t > 0.0:
		out.append("Slowed")
	if _stun_t > 0.0:
		out.append("Stunned")
	if _burn_t > 0.0:
		out.append("Burning")
	return out


func _update_statuses(delta: float) -> void:
	if is_dead:
		return
	if _stun_t > 0.0:
		_stun_t -= delta
	if _slow_t > 0.0:
		_slow_t -= delta
		if _slow_t <= 0.0:
			_slow_mult = 1.0
			if _burn_t <= 0.0:
				model.call(&"set_tint", Color.WHITE)
	if _burn_t > 0.0:
		_burn_t -= delta
		_burn_tick += delta
		if _burn_tick >= 1.0:
			_burn_tick -= 1.0
			var dealt: float = health.call(&"take_damage", _burn_dps, _burn_source if is_instance_valid(_burn_source) else null, true)
			var fb := get_tree().get_first_node_in_group(&"combat_feedback")
			if fb != null and dealt > 0.0:
				fb.call(&"show_damage", global_position + Vector3.UP * 1.6, dealt, false, Color(1.0, 0.55, 0.2))
		if _burn_t <= 0.0 and _slow_t <= 0.0:
			model.call(&"set_tint", Color.WHITE)


## V5: rolls this monster type's loot table and scatters the drops.
## Returns the spawned LootDrop nodes.
var _loot_rng := RandomNumberGenerator.new()
var loot_dropped := false

func drop_loot() -> Array:
	if loot_dropped:
		return []
	loot_dropped = true
	var mtype := String(zone.get(&"monster_type")) if zone != null else ""
	var res := Loot.roll(Loot.get_table(mtype), level, _loot_rng)
	var parent: Node = get_tree().get_first_node_in_group(&"loot_root")
	if parent == null:
		parent = get_parent()
	var out: Array = []
	var list: Array = []
	if int(res["gold"]) > 0:
		list.append(["", 0, int(res["gold"])])
	for e in res["items"]:
		list.append([e["id"], e["qty"], 0])
	for i in list.size():
		var ang := TAU * float(i) / maxf(1.0, float(list.size())) + _loot_rng.randf() * 0.5
		var pos := global_position + Vector3(cos(ang), 0.0, sin(ang)) * (1.0 + 0.35 * i)
		out.append(LootDropScript.spawn(parent, pos, list[i][0], list[i][1], list[i][2]))
	return out


func _on_died(killer: Node) -> void:
	if is_dead:
		return
	is_dead = true
	# Kill credit: the attacker that landed the killing blow (or the last one).
	if killer == null:
		killer = health.get(&"last_attacker")
	killed_by = killer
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
	# V5: loot, inside the same once-only guard as the EXP reward.
	if killer != null and is_instance_valid(killer) and killer.is_in_group(&"player"):
		drop_loot()
		# V6: kill objectives + quest item drops (same once-only guard).
		var quests: Node = killer.get_node_or_null(^"Quests")
		if quests != null:
			quests.call(&"on_monster_killed", String(zone.get(&"monster_type")) if zone != null else "", global_position)
	died.emit(killer)
	await get_tree().create_timer(corpse_time).timeout
	queue_free()
