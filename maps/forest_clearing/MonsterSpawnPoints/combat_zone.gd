@tool
class_name CombatZone
extends Area3D
## Cylindrical gameplay volume (arena, hunting grounds). Purely a sensor:
## it never blocks movement. Hook PvP rules, safe zones, music or UI into it.

signal player_entered(body: Node3D)
signal player_exited(body: Node3D)
signal monster_exited(body: Node3D)

const PLAYER_LAYER := 2
const MONSTER_LAYER := 3

@export var zone_name := "Arena"
@export var radius := 25.0:
	set(v):
		radius = v
		_update_shape()
@export var height := 14.0:
	set(v):
		height = v
		_update_shape()
@export var pvp_enabled := false
@export var is_safe_zone := false
@export_range(1, 99) var recommended_level := 1

var _shape: CollisionShape3D


func _ready() -> void:
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = (1 << (PLAYER_LAYER - 1)) | (1 << (MONSTER_LAYER - 1))
	_update_shape()
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)
		body_exited.connect(_on_body_exited)


func _update_shape() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = CollisionShape3D.new()
		_shape.name = "Volume"
		add_child(_shape)
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	_shape.shape = cyl
	_shape.position = Vector3(0, height * 0.5 - 2.0, 0)


func contains_point(p: Vector3) -> bool:
	var d := p - global_position
	return Vector2(d.x, d.z).length() <= radius


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group(&"player"):
		player_entered.emit(body)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group(&"player"):
		player_exited.emit(body)
	elif body.is_in_group(&"monster"):
		monster_exited.emit(body)
