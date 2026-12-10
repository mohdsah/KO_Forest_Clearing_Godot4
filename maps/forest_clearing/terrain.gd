@tool
class_name ForestTerrain
extends StaticBody3D
## Mesh-based terrain (V2: textured detail + baked canopy AO in vertex alpha): one visual ArrayMesh (single draw call, resolution set by
## quality) + one HeightMapShape3D at 1 m resolution (identical on every
## client) + an invisible boundary ring at the playable edge.

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const Config = preload("res://maps/forest_clearing/Shared/forest_config.gd")
const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")

@onready var _mesh_instance: MeshInstance3D = $TerrainMesh
@onready var _collision: CollisionShape3D = $HeightCollision
@onready var _boundary: StaticBody3D = $BoundaryWall


func build(cfg: Config) -> void:
	collision_layer = 1
	collision_mask = 0
	if not is_in_group(Layout.NAV_GROUP):
		add_to_group(Layout.NAV_GROUP)
	build_visual(cfg.terrain_segments)
	# Self-shadowing of the gentle terrain is barely visible -> skip on LOW/MED.
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cfg.terrain_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_collision()
	_build_boundary()


func build_visual(segments: int) -> void:
	var n := segments
	var step := Layout.MAP_SIZE / n
	var row := n + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	verts.resize(row * row)
	normals.resize(row * row)
	colors.resize(row * row)
	for iz in row:
		for ix in row:
			var x := -Layout.HALF_SIZE + ix * step
			var z := -Layout.HALF_SIZE + iz * step
			var i := iz * row + ix
			verts[i] = Vector3(x, Layout.sample_height(x, z), z)
			normals[i] = Layout.sample_normal(x, z)
			var mask := Layout.ground_mask(x, z)
			mask.a = Layout.sample_ao(x, z)       # V2: baked canopy AO
			colors[i] = mask
	indices.resize(n * n * 6)
	var k := 0
	for iz in n:
		for ix in n:
			var a := iz * row + ix
			var b := a + 1
			var c := a + row
			var d := c + 1
			# Clockwise seen from above = front face in Godot.
			indices[k] = a; indices[k + 1] = b; indices[k + 2] = c
			indices[k + 3] = b; indices[k + 4] = d; indices[k + 5] = c
			k += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh_instance.mesh = mesh


func _build_collision() -> void:
	var shape := HeightMapShape3D.new()
	shape.map_width = Layout.GRID_RES
	shape.map_depth = Layout.GRID_RES
	shape.map_data = Layout.get_height_grid()
	_collision.shape = shape
	_collision.position = Vector3.ZERO


func _build_boundary() -> void:
	MU.free_children(_boundary)
	_boundary.collision_layer = 1
	_boundary.collision_mask = 0
	var segments := 48
	var r := Layout.PLAYABLE_RADIUS + 1.5
	var seg_len := TAU * r / segments + 0.6
	var box := BoxShape3D.new()
	box.size = Vector3(seg_len, 30.0, 1.0)
	for i in segments:
		var a := TAU * (i + 0.5) / segments
		var x := cos(a) * r
		var z := sin(a) * r
		var cs := CollisionShape3D.new()
		cs.shape = box
		# Box local X follows the tangent of the ring.
		cs.transform = Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(x, Layout.sample_height(x, z) + 10.0, z))
		_boundary.add_child(cs)

