class_name QuestLocation
extends Area3D
## V6: map trigger for "reach location" quest objectives. Detects the player
## (physics layer 2) entering it and tells the player's QuestManager.

signal player_entered(location_id: String, player: Node)

@export var location_id := ""
@export var radius := 5.0
@export var display_name := ""


func _ready() -> void:
	add_to_group(&"quest_location")
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = 6.0
	cs.shape = sh
	cs.position.y = 2.0
	add_child(cs)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group(&"player"):
		return
	player_entered.emit(location_id, body)
	var q := body.get_node_or_null(^"Quests")
	if q != null:
		q.call(&"on_location_reached", location_id)
