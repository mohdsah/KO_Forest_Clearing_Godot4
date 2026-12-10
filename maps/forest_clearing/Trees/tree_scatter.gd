@tool
extends Node3D
## Scatters the forest ring around the arena.
##
## Rendering: trees are merged per 24 m chunk into ONE static mesh per LOD
## (near = full detail + shadows, far = ~50-tri impostor mesh, no shadows).
## That is ~1 draw call per visible chunk instead of 1 per tree.
## Collision: one StaticBody3D with a cylinder per trunk (cheapest primitive),
## only for trees inside the playable boundary.

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const Config = preload("res://maps/forest_clearing/Shared/forest_config.gd")
const Factory = preload("res://maps/forest_clearing/Shared/forest_mesh_factory.gd")
const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")
const FOLIAGE = preload("res://maps/forest_clearing/Shared/foliage_material.tres")

const CHUNK_SIZE := 24.0
const CELL := 4.2

var tree_count := 0
var collider_count := 0
var _generated: Node3D


func build(cfg: Config) -> void:
	if _generated != null:
		remove_child(_generated)
		_generated.queue_free()
	_generated = Node3D.new()
	_generated.name = "Generated"
	add_child(_generated)

	var instances := _place(cfg)
	tree_count = instances.size()
	_build_chunks(cfg, instances)
	_build_colliders(instances)


## Returns [variant:int, transform:Transform3D, has_collision:bool]
func _place(cfg: Config) -> Array:
	var rng := cfg.make_rng("trees")
	var out: Array = []
	var ext := Layout.FOREST_OUTER
	var cells := int(ceil(ext * 2.0 / CELL))
	for gz in cells:
		for gx in cells:
			# Always draw the same amount of randoms per cell so the layout is
			# identical on every peer, whatever filters/quality apply below.
			var jx := rng.randf()
			var jz := rng.randf()
			var roll := rng.randf()
			var vroll := rng.randf()
			var sroll := rng.randf()
			var rot := rng.randf() * TAU
			var x := -ext + (gx + 0.15 + jx * 0.7) * CELL
			var z := -ext + (gz + 0.15 + jz * 0.7) * CELL
			var r := sqrt(x * x + z * z)
			if r < Layout.FOREST_INNER - 1.0 or r > Layout.FOREST_OUTER:
				continue
			if Layout.path_distance(x, z) < Layout.PATH_WIDTH * 0.5 + 1.4:
				continue
			if cfg.is_blocked(x, z):
				continue
			var playable := r < Layout.PLAYABLE_RADIUS + 1.5
			var density := Layout.tree_density(x, z)
			if not playable:
				density *= cfg.backdrop_density
			if roll > density:
				continue
			var pine_chance := lerpf(0.2, 0.65, smoothstep(30.0, 85.0, r))
			var variant: int
			if vroll < pine_chance:
				variant = Factory.BROADLEAF_VARIANTS + mini(int(vroll / pine_chance * Factory.PINE_VARIANTS), Factory.PINE_VARIANTS - 1)
			else:
				variant = mini(int((vroll - pine_chance) / (1.0 - pine_chance) * Factory.BROADLEAF_VARIANTS), Factory.BROADLEAF_VARIANTS - 1)
			var s := lerpf(0.85, 1.3, sroll)
			if not playable:
				s *= 1.15
			var pos := Vector3(x, Layout.sample_height(x, z) - 0.25, z)
			out.append([variant, Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * s), pos), playable])
	return out


func _build_chunks(cfg: Config, instances: Array) -> void:
	var groups: Dictionary = {}
	for inst in instances:
		var t: Transform3D = inst[1]
		var key := Vector2i(floori((t.origin.x + Layout.HALF_SIZE) / CHUNK_SIZE), floori((t.origin.z + Layout.HALF_SIZE) / CHUNK_SIZE))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(inst)
	for k in groups:
		var key: Vector2i = k
		var list: Array = groups[key]
		var cx := (key.x + 0.5) * CHUNK_SIZE - Layout.HALF_SIZE
		var cz := (key.y + 0.5) * CHUNK_SIZE - Layout.HALF_SIZE
		var center := Vector3(cx, Layout.sample_height(cx, cz), cz)
		var near_st := SurfaceTool.new()
		near_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var far_st := SurfaceTool.new()
		far_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for inst in list:
			var local: Transform3D = inst[1]
			local.origin -= center
			near_st.append_from(Factory.tree_mesh(inst[0], 0), 0, local)
			far_st.append_from(Factory.tree_mesh(inst[0], 1), 0, local)
		var near := MeshInstance3D.new()
		near.name = "Near_%d_%d" % [key.x, key.y]
		near.mesh = near_st.commit()
		near.material_override = FOLIAGE
		near.position = center
		MU.set_visibility(near, 0.0, cfg.tree_lod_distance)
		near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_generated.add_child(near)
		var far := MeshInstance3D.new()
		far.name = "Far_%d_%d" % [key.x, key.y]
		far.mesh = far_st.commit()
		far.material_override = FOLIAGE
		far.position = center
		MU.set_visibility(far, cfg.tree_lod_distance, cfg.tree_max_distance, 6.0)
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_generated.add_child(far)


func _build_colliders(instances: Array) -> void:
	var body := StaticBody3D.new()
	body.name = "TreeColliders"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(Layout.NAV_GROUP)
	_generated.add_child(body)
	var shapes: Dictionary = {}
	collider_count = 0
	for inst in instances:
		if not inst[2]:
			continue
		var t: Transform3D = inst[1]
		var radius := snappedf(Factory.trunk_radius(inst[0]) * t.basis.get_scale().x, 0.05)
		var shape: CylinderShape3D = shapes.get(radius)
		if shape == null:
			shape = CylinderShape3D.new()
			shape.radius = radius
			shape.height = 5.0
			shapes[radius] = shape
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = t.origin + Vector3(0, 2.3, 0)
		body.add_child(cs)
		collider_count += 1
