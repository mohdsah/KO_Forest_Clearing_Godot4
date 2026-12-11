class_name HerbNode
extends Area3D
## V6: a gatherable Moonleaf herb patch (physics layer 5, like loot). Click /
## tap / Z picks one herb into the inventory (V5 add_item -> the quest
## system counts it), then the plant regrows after `regrow_time`.
## Too far -> the player walks over first.

signal gathered(player: Node)

const LAYER := 16
const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")

@export var item_id := "moonleaf_herb"
@export var regrow_time := 25.0
@export var pickup_range := 2.5
var taken := false                   # true while regrowing (same name as LootDrop)
var _regrow := 0.0
var _visual: MeshInstance3D
var _label: Label3D
var _pending: Node3D = null
var _pending_t := 0.0


func _ready() -> void:
	add_to_group(&"gatherable")
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.7
	cs.shape = sh
	cs.position.y = 0.4
	add_child(cs)
	_visual = MeshInstance3D.new()
	_visual.mesh = _build_mesh()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	_visual.material_override = mat
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_visual)
	_label = Label3D.new()
	_label.text = "Moonleaf Herb"
	_label.modulate = Color(0.7, 1.0, 0.75)
	_label.outline_modulate = Color(0, 0, 0, 0.9)
	_label.outline_size = 8
	_label.font_size = 32
	_label.pixel_size = 0.006
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 0.95
	add_child(_label)


func _build_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf := Color(0.45, 0.78, 0.5)
	for k in 7:
		var a := TAU * k / 7.0
		var d := Vector3(cos(a), 0, sin(a))
		MU.add_box(st, d * 0.16 + Vector3(0, 0.18, 0), Vector3(0.09, 0.36, 0.05), Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, 0.35), leaf.lightened(0.2), leaf)
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		MU.add_box(st, Vector3(cos(a) * 0.08, 0.42, sin(a) * 0.08), Vector3(0.08, 0.08, 0.08), Basis.IDENTITY, Color(0.92, 0.95, 1.0), Color(0.85, 0.9, 1.0))
	st.generate_normals()
	return st.commit()


func _process(delta: float) -> void:
	if taken:
		_regrow -= delta
		if _regrow <= 0.0:
			taken = false
			_visual.visible = true
			_label.visible = true
	if _pending != null:
		_pending_t -= delta
		if not is_instance_valid(_pending) or _pending_t <= 0.0 or taken:
			_pending = null
		elif _flat_dist(_pending) <= pickup_range:
			var p := _pending
			_pending = null
			p.call(&"stop_moving")
			try_gather(p)


func _flat_dist(n: Node3D) -> float:
	return Vector2(n.global_position.x - global_position.x, n.global_position.z - global_position.z).length()


func on_player_pick(player: Node3D) -> String:
	if taken:
		return "taken"
	if _flat_dist(player) <= pickup_range:
		return try_gather(player)
	_pending = player
	_pending_t = 15.0
	player.call(&"move_to", global_position)
	return "walking"


## "ok", "taken" (regrowing), "too_far", "inventory_full".
func try_gather(player: Node3D) -> String:
	if taken:
		return "taken"
	if _flat_dist(player) > pickup_range + 0.01:
		return "too_far"
	var inv := player.get_node_or_null(^"Inventory")
	if inv == null:
		return "taken"
	if not inv.call(&"can_add", item_id, 1):
		var hud := get_tree().get_first_node_in_group(&"character_hud")
		if hud != null:
			hud.call(&"notify", "Inventory full")
		return "inventory_full"
	taken = true
	_regrow = regrow_time
	_visual.visible = false
	_label.visible = false
	inv.call(&"add_item", item_id, 1)
	var fb := get_tree().get_first_node_in_group(&"combat_feedback")
	if fb != null:
		fb.call(&"log_line", "Gathered Moonleaf Herb", Color(0.7, 1.0, 0.75))
		fb.call(&"show_text", global_position + Vector3.UP * 1.0, "+1 Moonleaf", Color(0.7, 1.0, 0.75))
	gathered.emit(player)
	return "ok"
