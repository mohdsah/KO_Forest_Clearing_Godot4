class_name CharacterAttributes
extends Node
## Reusable character attributes: HP, MP, Level, EXP, Strength, Dexterity,
## Intelligence and Health (vitality), with regeneration, level progression,
## stat points, equipment bonuses, death and respawn.
##
## HP itself lives in the sibling HealthComponent ("Health"), because the
## monster AI already damages players through it. This node owns everything
## else and pushes max HP / regen / defense into it.

signal stats_changed
signal hp_changed(hp: float, max_hp: float)
signal mp_changed(mp: float, max_mp: float)
signal exp_changed(exp_now: int, exp_needed: int)
signal level_changed(level: int)
signal died
signal respawned
signal class_changed(class_id: String)
signal modifiers_changed

const ClassData = preload("res://characters/attributes/character_class_data.gd")
const STATS := ["strength", "dexterity", "intelligence", "health"]

@export var class_data: ClassData = preload("res://characters/attributes/classes/warrior.tres")
@export var character_name := "Knight"
@export_range(1, 60) var starting_level := 1
@export var health_path: NodePath = ^"../Health"
@export var equipment_path: NodePath = ^"../Equipment"

var level := 1
var experience := 0
var stat_points := 0
## Points the player spent, per attribute.
var allocated := {"strength": 0, "dexterity": 0, "intelligence": 0, "health": 0}

# Final attributes (base + growth + allocated + equipment)
var strength := 0
var dexterity := 0
var intelligence := 0
var health_stat := 0
# Derived
var max_hp := 100.0
var max_mp := 40.0
var mp := 40.0
var attack := 10.0
var defense := 0.0
var hp_regen := 1.0
var mp_regen := 1.0
# V4 derived combat stats
var magic_power := 0.0
var magic_defense := 0.0
var crit_chance := 0.05
var evasion := 0.03
var attack_interval := 1.2
## Timed buffs/debuffs: id -> {stat, add, mult, time, name}
var modifiers: Dictionary = {}

var health: Node
var equipment: Node
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	level = clampi(starting_level, 1, class_data.max_level)
	health = get_node_or_null(health_path)
	equipment = get_node_or_null(equipment_path)
	if equipment != null:
		equipment.connect(&"equipment_changed", func(_s: int, _i: Resource): recalculate())
	if health != null:
		health.connect(&"health_changed", func(h: float, m: float): hp_changed.emit(h, m))
		health.connect(&"died", func(_src: Node): died.emit())
	recalculate()
	restore_full()
	# Starting equipment is equipped by the Equipment sibling AFTER this
	# _ready; refill once everything is initialised so the character spawns
	# with full HP/MP for its equipped max values.
	_init_full.call_deferred()


func _init_full() -> void:
	recalculate()
	restore_full()


func get_hp() -> float:
	return health.get(&"health") if health != null else 0.0


func is_dead() -> bool:
	return health != null and health.get(&"is_dead")


func exp_needed() -> int:
	return class_data.exp_to_next(level)


func get_stat(stat: String) -> int:
	match stat:
		"strength": return strength
		"dexterity": return dexterity
		"intelligence": return intelligence
		"health": return health_stat
	return 0


func recalculate() -> void:
	var c := class_data
	var bonus: Dictionary = equipment.call(&"total_bonuses") if equipment != null else {}
	var lv := level - 1
	strength = c.base_strength + c.strength_per_level * lv + allocated["strength"] + int(bonus.get("strength", 0))
	dexterity = c.base_dexterity + c.dexterity_per_level * lv + allocated["dexterity"] + int(bonus.get("dexterity", 0))
	intelligence = c.base_intelligence + c.intelligence_per_level * lv + allocated["intelligence"] + int(bonus.get("intelligence", 0))
	health_stat = c.base_health + c.health_per_level * lv + allocated["health"] + int(bonus.get("health", 0))
	max_hp = c.hp_base + c.hp_per_health * health_stat + c.hp_per_level * lv + float(bonus.get("max_hp", 0.0))
	max_mp = c.mp_base + c.mp_per_intelligence * intelligence + c.mp_per_level * lv + float(bonus.get("max_mp", 0.0))
	attack = c.attack_base + c.attack_per_strength * strength + c.attack_per_dexterity * dexterity + float(bonus.get("attack", 0.0))
	defense = c.defense_base + c.defense_per_health * health_stat + float(bonus.get("defense", 0.0))
	hp_regen = c.hp_regen_base + c.hp_regen_per_health * health_stat
	mp_regen = c.mp_regen_base + c.mp_regen_per_intelligence * intelligence
	magic_power = c.magic_base + c.magic_per_intelligence * intelligence + float(bonus.get("magic_power", 0.0))
	magic_defense = c.magic_defense_per_intelligence * intelligence + defense * 0.25
	crit_chance = c.crit_base + c.crit_per_dexterity * dexterity
	evasion = c.evasion_base + c.evasion_per_dexterity * dexterity
	attack_interval = c.attack_interval / (1.0 + dexterity * 0.004)
	_apply_modifiers()
	crit_chance = clampf(crit_chance, 0.0, 0.75)
	evasion = clampf(evasion, 0.0, 0.6)
	attack_interval = maxf(attack_interval, 0.35)
	mp = minf(mp, max_mp)
	if health != null:
		health.set(&"max_health", max_hp)
		health.set(&"regen_per_second", hp_regen)
		health.set(&"regen_delay", c.regen_delay)
		health.set(&"defense", defense)
		if float(health.get(&"health")) > max_hp:
			health.set(&"health", max_hp)
		hp_changed.emit(get_hp(), max_hp)
	mp_changed.emit(mp, max_mp)
	stats_changed.emit()


## Returns how many levels were gained.
func add_exp(amount: int) -> int:
	if amount <= 0 or is_dead():
		return 0
	var gained := 0
	experience += amount
	while level < class_data.max_level and experience >= exp_needed():
		experience -= exp_needed()
		level += 1
		stat_points += class_data.stat_points_per_level
		gained += 1
	if level >= class_data.max_level:
		experience = mini(experience, exp_needed())
	if gained > 0:
		recalculate()
		restore_full()
		level_changed.emit(level)
	exp_changed.emit(experience, exp_needed())
	return gained


## Compatibility with MonsterAI/BaseMonster kill rewards.
func add_experience(amount: int) -> void:
	add_exp(amount)


func spend_stat_point(stat: String) -> bool:
	if stat_points <= 0 or not allocated.has(stat):
		return false
	allocated[stat] += 1
	stat_points -= 1
	recalculate()
	return true


func use_mp(cost: float) -> bool:
	if is_dead() or mp < cost:
		return false
	mp -= cost
	mp_changed.emit(mp, max_mp)
	return true


## V5 (potions): returns the MP actually restored.
func restore_mp(amount: float) -> float:
	if is_dead() or amount <= 0.0 or mp >= max_mp:
		return 0.0
	var before := mp
	mp = minf(max_mp, mp + amount)
	mp_changed.emit(mp, max_mp)
	return mp - before


func restore_full() -> void:
	mp = max_mp
	if health != null:
		health.call(&"reset", max_hp)
	mp_changed.emit(mp, max_mp)


func respawn() -> void:
	modifiers.clear()
	restore_full()
	respawned.emit()


func roll_damage() -> float:
	return attack * _rng.randf_range(0.85, 1.15)


# ------------------------------------------------------------------ V4: class
## Switch class: keeps level/EXP, refunds spent stat points.
func set_class(data: ClassData) -> void:
	if data == null:
		return
	class_data = data
	var spent := 0
	for k in allocated:
		spent += int(allocated[k])
		allocated[k] = 0
	stat_points += spent
	modifiers.clear()
	recalculate()
	restore_full()
	class_changed.emit(String(data.id))


func get_class_id() -> String:
	return String(class_data.id) if class_data != null else ""


# -------------------------------------------------------------- V4: modifiers
const MOD_STATS := ["attack", "defense", "magic_power", "magic_defense", "crit_chance", "evasion", "attack_interval"]


## Timed buff/debuff: value = value * mult + add. Re-applying refreshes it.
func add_modifier(mod_id: String, stat: String, add := 0.0, mult := 1.0, duration := 10.0, display := "") -> void:
	if not stat in MOD_STATS:
		push_warning("Unknown modifier stat: " + stat)
		return
	modifiers[mod_id] = {"stat": stat, "add": add, "mult": mult, "time": duration, "name": display if display != "" else mod_id}
	recalculate()
	modifiers_changed.emit()


func remove_modifier(mod_id: String) -> void:
	if modifiers.erase(mod_id):
		recalculate()
		modifiers_changed.emit()


func has_modifier(mod_id: String) -> bool:
	return modifiers.has(mod_id)


func _apply_modifiers() -> void:
	for m in modifiers.values():
		var v: float = get(m["stat"])
		set(m["stat"], v * float(m["mult"]) + float(m["add"]))


## Snapshot used by DamageCalculator (same keys as BaseMonster.get_combat_stats()).
func get_combat_stats() -> Dictionary:
	return {"level": level, "attack": attack, "magic_power": magic_power, "defense": defense,
		"magic_defense": magic_defense, "crit_chance": crit_chance, "evasion": evasion}


func _process(delta: float) -> void:
	if not modifiers.is_empty():
		var expired: Array = []
		for k in modifiers:
			modifiers[k]["time"] -= delta
			if modifiers[k]["time"] <= 0.0:
				expired.append(k)
		if not expired.is_empty():
			for k in expired:
				modifiers.erase(k)
			recalculate()
			modifiers_changed.emit()
	if is_dead() or mp >= max_mp:
		return
	mp = minf(max_mp, mp + mp_regen * delta)
	mp_changed.emit(mp, max_mp)


## For saving / future server sync.
func to_dict() -> Dictionary:
	return {"name": character_name, "class": get_class_id(), "level": level, "exp": experience, "stat_points": stat_points,
		"allocated": allocated.duplicate(), "hp": get_hp(), "mp": mp}


func from_dict(d: Dictionary) -> void:
	character_name = d.get("name", character_name)
	level = int(d.get("level", level))
	experience = int(d.get("exp", 0))
	stat_points = int(d.get("stat_points", 0))
	var a: Dictionary = d.get("allocated", {})
	for k in allocated:
		allocated[k] = int(a.get(k, 0))
	recalculate()
	restore_full()
