class_name CharacterClassData
extends Resource
## Data-driven class definition: base attributes, growth, derived-stat formulas
## and the EXP curve. Make a new class = duplicate classes/warrior.tres.

@export var display_name := "Warrior"
@export_group("Base attributes (level 1)")
@export var base_strength := 14
@export var base_dexterity := 10
@export var base_intelligence := 6
@export var base_health := 12
@export_group("Growth per level")
@export var strength_per_level := 2
@export var dexterity_per_level := 1
@export var intelligence_per_level := 1
@export var health_per_level := 2
## Free points the player can spend on any attribute.
@export var stat_points_per_level := 3
@export_group("HP / MP")
@export var hp_base := 100.0
@export var hp_per_health := 10.0
@export var hp_per_level := 12.0
@export var mp_base := 40.0
@export var mp_per_intelligence := 6.0
@export var mp_per_level := 3.0
@export var hp_regen_base := 1.5
@export var hp_regen_per_health := 0.15
@export var mp_regen_base := 1.0
@export var mp_regen_per_intelligence := 0.2
## Seconds without damage before HP regenerates.
@export var regen_delay := 5.0
@export_group("Combat")
@export var attack_base := 8.0
@export var attack_per_strength := 1.2
@export var attack_per_dexterity := 0.3
@export var defense_base := 2.0
@export var defense_per_health := 0.5
@export var walk_speed := 3.5
@export var run_speed := 6.5
@export_group("Progression")
@export var max_level := 60
@export var exp_base := 100.0
@export var exp_exponent := 1.6


## EXP needed to go from `level` to `level + 1`.
func exp_to_next(level: int) -> int:
	return int(round(exp_base * pow(float(level), exp_exponent)))
