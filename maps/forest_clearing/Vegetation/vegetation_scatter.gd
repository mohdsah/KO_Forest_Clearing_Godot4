@tool
extends Node3D
## Understorey: bushes (ambush cover around the arena), ferns, mushrooms and
## collidable fallen logs.
##  * Bushes/ferns/mushrooms: chunked MultiMeshInstance3D, NO collision, so
##    they hide monsters and players without ever blocking movement or skills.
##  * Logs: few, deterministic (quality-independent) collidable cover.

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const Config = preload("res://maps/forest_clearing/Shared/forest_config.gd")
const Factory = preload("res://maps/forest_clearing/Shared/forest_mesh_factory.gd")
const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")
const FOLIAGE = preload("res://maps/forest_clearing/Shared/foliage_material.tres")
const GRASS = preload("res://maps/forest_clearing/Shared/grass_material.tres")

const CHUNK := 32.0

var _generated: Node3D
## key "type|chunk" -> [Array[Transform3D], PackedColorArray]
var _buckets: Dictionary = {}


func build(cfg: Config, spawn_zones: Array = []) -> void:
	if _generated != null:
		remove_child(_generated)
		_generated.queue_free()
	_generated = Node3D.new()
	_generated.name = "Generated"
	add_child(_generated)
	_buckets.clear()
	_scatter_bushes(cfg, spawn_zones)
	_scatter_ferns(cfg)
	_scatter_saplings(cfg)
	if cfg.mushrooms:
		_scatter_mushrooms(cfg)
	_flush(cfg)
	_build_logs(spawn_zones)


func _add(kind: String, t: Transform3D, custom := Color(0, 0, 0, 0.5)) -> void:
	var key := "%s|%d|%d" % [kind, floori((t.origin.x + Layout.HALF_SIZE) / CHUNK), floori((t.origin.z + Layout.HALF_SIZE) / CHUNK)]
	if not _buckets.has(key):
		var arr: Array[Transform3D] = []
		_buckets[key] = [arr, PackedColorArray()]
	var b: Array = _buckets[key]
	var list: Array[Transform3D] = b[0]
	list.append(t)
	var cols: PackedColorArray = b[1]
	cols.append(custom)
	b[1] = cols


func _ok(x: float, z: float, min_r: float) -> bool:
	var r := sqrt(x * x + z * z)
	return r >= min_r and r <= Layout.FOREST_OUTER - 4.0 and Layout.path_distance(x, z) > Layout.PATH_WIDTH * 0.5 + 0.6


func _scatter_bushes(cfg: Config, spawn_zones: Array) -> void:
	var rng := cfg.make_rng("bushes")
	var attempts := int(520 * cfg.density)
	for i in attempts:
		var a := rng.randf() * TAU
		var ring := rng.randf() < 0.45
		var r := rng.randf_range(23.5, 34.0) if ring else rng.randf_range(34.0, 85.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var variant := rng.randi_range(0, cfg.bush_variants - 1)
		var s := rng.randf_range(0.8, 1.6)
		var sy := s * rng.randf_range(0.7, 1.1)
		var rot := rng.randf() * TAU
		if not _ok(x, z, 23.5):
			continue
		_place_bush(variant, x, z, s, sy, rot)
	# Dense cover hugging each monster zone: monsters "emerge from the bushes".
	for zone in spawn_zones:
		var zp: Vector3 = zone.global_position
		for i in int(7 * cfg.density) + 3:
			var a := rng.randf() * TAU
			var r := rng.randf_range(5.5, 8.5)
			var x := zp.x + cos(a) * r
			var z := zp.z + sin(a) * r
			if _ok(x, z, 24.0):
				_place_bush(rng.randi_range(0, cfg.bush_variants - 1), x, z, rng.randf_range(1.0, 1.7), rng.randf_range(0.9, 1.3), rng.randf() * TAU)


func _place_bush(variant: int, x: float, z: float, s: float, sy: float, rot: float) -> void:
	var b := Basis(Vector3.UP, rot).scaled(Vector3(s, sy, s))
	_add("bush%d" % variant, Transform3D(b, Vector3(x, Layout.sample_height(x, z) - 0.1, z)))


func _scatter_ferns(cfg: Config) -> void:
	var rng := cfg.make_rng("ferns")
	for i in int(900 * cfg.fern_density):
		var a := rng.randf() * TAU
		var r := rng.randf_range(Layout.FOREST_INNER - 1.0, 80.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var s := rng.randf_range(0.7, 1.4)
		var rot := rng.randf() * TAU
		var tint := rng.randf()
		if not _ok(x, z, Layout.FOREST_INNER - 1.0):
			continue
		var b := Basis(Vector3.UP, rot).scaled(Vector3.ONE * s)
		var ao := Layout.sample_ao(x, z)
		_add("fern", Transform3D(b, Vector3(x, Layout.sample_height(x, z) - 0.05, z)),
			Color(0.15 * tint, clampf(ao * 0.8 + tint * 0.3, 0.0, 1.0), 0.0, 0.0))


## V2: young trees in glades and along trails (visual only, no collision).
func _scatter_saplings(cfg: Config) -> void:
	var rng := cfg.make_rng("saplings")
	for i in int(160 * cfg.density):
		var a := rng.randf() * TAU
		var r := rng.randf_range(Layout.FOREST_INNER - 2.0, 75.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var s := rng.randf_range(0.7, 1.4)
		var rot := rng.randf() * TAU
		if not _ok(x, z, Layout.FOREST_INNER - 2.0) or cfg.is_blocked(x, z):
			continue
		_add("sapling", Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * s), Vector3(x, Layout.sample_height(x, z) - 0.05, z)))


func _scatter_mushrooms(cfg: Config) -> void:
	var rng := cfg.make_rng("mushrooms")
	for i in int(140 * cfg.density):
		var a := rng.randf() * TAU
		var r := rng.randf_range(Layout.FOREST_INNER, 70.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var rot := rng.randf() * TAU
		var s := rng.randf_range(0.8, 1.5)
		if not _ok(x, z, Layout.FOREST_INNER):
			continue
		var b := Basis(Vector3.UP, rot).scaled(Vector3.ONE * s)
		_add("mushroom", Transform3D(b, Vector3(x, Layout.sample_height(x, z), z)))


func _flush(cfg: Config) -> void:
	for k in _buckets:
		var key: String = k
		var parts := key.split("|")
		var kind := parts[0]
		var cx := (int(parts[1]) + 0.5) * CHUNK - Layout.HALF_SIZE
		var cz := (int(parts[2]) + 0.5) * CHUNK - Layout.HALF_SIZE
		var center := Vector3(cx, Layout.sample_height(cx, cz), cz)
		var b: Array = _buckets[key]
		var src: Array[Transform3D] = b[0]
		var local: Array[Transform3D] = []
		for t in src:
			local.append(Transform3D(t.basis, t.origin - center))
		var mesh: Mesh
		var mat: Material = FOLIAGE
		var customs := PackedColorArray()
		var dist := cfg.vegetation_distance
		var shadows := cfg.vegetation_shadows
		match kind:
			"bush0":
				mesh = Factory.bush_mesh(0, 0)
			"bush1":
				mesh = Factory.bush_mesh(1, 0)
			"fern":
				mesh = Factory.fern_mesh()
				mat = GRASS
				customs = b[1]      # grass shader reads INSTANCE_CUSTOM
				dist *= 0.8
				shadows = false
			"sapling":
				mesh = Factory.sapling_mesh()
			"mushroom":
				mesh = Factory.mushroom_mesh()
				dist = minf(dist, 30.0)
				shadows = false
		var mmi := MU.make_multimesh(mesh, local, customs)
		mmi.name = "%s_%s_%s" % [kind, parts[1], parts[2]]
		mmi.position = center
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		MU.set_visibility(mmi, 0.0, dist, 4.0)
		_generated.add_child(mmi)


## Fallen logs: fixed layout derived from spawn zones + trails (never quality).
## Returns [x, z, yaw, variant] per log. ForestMap uses it to keep trees clear.
static func log_placements(zone_positions: Array) -> Array:
	var placements: Array = []
	var zi := 0
	for zpv in zone_positions:
		var zp: Vector3 = zpv
		var a := atan2(zp.z, zp.x)
		# Lying across the clearing side of the den, tangential to the arena.
		var p := zp - Vector3(cos(a), 0, sin(a)) * 3.0 + Vector3(-sin(a), 0, cos(a)) * 3.5
		placements.append([p.x, p.z, -a + PI * 0.5, zi % 3])
		zi += 1
	for path_index in [0, 2]:
		for dist in [45.0, 61.0]:
			var pi_: int = path_index
			var r: float = dist
			var a := Layout.path_angle(pi_, r) + 3.3 / r
			placements.append([cos(a) * r, sin(a) * r, -a, (pi_ + int(r)) % 3])
	return placements


func _build_logs(spawn_zones: Array) -> void:
	var body := StaticBody3D.new()
	body.name = "FallenLogs"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(Layout.NAV_GROUP)
	_generated.add_child(body)
	var zone_positions: Array = []
	for zone in spawn_zones:
		zone_positions.append(zone.global_position)
	var placements := log_placements(zone_positions)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pl in placements:
		var x: float = pl[0]
		var z: float = pl[1]
		var yaw: float = pl[2]
		var variant: int = pl[3]
		var b := Basis(Vector3.UP, yaw)
		var t := Transform3D(b, Vector3(x, Layout.sample_height(x, z) - 0.05, z))
		st.append_from(Factory.log_mesh(variant), 0, t)
		var shape := CylinderShape3D.new()
		shape.radius = 0.4
		shape.height = Factory.log_length(variant)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		# Cylinder axis is Y; rotate it onto the log's X axis.
		cs.transform = Transform3D(b * Basis(Vector3.FORWARD, PI * 0.5), t.origin + Vector3(0, 0.32, 0))
		body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.name = "LogMesh"
	mi.mesh = st.commit()
	mi.material_override = FOLIAGE
	MU.set_visibility(mi, 0.0, 90.0)
	body.add_child(mi)
