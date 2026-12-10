class_name CharacterClassData
extends Resource
## Data-driven class definition: base attributes, growth, derived-stat formulas
## and the EXP curve. Make a new class = duplicate classes/warrior.tres.

@export var id := "warrior"
@export var display_name := "Warrior"
@export var role := "Melee tank / damage"
@export_multiline var description := ""
## Tunic colour of the placeholder body (class identity at a glance).
@export var tunic_color := Color(0.55, 0.16, 0.14)
## Item ids (item_database.gd) equipped when the class is applied.
@export var starting_items: PackedStringArray = PackedStringArray()
## Skill ids (characters/skills/data/<id>.tres), hotbar order.
@export var skills: PackedStringArray = PackedStringArray()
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
@export var magic_base := 0.0
@export var magic_per_intelligence := 1.0
@export var magic_defense_per_intelligence := 0.5
@export_range(0.0, 1.0) var crit_base := 0.05
@export var crit_per_dexterity := 0.003
@export_range(0.0, 1.0) var evasion_base := 0.03
@export var evasion_per_dexterity := 0.002
## Seconds between basic attacks before dexterity bonus.
@export var attack_interval := 1.2
@export var basic_attack_range := 2.4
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
