@tool
extends Node3D
## Meadow grass + wildflowers as chunked MultiMeshInstance3D.
##  * 16 m chunks -> frustum + distance culling per chunk
##  * opaque geometry blades (no alpha) and no shadow casting
##  * short grass in the combat centre, tall grass ring at the arena edge
##  * V2: per-instance dryness patches + canopy AO tint (no extra draw calls)
##  * density = ForestConfig.grass_density (quality x user "vegetation_density")

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const Config = preload("res://maps/forest_clearing/Shared/forest_config.gd")
const Factory = preload("res://maps/forest_clearing/Shared/forest_mesh_factory.gd")
const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")
const GRASS = preload("res://maps/forest_clearing/Shared/grass_material.tres")

const CHUNK := 16.0
const EXTENT := 56.0
const FLOWER_PALETTE: Array[Color] = [
	Color(1.0, 0.84, 0.2), Color(0.96, 0.95, 0.9), Color(0.62, 0.42, 0.86),
	Color(0.95, 0.45, 0.35), Color(0.45, 0.62, 0.98)]

var clump_count := 0
var _generated: Node3D


func build(cfg: Config) -> void:
	if _generated != null:
		remove_child(_generated)
		_generated.queue_free()
	_generated = Node3D.new()
	_generated.name = "Generated"
	add_child(_generated)
	clump_count = 0
	if cfg.grass_density <= 0.01:
		return
	var grass_mesh := Factory.grass_clump(cfg.grass_blades)
	var flower_mesh := Factory.flower_clump()
	var n := int(ceil(EXTENT * 2.0 / CHUNK))
	for cz in n:
		for cx in n:
			var x0 := -EXTENT + cx * CHUNK
			var z0 := -EXTENT + cz * CHUNK
			var center := Vector3(x0 + CHUNK * 0.5, 0.0, z0 + CHUNK * 0.5)
			if Vector2(center.x, center.z).length() - CHUNK * 0.71 > EXTENT:
				continue
			center.y = Layout.sample_height(center.x, center.z)
			_build_chunk(cfg, cx, cz, x0, z0, center, grass_mesh, flower_mesh)


func _build_chunk(cfg: Config, cx: int, cz: int, x0: float, z0: float, center: Vector3,
		grass_mesh: Mesh, flower_mesh: Mesh) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cfg.map_seed, cx, cz))
	var grass_t: Array[Transform3D] = []
	var grass_c := PackedColorArray()
	var flower_t: Array[Transform3D] = []
	var flower_c := PackedColorArray()
	var attempts := int(CHUNK * CHUNK * cfg.grass_density)
	for i in attempts:
		var x := x0 + rng.randf() * CHUNK
		var z := z0 + rng.randf() * CHUNK
		var keep := rng.randf()
		var rot := rng.randf() * TAU
		var hj := rng.randf_range(0.75, 1.25)
		var wj := rng.randf_range(0.8, 1.3)
		var fl := rng.randf()
		var tint := rng.randf()
		var r := sqrt(x * x + z * z)
		if r > EXTENT or keep > Layout.grass_density(x, z):
			continue
		var pos := Vector3(x, Layout.sample_height(x, z) - 0.03, z) - center
		var pw := Layout.path_weight(x, z)
		if r > 5.0 and r < Layout.FOREST_INNER and pw < 0.2 and fl < 0.05:
			var s := lerpf(0.8, 1.2, hj - 0.75)
			flower_t.append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * s), pos))
			var col: Color = FLOWER_PALETTE[int(tint * FLOWER_PALETTE.size()) % FLOWER_PALETTE.size()]
			col.a = 1.0                      # flower flag (see grass.gdshader)
			flower_c.append(col)
		else:
			var h := Layout.grass_height(x, z) * hj
			grass_t.append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(wj, h, wj)), pos))
			# V2 variation: dry golden patches + darker grass under the canopy.
			var ao := Layout.sample_ao(x, z)
			grass_c.append(Color(Layout.dryness(x, z) * (0.6 + 0.4 * tint), clampf(ao * 0.85 + (tint - 0.5) * 0.3, 0.0, 1.0), 0.0, 0.0))
	clump_count += grass_t.size() + flower_t.size()
	for pair in [[grass_mesh, grass_t, grass_c, "Grass"], [flower_mesh, flower_t, flower_c, "Flowers"]]:
		var transforms: Array[Transform3D] = pair[1]
		if transforms.is_empty():
			continue
		var mmi := MU.make_multimesh(pair[0], transforms, pair[2])
		mmi.name = "%s_%d_%d" % [pair[3], cx, cz]
		mmi.position = center
		mmi.material_override = GRASS
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		MU.set_visibility(mmi, 0.0, cfg.grass_distance, 3.0)
		_generated.add_child(mmi)
