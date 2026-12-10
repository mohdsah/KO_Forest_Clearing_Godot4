@tool
extends Node3D
## Rock formations (collidable cover / ambush spots) + scattered small stones.
## Each formation = one StaticBody3D with convex hulls, and its rocks merged
## into one mesh per LOD. Small stones = one MultiMesh per variant, no collision.

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const Config = preload("res://maps/forest_clearing/Shared/forest_config.gd")
const Factory = preload("res://maps/forest_clearing/Shared/forest_mesh_factory.gd")
const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")
const FOLIAGE = preload("res://maps/forest_clearing/Shared/foliage_material.tres")

## Rocks smaller than this have no collider (players walk over pebbles).
const MIN_COLLIDER_SCALE := 0.7

var _generated: Node3D


## Exclusion circles (x, z, radius) so trees don't grow through formations.
static func formation_exclusions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for f in Layout.rock_formations():
		out.append(Vector3(f.x, f.y, 3.5 * f.z))
	return out


func build(cfg: Config) -> void:
	if _generated != null:
		remove_child(_generated)
		_generated.queue_free()
	_generated = Node3D.new()
	_generated.name = "Generated"
	add_child(_generated)
	var formations := Layout.rock_formations()
	for i in formations.size():
		_build_formation(i, formations[i])
	_build_pebbles(cfg)


func _build_formation(index: int, f: Vector4) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f.w)
	var center := Vector3(f.x, Layout.sample_height(f.x, f.y), f.y)
	var body := StaticBody3D.new()
	body.name = "Formation_%d" % index
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	body.add_to_group(Layout.NAV_GROUP)
	_generated.add_child(body)
	var lod0 := SurfaceTool.new()
	lod0.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lod1 := SurfaceTool.new()
	lod1.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := rng.randi_range(3, 5)
	for i in count:
		var variant := rng.randi_range(0, Factory.ROCK_VARIANTS - 1)
		var rs := f.z * (rng.randf_range(1.6, 2.3) if i == 0 else rng.randf_range(0.55, 1.15))
		var a := rng.randf() * TAU
		var dist := 0.0 if i == 0 else rng.randf_range(1.6, 2.9) * f.z
		var lx := cos(a) * dist
		var lz := sin(a) * dist
		var wy := Layout.sample_height(center.x + lx, center.z + lz)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.15))
		b = b.scaled(Vector3.ONE * rs)
		var local := Transform3D(b, Vector3(lx, wy - center.y - 0.12 * rs, lz))
		lod0.append_from(Factory.rock_mesh(variant, 0), 0, local)
		lod1.append_from(Factory.rock_mesh(variant, 1), 0, local)
		if rs >= MIN_COLLIDER_SCALE:
			var hull := ConvexPolygonShape3D.new()
			var pts := Factory.rock_hull_points(variant)
			var scaled := PackedVector3Array()
			scaled.resize(pts.size())
			for p in pts.size():
				scaled[p] = b * pts[p]
			hull.points = scaled
			var cs := CollisionShape3D.new()
			cs.shape = hull
			cs.position = local.origin
			body.add_child(cs)
	var near := MeshInstance3D.new()
	near.mesh = lod0.commit()
	near.material_override = FOLIAGE
	MU.set_visibility(near, 0.0, 55.0)
	body.add_child(near)
	var far := MeshInstance3D.new()
	far.mesh = lod1.commit()
	far.material_override = FOLIAGE
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	MU.set_visibility(far, 55.0, 160.0, 6.0)
	body.add_child(far)


func _build_pebbles(cfg: Config) -> void:
	var rng := cfg.make_rng("pebbles")
	var per_variant: Array = []
	for v in 2:
		var arr: Array[Transform3D] = []
		per_variant.append(arr)
	var count := int(260 * clampf(cfg.density, 0.2, 2.0))
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (Layout.PLAYABLE_RADIUS - 6.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var s := rng.randf_range(0.12, 0.42)
		if r < 14.0:
			s *= 0.5                  # keep the arena centre clean
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.6, 1.0), s))
		var t := Transform3D(b, Vector3(x, Layout.sample_height(x, z) - 0.05, z))
		var list: Array[Transform3D] = per_variant[i % 2]
		list.append(t)
	for v in 2:
		var mmi := MU.make_multimesh(Factory.rock_mesh(v, 1), per_variant[v])
		mmi.name = "Pebbles_%d" % v
		mmi.material_override = FOLIAGE
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		MU.set_visibility(mmi, 0.0, 110.0)
		_generated.add_child(mmi)
