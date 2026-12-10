@tool
class_name ForestRock
extends StaticBody3D
## Hand-placeable boulder with LOD and a convex-hull collider.

const Factory = preload("res://maps/forest_clearing/Shared/forest_mesh_factory.gd")
const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")
const FOLIAGE = preload("res://maps/forest_clearing/Shared/foliage_material.tres")

@export_range(0, 2) var variant := 0:
	set(v):
		variant = v
		_rebuild()
@export_range(0.3, 6.0, 0.05) var size_scale := 1.5:
	set(v):
		size_scale = v
		_rebuild()
@export var clear_radius := 2.5


func _ready() -> void:
	add_to_group(&"forest_hero_rock")
	add_to_group(Layout.NAV_GROUP)
	collision_layer = 1
	collision_mask = 0
	_rebuild()


func snap_to_ground() -> void:
	global_position.y = Layout.sample_height(global_position.x, global_position.z) - 0.12 * size_scale


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.has_meta(&"generated"):
			remove_child(child)
			child.queue_free()
	var b := Basis.IDENTITY.scaled(Vector3.ONE * size_scale)
	for lod in 2:
		var mi := MeshInstance3D.new()
		mi.set_meta(&"generated", true)
		mi.mesh = Factory.rock_mesh(variant, lod)
		mi.material_override = FOLIAGE
		mi.transform = Transform3D(b, Vector3.ZERO)
		if lod == 0:
			MU.set_visibility(mi, 0.0, 55.0)
		else:
			MU.set_visibility(mi, 55.0, 160.0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var pts := Factory.rock_hull_points(variant)
	var scaled := PackedVector3Array()
	scaled.resize(pts.size())
	for i in pts.size():
		scaled[i] = pts[i] * size_scale
	var hull := ConvexPolygonShape3D.new()
	hull.points = scaled
	var cs := CollisionShape3D.new()
	cs.set_meta(&"generated", true)
	cs.shape = hull
	add_child(cs)
