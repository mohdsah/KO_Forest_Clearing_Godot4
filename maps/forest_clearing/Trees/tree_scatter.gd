@tool
extends Node3D
## Scatters the forest ring around the arena.
##
## Rendering: trees are merged per 24 m chunk into ONE static mesh per LOD
## (V2: LOD0 full detail, LOD1 mid detail, LOD2 ~60-tri far mesh). Only one
## LOD of a chunk is visible at a time -> ~1 draw call per visible chunk.
## Only LOD0/LOD1 cast shadows. V2 also bakes canopy ambient occlusion into a
## ground grid (MapLayout.set_ao_grid) used by terrain and grass.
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
	_bake_ao(instances)
	_build_chunks(cfg, instances)
	_build_colliders(instances)


## Canopy shade on the ground: 1 = open, ~0.45 = under dense canopy.
func _bake_ao(instances: Array) -> void:
	var res := Layout.GRID_RES
	var grid := PackedFloat32Array()
	grid.resize(res * res)
	grid.fill(0.0)
	for inst in instances:
		var t: Transform3D = inst[1]
		var s: float = t.basis.get_scale().x
		var radius := (2.2 if Factory.is_pine(inst[0]) else 3.4) * s
		var strength := 0.22 if Factory.is_birch(inst[0]) else 0.32
		var cx := t.origin.x + Layout.HALF_SIZE
		var cz := t.origin.z + Layout.HALF_SIZE
		var r := int(ceil(radius))
		for iz in range(maxi(0, int(cz) - r), mini(res, int(cz) + r + 2)):
			for ix in range(maxi(0, int(cx) - r), mini(res, int(cx) + r + 2)):
				var d := Vector2(ix - cx, iz - cz).length() / radius
				if d < 1.0:
					grid[iz * res + ix] += strength * (1.0 - d * d)
	# Rock formations shade their base a little.
	for f in Layout.rock_formations():
		var cx := f.x + Layout.HALF_SIZE
		var cz := f.y + Layout.HALF_SIZE
		var radius: float = 3.2 * f.z
		var r := int(ceil(radius))
		for iz in range(maxi(0, int(cz) - r), mini(res, int(cz) + r + 2)):
			for ix in range(maxi(0, int(cx) - r), mini(res, int(cx) + r + 2)):
				var d := Vector2(ix - cx, iz - cz).length() / radius
				if d < 1.0:
					grid[iz * res + ix] += 0.25 * (1.0 - d)
	for i in grid.size():
		grid[i] = clampf(1.0 - grid[i], 0.45, 1.0)
	Layout.set_ao_grid(grid)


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
			var pine_chance := lerpf(0.2, 0.6, smoothstep(30.0, 85.0, r))
			var birch_chance := 0.2 if r < 50.0 else 0.1
			var variant: int
			if vroll < pine_chance:
				variant = Factory.PINE_START + mini(int(vroll / pine_chance * Factory.PINE_VARIANTS), Factory.PINE_VARIANTS - 1)
			elif vroll < pine_chance + birch_chance:
				variant = Factory.BIRCH_START + mini(int((vroll - pine_chance) / birch_chance * Factory.BIRCH_VARIANTS), Factory.BIRCH_VARIANTS - 1)
			else:
				var rest := (vroll - pine_chance - birch_chance) / (1.0 - pine_chance - birch_chance)
				variant = mini(int(rest * Factory.BROADLEAF_VARIANTS), Factory.BROADLEAF_VARIANTS - 1)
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
		var sts: Array[SurfaceTool] = []
		for lod in Factory.TREE_LODS:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			sts.append(st)
		for inst in list:
			var local: Transform3D = inst[1]
			local.origin -= center
			for lod in Factory.TREE_LODS:
				sts[lod].append_from(Factory.tree_mesh(inst[0], lod), 0, local)
		var ranges := [0.0, cfg.tree_lod_distance, cfg.tree_lod2_distance, cfg.tree_max_distance]
		for lod in Factory.TREE_LODS:
			var mi := MeshInstance3D.new()
			mi.name = "LOD%d_%d_%d" % [lod, key.x, key.y]
			mi.mesh = sts[lod].commit()
			mi.material_override = FOLIAGE
			mi.position = center
			MU.set_visibility(mi, ranges[lod], ranges[lod + 1], 4.0 + lod * 2.0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lod < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_generated.add_child(mi)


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
