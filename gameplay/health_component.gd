class_name HealthComponent
extends Node
## Hit points for players and monsters. Add as a child named "Health".

signal damaged(amount: float, source: Node)
signal healed(amount: float)
signal died(source: Node)
signal health_changed(current: float, maximum: float)

@export var max_health := 100.0
@export var regen_per_second := 0.0
## Seconds without taking damage before regeneration starts.
@export var regen_delay := 6.0
## V3: damage reduction. dealt = amount * 100 / (100 + defense). 0 = V2 behaviour.
@export var defense := 0.0

var health := 100.0
var is_dead := false
## Last node that dealt damage (kill credit).
var last_attacker: Node
var _since_hit := 999.0


func _ready() -> void:
	health = max_health


static func of(node: Node) -> HealthComponent:
	if node == null or not is_instance_valid(node):
		return null
	return node.get_node_or_null(^"Health") as HealthComponent


func reset(new_max := -1.0) -> void:
	if new_max > 0.0:
		max_health = new_max
	health = max_health
	is_dead = false
	_since_hit = 999.0
	health_changed.emit(health, max_health)


## mitigated = true: amount already went through DamageCalculator (V4),
## so the V3 `defense` reduction is not applied a second time.
func take_damage(amount: float, source: Node = null, mitigated := false) -> float:
	if is_dead or amount <= 0.0 or is_nan(amount):
		return 0.0
	if source != null:
		last_attacker = source
	if defense > 0.0 and not mitigated:
		amount = maxf(1.0, amount * 100.0 / (100.0 + defense))
	var dealt := minf(amount, health)
	health -= dealt
	_since_hit = 0.0
	damaged.emit(dealt, source)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		is_dead = true
		died.emit(source)
	return dealt


func heal(amount: float) -> void:
	if is_dead or amount <= 0.0 or health >= max_health:
		return
	var before := health
	health = minf(max_health, health + amount)
	healed.emit(health - before)
	health_changed.emit(health, max_health)


func ratio() -> float:
	return health / max_health if max_health > 0.0 else 0.0


func _process(delta: float) -> void:
	if is_dead or regen_per_second <= 0.0:
		return
	_since_hit += delta
	if _since_hit >= regen_delay and health < max_health:
		heal(regen_per_second * delta)
