class_name CharacterAnimator
extends Node
## Animation state machine for a CreatureModel-based character.
##   IDLE <-> WALK <-> RUN     (locomotion, from body speed + run flag)
##   ATTACK, HIT               (one-shots, return to locomotion)
##   DEATH                     (until revive())
## The clips are PLACEHOLDER procedural animations (creature.gdshader); a real
## AnimationTree can replace this node later behind the same API.

signal state_changed(old_state: int, new_state: int)

enum State { IDLE, WALK, RUN, ATTACK, HIT, DEATH }
const STATE_NAMES := ["Idle", "Walk", "Run", "Attack", "Hit", "Death"]

@export var model_path: NodePath = ^"../Model"
@export var body_path: NodePath = ^".."
@export var move_threshold := 0.25
@export var attack_duration := 0.45
@export var hit_duration := 0.3

var state: int = State.IDLE
var history: Array[int] = []            # recent states (debug / tests)
var _timer := 0.0
var _run_blend := 0.0
var model: Node3D
var body: CharacterBody3D


func _ready() -> void:
	model = get_node_or_null(model_path)
	body = get_node_or_null(body_path) as CharacterBody3D


func state_name() -> String:
	return STATE_NAMES[state]


func play_attack() -> bool:
	if state == State.DEATH:
		return false
	_enter(State.ATTACK, attack_duration)
	model.call(&"play_attack", attack_duration)
	return true


func play_hit() -> void:
	if state == State.DEATH:
		return
	if state == State.ATTACK:
		model.call(&"play_hit", false)     # flash only, don't cancel the swing
		return
	_enter(State.HIT, hit_duration)
	model.call(&"play_hit", true)


func play_death() -> void:
	if state == State.DEATH:
		return
	_enter(State.DEATH, 0.0)
	model.call(&"play_death")


func revive() -> void:
	model.call(&"reset_pose")
	_enter(State.IDLE, 0.0)


func _enter(s: int, duration: float) -> void:
	_timer = duration
	if s == state and s != State.ATTACK and s != State.HIT:
		return
	var old := state
	state = s
	history.append(s)
	if history.size() > 32:
		history.pop_front()
	state_changed.emit(old, s)


func _physics_process(delta: float) -> void:
	if model == null or body == null:
		return
	_run_blend = move_toward(_run_blend, 1.0 if state == State.RUN else 0.0, delta * 4.0)
	model.set(&"run_blend", _run_blend)
	if state == State.DEATH:
		return
	if state == State.ATTACK or state == State.HIT:
		_timer -= delta
		if _timer > 0.0:
			return
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	var next := State.IDLE
	if speed > move_threshold:
		var running: bool = body.has_method(&"is_running") and body.call(&"is_running")
		next = State.RUN if running else State.WALK
	if next != state:
		_enter(next, 0.0)
