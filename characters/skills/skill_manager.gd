class_name SkillManager
extends Node
## Class skills for the player (node "Skills" of PlayerCharacter).
## use_slot(i) / use_skill(id) validate in this order and return a result:
##   "dead" > "busy" (already casting) > "level" > "cooldown" > "no_mp" >
##   "no_target" (enemy skill without a valid target) > "out_of_range" >
##   "casting" (cast time started) | "ok" (executed)
## Casting is cancelled by moving, death or losing the target; MP and the
## cooldown are only spent when the skill actually fires. Every skill has a
## gameplay effect: damage (DamageCalculator), heal, buff (Attributes
## modifier), slow / burn / stun on monsters.

signal skill_used(skill: Resource, amount: float)
signal skill_failed(skill_id: String, reason: String)
signal cast_started(skill: Resource, duration: float)
signal cast_ended(skill: Resource, completed: bool)
signal skills_changed

const Calc = preload("res://characters/combat/damage_calculator.gd")
const Skill = preload("res://characters/skills/skill_data.gd")
const Projectile = preload("res://characters/skills/skill_projectile.gd")
const SKILL_DIR := "res://characters/skills/data/%s.tres"

var skills: Array[Skill] = []
var casting: Skill
var cast_left := 0.0
var _cast_target: Node3D
var _cooldowns: Dictionary = {}       # id -> seconds left
var _rng := RandomNumberGenerator.new()

@onready var player: CharacterBody3D = get_parent()
@onready var attributes: Node = get_parent().get_node(^"Attributes")
@onready var combat: Node = get_parent().get_node(^"Combat")
@onready var animator: Node = get_parent().get_node(^"Animator")


func _ready() -> void:
	_rng.randomize()
	var cd = attributes.get(&"class_data")
	if cd != null and skills.is_empty():
		load_skills(cd.skills)


func load_skills(ids: PackedStringArray) -> void:
	skills.clear()
	_cooldowns.clear()
	cancel_cast()
	for sid in ids:
		var path := SKILL_DIR % sid
		if ResourceLoader.exists(path):
			skills.append(load(path))
		else:
			push_warning("Skill not found: " + sid)
	skills_changed.emit()


static func load_skill(sid: String) -> Resource:
	var path := SKILL_DIR % sid
	return load(path) if ResourceLoader.exists(path) else null


func get_slot(i: int) -> Skill:
	return skills[i] if i >= 0 and i < skills.size() else null


func cooldown_left(sid: String) -> float:
	return _cooldowns.get(sid, 0.0)


func cooldown_ratio(sid: String) -> float:
	var sk := _find(sid)
	if sk == null or sk.cooldown <= 0.0:
		return 0.0
	return clampf(cooldown_left(sid) / sk.cooldown, 0.0, 1.0)


func cast_progress() -> float:
	if casting == null or casting.cast_time <= 0.0:
		return 0.0
	return 1.0 - cast_left / casting.cast_time


func _find(sid: String) -> Skill:
	for s in skills:
		if s.id == sid:
			return s
	return null


func use_slot(i: int) -> String:
	var sk := get_slot(i)
	if sk == null:
		return "no_skill"
	return use_skill(sk.id)


func use_skill(sid: String) -> String:
	var sk := _find(sid)
	var r := _validate(sk)
	if r != "ok":
		skill_failed.emit(sid, r)
		_notify(_reason_text(r, sk))
		return r
	var t := _resolve_target(sk)
	if sk.cast_time > 0.0:
		casting = sk
		cast_left = sk.cast_time
		_cast_target = t
		player.call(&"stop_moving")
		if t != player:
			player.call(&"face_towards_world", t.global_position - player.global_position)
		cast_started.emit(sk, sk.cast_time)
		return "casting"
	_execute(sk, t)
	return "ok"


func cancel_cast() -> void:
	if casting != null:
		var sk := casting
		casting = null
		_cast_target = null
		cast_ended.emit(sk, false)


func _validate(sk: Skill) -> String:
	if sk == null:
		return "no_skill"
	if attributes.call(&"is_dead"):
		return "dead"
	if casting != null:
		return "busy"
	if int(attributes.get(&"level")) < sk.required_level:
		return "level"
	if cooldown_left(sk.id) > 0.0:
		return "cooldown"
	if float(attributes.get(&"mp")) < sk.mp_cost:
		return "no_mp"
	if sk.needs_enemy():
		var t: Node3D = combat.get(&"target")
		if t == null or not combat.call(&"is_valid_target", t):
			return "no_target"
		var d := Vector2(t.global_position.x - player.global_position.x, t.global_position.z - player.global_position.z).length()
		if d > sk.skill_range + 0.3:
			return "out_of_range"
	return "ok"


func _resolve_target(sk: Skill) -> Node3D:
	if sk.needs_enemy():
		return combat.get(&"target")
	return player      # SELF / ALLY: single player -> self


func _physics_process(delta: float) -> void:
	for sid in _cooldowns.keys():
		_cooldowns[sid] = maxf(0.0, float(_cooldowns[sid]) - delta)
		if _cooldowns[sid] <= 0.0:
			_cooldowns.erase(sid)
	if casting == null:
		return
	var interrupted := bool(attributes.call(&"is_dead")) or bool(player.call(&"has_move_input"))
	if casting.needs_enemy() and not combat.call(&"is_valid_target", _cast_target):
		interrupted = true
	if interrupted:
		_notify("Cast interrupted")
		cancel_cast()
		return
	cast_left -= delta
	if cast_left <= 0.0:
		var sk := casting
		var t := _cast_target
		casting = null
		_cast_target = null
		cast_ended.emit(sk, true)
		if float(attributes.get(&"mp")) < sk.mp_cost:
			_notify("Not enough MP")
			return
		_execute(sk, t)


func _execute(sk: Skill, t: Node3D) -> void:
	attributes.call(&"use_mp", sk.mp_cost)
	_cooldowns[sk.id] = sk.cooldown
	animator.call(&"play_attack")
	var fb := get_tree().get_first_node_in_group(&"combat_feedback")
	if fb:
		fb.call(&"log_line", "%s  (-%d MP)" % [sk.display_name, int(sk.mp_cost)], Color(0.6, 0.8, 1.0))
	match sk.kind:
		Skill.Kind.BUFF:
			attributes.call(&"add_modifier", sk.id, sk.buff_stat, sk.buff_add, sk.buff_mult, sk.buff_duration, sk.display_name)
			if fb:
				fb.call(&"show_text", player.global_position + Vector3.UP * 2.3, sk.display_name, sk.color)
			skill_used.emit(sk, 0.0)
		Skill.Kind.HEAL:
			var res := Calc.calculate(attributes.call(&"get_combat_stats"), {}, Calc.Kind.HEAL, {"power": sk.power, "flat": sk.flat, "rng": _rng})
			var h := t.get_node(^"Health")
			var before: float = h.get(&"health")
			h.call(&"heal", res["amount"])
			var healed: float = float(h.get(&"health")) - before
			if fb:
				fb.call(&"show_heal", t.global_position + Vector3.UP * 2.2, healed)
				fb.call(&"spark", t.global_position + Vector3.UP * 1.0, Color(0.4, 1.0, 0.4))
			skill_used.emit(sk, healed)
		_:
			# Engage the target with auto-attack after an offensive skill.
			if sk.projectile_speed > 0.0:
				Projectile.spawn(get_tree().current_scene if get_tree().current_scene else get_tree().root,
					player.global_position + Vector3.UP * 1.4, t, sk.projectile_speed, sk.color, _apply_damage.bind(sk, t))
			else:
				if fb and sk.kind == Skill.Kind.MAGIC:
					fb.call(&"spark", t.global_position + Vector3.UP * 2.0, sk.color)
				_apply_damage(sk, t)


func _apply_damage(sk: Skill, t: Node3D) -> void:
	if t == null or not is_instance_valid(t) or not combat.call(&"is_valid_target", t):
		skill_used.emit(sk, 0.0)
		return
	var kind := Calc.Kind.MAGIC if sk.kind == Skill.Kind.MAGIC else Calc.Kind.PHYSICAL
	var res := Calc.calculate(attributes.call(&"get_combat_stats"), t.call(&"get_combat_stats"), kind,
		{"power": sk.power, "flat": sk.flat, "crit_bonus": sk.crit_bonus, "rng": _rng})
	var fb := get_tree().get_first_node_in_group(&"combat_feedback")
	var head := t.global_position + Vector3.UP * 1.8
	if not res["hit"]:
		if fb:
			fb.call(&"show_text", head, "MISS", Color(0.8, 0.8, 0.8))
		skill_used.emit(sk, 0.0)
		return
	var dealt: float = t.get_node(^"Health").call(&"take_damage", res["amount"], player, true)
	if sk.slow_duration > 0.0 and t.has_method(&"apply_slow"):
		t.call(&"apply_slow", sk.slow_mult, sk.slow_duration)
	if sk.burn_duration > 0.0 and t.has_method(&"apply_burn"):
		t.call(&"apply_burn", dealt * sk.burn_ratio, sk.burn_duration, player)
	if sk.stun_duration > 0.0 and t.has_method(&"apply_stun"):
		t.call(&"apply_stun", sk.stun_duration)
	if fb:
		fb.call(&"show_damage", head, dealt, res["crit"], sk.color)
		fb.call(&"log_line", "%s hits %s for %d%s" % [sk.display_name, t.call(&"get_display_name"), int(round(dealt)), " (critical)" if res["crit"] else ""], sk.color)
	skill_used.emit(sk, dealt)


func _unhandled_input(event: InputEvent) -> void:
	for i in 3:
		if event.is_action_pressed(StringName("skill_%d" % (i + 1))):
			use_slot(i)
			get_viewport().set_input_as_handled()
			return


func _reason_text(r: String, sk: Skill) -> String:
	match r:
		"no_mp": return "Not enough MP"
		"cooldown": return "%s is not ready" % (sk.display_name if sk else "Skill")
		"no_target": return "Select a target first"
		"out_of_range": return "Target out of range"
		"busy": return "Already casting"
		"level": return "Level too low"
		"dead": return "You are dead"
	return ""


func _notify(text: String) -> void:
	if text == "":
		return
	var hud := get_tree().get_first_node_in_group(&"character_hud")
	if hud != null:
		hud.call(&"notify", text)
