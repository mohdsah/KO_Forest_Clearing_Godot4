class_name SkillData
extends Resource
## One class skill (data only). SkillManager validates and executes it.

enum Kind { PHYSICAL, MAGIC, HEAL, BUFF }
enum TargetType { ENEMY, SELF, ALLY }

@export var id := "skill"
@export var display_name := "Skill"
@export_multiline var description := ""
@export var class_id := "warrior"
## 2-3 letters shown on hotbar / touch buttons (no icon art yet).
@export var short_label := "SK"
@export var color := Color(0.9, 0.7, 0.3)
@export var kind: Kind = Kind.PHYSICAL
@export var target_type: TargetType = TargetType.ENEMY
@export var required_level := 1
@export_group("Costs")
@export var mp_cost := 10.0
@export var cooldown := 5.0
@export var cast_time := 0.0
@export var skill_range := 2.6
@export_group("Power")
## Damage/heal = stat (attack or magic power) * power + flat.
@export var power := 1.0
@export var flat := 0.0
@export_range(0.0, 1.0) var crit_bonus := 0.0
## 0 = instant hit; > 0 = projectile speed (m/s), damage on arrival.
@export var projectile_speed := 0.0
@export_group("Effects")
@export var buff_stat := ""
@export var buff_add := 0.0
@export var buff_mult := 1.0
@export var buff_duration := 0.0
@export var slow_mult := 1.0
@export var slow_duration := 0.0
## Burn: damage per second = hit damage * burn_ratio, for burn_duration.
@export var burn_ratio := 0.0
@export var burn_duration := 0.0
@export var stun_duration := 0.0


func needs_enemy() -> bool:
	return target_type == TargetType.ENEMY


func summary() -> String:
	var parts: Array[String] = ["MP %d" % int(mp_cost), "CD %.1fs" % cooldown]
	if cast_time > 0.0:
		parts.append("Cast %.1fs" % cast_time)
	if needs_enemy():
		parts.append("Range %.0fm" % skill_range)
	return "  ".join(parts)
