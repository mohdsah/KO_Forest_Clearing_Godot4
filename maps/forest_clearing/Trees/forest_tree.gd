@tool
class_name ForestTree
extends StaticBody3D
## Hand-placeable hero tree with 2-level LOD and an efficient cylinder collider.
## Drop BroadleafTree.tscn / PineTree.tscn anywhere; the scatter keeps clear of it
## and ForestMap snaps it to the ground.

const Factory = preload("res://maps/forest_clearing/Shared/forest_mesh_factory.gd")
const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")
const FOLIAGE = preload("res://maps/forest_clearing/Shared/foliage_material.tres")

@export_enum("Broadleaf", "Pine") var tree_type := 0:
	set(v):
		tree_type = v
		_rebuild()
@export var variant := 0:
	set(v):
		variant = v
		_rebuild()
@export_range(0.5, 3.0, 0.05) var size_scale := 1.0:
	set(v):
		size_scale = v
		_rebuild()
@export var lod_distance := 50.0
@export var max_distance := 170.0
## Keep scattered trees this far away (m).
@export var clear_radius := 4.0


func _ready() -> void:
	add_to_group(&"forest_hero_tree")
	add_to_group(Layout.NAV_GROUP)
	collision_layer = 1
	collision_mask = 0
	_rebuild()


func snap_to_ground() -> void:
	global_position.y = Layout.sample_height(global_position.x, global_position.z) - 0.25


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.has_meta(&"generated"):
			remove_child(child)
			child.queue_free()
	var pine := tree_type == 1
	for lod in 2:
		var mi := MeshInstance3D.new()
		mi.set_meta(&"generated", true)
		mi.mesh = Factory.hero_tree_mesh(pine, variant, lod, size_scale)
		mi.material_override = FOLIAGE
		if lod == 0:
			MU.set_visibility(mi, 0.0, lod_distance)
		else:
			MU.set_visibility(mi, lod_distance, max_distance)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var cs := CollisionShape3D.new()
	cs.set_meta(&"generated", true)
	var shape := CylinderShape3D.new()
	shape.radius = (0.38 if pine else 0.5) * size_scale
	shape.height = 5.0 * size_scale
	cs.shape = shape
	cs.position = Vector3(0, shape.height * 0.5 - 0.4, 0)
	add_child(cs)
