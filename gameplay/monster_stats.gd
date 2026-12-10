class_name MonsterStats
extends Resource
## Data for one monster type (edit the .tres files in res://gameplay/stats/).

@export var display_name := "Monster"
@export_enum("quadruped", "biped", "blob", "flyer") var body_kind := "quadruped"
## Shape tweak for the procedural model (wolf, gavolt, silan, bandicoot, werewolf...).
@export var model_variant := "wolf"
@export var body_color := Color(0.45, 0.45, 0.48)
@export var accent_color := Color(0.3, 0.25, 0.2)
@export var model_size := 1.0
@export var collision_radius := 0.45

@export_group("Combat")
@export var base_health := 80.0
@export var health_per_level := 20.0
@export var base_damage := 6.0
@export var damage_per_level := 1.5
@export var attack_range := 1.9
@export var attack_cooldown := 1.6
## Delay between the attack animation starting and the hit landing.
@export var attack_windup := 0.35
@export var exp_reward := 20
# V4 combat stats (DamageCalculator)
@export var base_defense := 4.0
@export var defense_per_level := 1.5
@export var magic_defense_ratio := 0.6
@export_range(0.0, 0.5) var evasion := 0.04
@export_range(0.0, 0.5) var crit_chance := 0.05

@export_group("Behaviour")
@export var walk_speed := 2.0
@export var run_speed := 4.6
## Aggressive monsters attack on sight; passive ones only when hit.
@export var aggressive := true
@export var detection_radius := 9.0
@export_range(30.0, 360.0) var fov_degrees := 220.0
@export var lose_target_radius := 16.0
## Same-zone monsters within this radius join the fight (pack behaviour).
@export var assist_radius := 8.0
@export var hover_height := 0.0


func max_health_at(level: int) -> float:
	return base_health + health_per_level * (level - 1)


func damage_at(level: int) -> float:
	return base_damage + damage_per_level * (level - 1)


func defense_at(level: int) -> float:
	return base_defense + defense_per_level * (level - 1)

