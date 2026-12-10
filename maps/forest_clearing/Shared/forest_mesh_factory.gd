@tool
class_name ForestMeshFactory
extends RefCounted
## Builds and caches every procedural mesh used by the map (trees, bushes,
## rocks, logs, mushrooms, grass, flowers, ferns). Each mesh exists once in
## memory and is shared by all instances / chunks.
##
## Painterly palette: warm sunlit tops, cool dark undersides baked into vertex
## colours = cheap fake ambient occlusion that also works on low-end GPUs.

const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")

const BROADLEAF_VARIANTS := 4
const PINE_VARIANTS := 3
const TREE_VARIANTS := BROADLEAF_VARIANTS + PINE_VARIANTS
const BUSH_VARIANTS := 2
const ROCK_VARIANTS := 3

const BARK_DARK := Color(0.22, 0.16, 0.1)
const BARK_LIGHT := Color(0.38, 0.29, 0.19)
const LEAF_PALETTES := [
	[Color(0.45, 0.58, 0.19), Color(0.12, 0.24, 0.07)],   # lush green
	[Color(0.56, 0.6, 0.2), Color(0.16, 0.26, 0.07)],     # sunlit yellow-green
	[Color(0.33, 0.5, 0.17), Color(0.08, 0.19, 0.06)],    # deep green
	[Color(0.62, 0.55, 0.22), Color(0.2, 0.24, 0.08)],    # warm olive / early autumn
]

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


static func _noise(seed_value: int, freq := 0.9) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = freq
	n.fractal_octaves = 2
	return n


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _finish(key: String, st: SurfaceTool) -> ArrayMesh:
	st.index()
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


# ---------------------------------------------------------------------- trees
static func is_pine(variant: int) -> bool:
	return variant >= BROADLEAF_VARIANTS


static func trunk_radius(variant: int) -> float:
	return 0.35 if is_pine(variant) else 0.45


## variant 0..TREE_VARIANTS-1, lod 0 (near) or 1 (far, ~50 tris)
static func tree_mesh(variant: int, lod: int) -> ArrayMesh:
	var key := "tree_%d_%d" % [variant, lod]
	if _cache.has(key):
		return _cache[key]
	var st := _begin()
	if is_pine(variant):
		_build_pine(st, variant, lod)
	else:
		_build_broadleaf(st, variant, lod)
	return _finish(key, st)


static func _build_broadleaf(st: SurfaceTool, variant: int, lod: int, size := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7001 + variant * 131
	var noise := _noise(300 + variant)
	var pal: Array = LEAF_PALETTES[variant % LEAF_PALETTES.size()]
	var leaf_top: Color = pal[0]
	var leaf_bottom: Color = pal[1]
	var h := rng.randf_range(4.6, 6.0) * size
	var lean := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35)) * size
	var top := lean + Vector3(0, h, 0)
	if lod == 0:
		var pts: Array[Vector3] = [Vector3(0, -0.4, 0), Vector3(0, 0.6, 0) * size, lean * 0.35 + Vector3(0, h * 0.5, 0), top]
		var radii: Array[float] = [0.62 * size, 0.38 * size, 0.31 * size, 0.2 * size]
		for i in 3:
			var t0 := float(i) / 3.0
			var t1 := float(i + 1) / 3.0
			MU.add_cylinder(st, pts[i], pts[i + 1], radii[i], radii[i + 1], 7,
				BARK_DARK.lerp(BARK_LIGHT, t0), BARK_DARK.lerp(BARK_LIGHT, t1), t0 * 0.12, t1 * 0.12, false, false, 0.35)
		for b in rng.randi_range(2, 3):
			var ang := rng.randf() * TAU
			var start := lean * 0.6 + Vector3(0, h * rng.randf_range(0.55, 0.75), 0)
			var tip := start + Vector3(cos(ang), rng.randf_range(0.7, 1.1), sin(ang)) * rng.randf_range(1.3, 1.9) * size
			MU.add_cylinder(st, start, tip, 0.13 * size, 0.06 * size, 5, BARK_DARK, BARK_LIGHT, 0.12, 0.45)
		var blobs := rng.randi_range(5, 7)
		for i in blobs:
			var off := Vector3(0, 1.5, 0) * size
			if i > 0:
				var a := TAU * float(i) / (blobs - 1) + rng.randf() * 0.5
				var spread := rng.randf_range(1.3, 2.0) * size
				off = Vector3(cos(a) * spread, rng.randf_range(0.1, 1.3) * size, sin(a) * spread)
			var r := rng.randf_range(1.5, 2.1) * size
			MU.add_blob(st, top + off, Vector3(r, r * 0.78, r), 1, noise, 0.22, leaf_top, leaf_bottom, 1.0)
	else:
		MU.add_cylinder(st, Vector3(0, -0.4, 0), top, 0.45 * size, 0.2 * size, 5, BARK_DARK, BARK_LIGHT, 0.0, 0.1)
		MU.add_blob(st, top + Vector3(0, 0.9, 0) * size, Vector3(3.1, 2.3, 3.1) * size, 0, noise, 0.18, leaf_top, leaf_bottom, 1.0)
		MU.add_blob(st, top + Vector3(0.4, 2.3, -0.3) * size, Vector3(2.0, 1.5, 2.0) * size, 0, noise, 0.18, leaf_top, leaf_bottom, 1.0)


static func _build_pine(st: SurfaceTool, variant: int, lod: int, size := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + variant * 211
	var h := rng.randf_range(8.0, 10.5) * size
	var lean := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)) * size
	var needle_dark := Color(0.07, 0.17, 0.09).lerp(Color(0.1, 0.2, 0.08), rng.randf())
	var needle_light := Color(0.19, 0.34, 0.15).lerp(Color(0.27, 0.38, 0.14), rng.randf())
	MU.add_cylinder(st, Vector3(0, -0.4, 0), lean + Vector3(0, h, 0), 0.38 * size, 0.07 * size,
		6 if lod == 0 else 4, BARK_DARK, BARK_LIGHT, 0.0, 0.25)
	var layers := 5 if lod == 0 else 2
	for i in layers:
		var t := float(i) / (layers - 1)
		var y := lerpf(2.0, h - 1.7, t) * (1.0 if lod == 0 else 0.92)
		var radius := lerpf(2.8, 0.9, t) * rng.randf_range(0.9, 1.1) * size
		var cone_h := lerpf(2.7, 2.1, t) * size
		if lod > 0:
			radius = lerpf(2.9, 1.7, t) * size
			cone_h = h * 0.55
		MU.add_cone(st, lean * (y / h) + Vector3(0, y, 0), cone_h, radius, 10 if lod == 0 else 6,
			needle_dark, needle_light, 0.55, 1.0, rng, 0.35 * size)


## Single hero tree (bigger, extra detail) for hand placement.
static func hero_tree_mesh(pine: bool, variant: int, lod: int, size: float) -> ArrayMesh:
	var key := "hero_%s_%d_%d_%.2f" % [pine, variant, lod, size]
	if _cache.has(key):
		return _cache[key]
	var st := _begin()
	if pine:
		_build_pine(st, BROADLEAF_VARIANTS + variant % PINE_VARIANTS, lod, size)
	else:
		_build_broadleaf(st, variant % BROADLEAF_VARIANTS, lod, size)
	return _finish(key, st)


# --------------------------------------------------------------- understorey
static func bush_mesh(variant: int, lod: int) -> ArrayMesh:
	var key := "bush_%d_%d" % [variant, lod]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5100 + variant * 17
	var noise := _noise(810 + variant, 1.2)
	var st := _begin()
	var top := Color(0.36, 0.5, 0.16) if variant == 0 else Color(0.3, 0.45, 0.17)
	var bottom := Color(0.08, 0.17, 0.05)
	var count := rng.randi_range(3, 4) if lod == 0 else 1
	for i in count:
		var a := rng.randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * (rng.randf_range(0.25, 0.55) if i > 0 else 0.0)
		var r := rng.randf_range(0.55, 0.85) if lod == 0 else 0.95
		MU.add_blob(st, off + Vector3(0, r * 0.55, 0), Vector3(r, r * 0.8, r), 1 if lod == 0 else 0,
			noise, 0.28, top, bottom, 0.5, false, -0.05)
	if variant == 1 and lod == 0:   # berry bush
		for i in 7:
			var a := rng.randf() * TAU
			var p := Vector3(cos(a) * 0.75, rng.randf_range(0.4, 0.9), sin(a) * 0.75)
			MU.add_blob(st, p, Vector3.ONE * 0.07, 0, null, 0.0, Color(0.75, 0.12, 0.12), Color(0.4, 0.05, 0.08), 0.5)
	return _finish(key, st)


static func mushroom_mesh() -> ArrayMesh:
	var key := "mushroom"
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var st := _begin()
	for i in 3:
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0, sin(a)) * (0.12 * i)
		var h := rng.randf_range(0.12, 0.24)
		var stem := Color(0.86, 0.82, 0.7)
		MU.add_cylinder(st, base - Vector3(0, 0.05, 0), base + Vector3(0, h, 0), 0.035, 0.028, 5, stem, stem, 0.0, 0.0)
		MU.add_blob(st, base + Vector3(0, h, 0), Vector3(0.1, 0.06, 0.1) * rng.randf_range(0.9, 1.4), 1, null, 0.0,
			Color(0.78, 0.2, 0.1), Color(0.9, 0.85, 0.72), 0.0, false, base.y + h - 0.01)
	return _finish(key, st)


static func log_mesh(variant: int) -> ArrayMesh:
	var key := "log_%d" % variant
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4400 + variant
	var st := _begin()
	var length := rng.randf_range(4.0, 5.2)
	var r := 0.4
	MU.add_cylinder(st, Vector3(-length * 0.5, r - 0.08, 0), Vector3(length * 0.5, r - 0.1, 0.15),
		r, r * 0.8, 9, BARK_DARK, BARK_LIGHT, 0.0, 0.0, true, true, 0.9)
	# broken branch stub
	MU.add_cylinder(st, Vector3(0.6, r, 0.1), Vector3(1.0, r + 0.7, 0.5), 0.1, 0.05, 5, BARK_DARK, BARK_LIGHT, 0.0, 0.0)
	return _finish(key, st)


static func log_length(variant: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4400 + variant
	return rng.randf_range(4.0, 5.2)


# ----------------------------------------------------------------------- rocks
static func rock_mesh(variant: int, lod: int) -> ArrayMesh:
	var key := "rock_%d_%d" % [variant, lod]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 6200 + variant * 29
	var noise := _noise(620 + variant, 1.1)
	var st := _begin()
	var radii := Vector3(rng.randf_range(1.0, 1.5), rng.randf_range(0.6, 0.95), rng.randf_range(0.85, 1.2))
	MU.add_blob(st, Vector3.ZERO, radii, 2 if lod == 0 else 1, noise, 0.32,
		Color(0.5, 0.49, 0.45), Color(0.24, 0.23, 0.22), 0.0, true, -0.3,
		Color(0.27, 0.37, 0.13, 0.75))
	return _finish(key, st)


## Convex hull input points (local, unscaled) for collision.
static func rock_hull_points(variant: int) -> PackedVector3Array:
	var key := "rock_hull_%d" % variant
	if _cache.has(key):
		return _cache[key]
	var arrays := rock_mesh(variant, 1).surface_get_arrays(0)
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	_cache[key] = pts
	return pts


# ------------------------------------------------- grass-shader meshes (+ UV)
static func grass_clump(blades: int) -> ArrayMesh:
	var key := "grass_%d" % blades
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 31 + blades
	var st := _begin()
	for i in blades:
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.18)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.25)
		var tip := Color(0.5, 0.62, 0.2).lerp(Color(0.62, 0.6, 0.25), rng.randf() * 0.4)
		MU.add_blade(st, base, rng.randf() * TAU, rng.randf_range(0.05, 0.08), rng.randf_range(0.7, 1.0),
			lean, Color(0.14, 0.23, 0.06), tip)
	return _finish(key, st)


## Wildflower clump: stems + star petals (UV.x = 1 -> tinted per instance).
static func flower_clump() -> ArrayMesh:
	var key := "flowers"
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 512
	var st := _begin()
	for i in 3:
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.12)
		var h := rng.randf_range(0.3, 0.45)
		var lean := Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
		MU.add_blade(st, base, rng.randf() * TAU, 0.025, h, lean, Color(0.14, 0.25, 0.07), Color(0.3, 0.45, 0.14))
		var head := base + lean + Vector3(0, h, 0)
		var petals := 5
		var pr := 0.06
		for p in petals:
			var a0 := TAU * p / petals
			var a1 := TAU * (p + 0.5) / petals
			var p0 := head + Vector3(cos(a0) * pr, 0.01, sin(a0) * pr)
			var p1 := head + Vector3(cos(a1) * pr * 0.45, 0.015, sin(a1) * pr * 0.45)
			var p2 := head + Vector3(cos(a0 + TAU / petals) * pr, 0.01, sin(a0 + TAU / petals) * pr)
			MU.vtx_uv(st, head + Vector3(0, 0.02, 0), Vector3.UP, Color(1.0, 0.85, 0.2), Vector2(0.0, 1.0))
			MU.vtx_uv(st, p0, Vector3.UP, Color.WHITE, Vector2(1.0, 1.0))
			MU.vtx_uv(st, p1, Vector3.UP, Color.WHITE, Vector2(1.0, 1.0))
			MU.vtx_uv(st, head + Vector3(0, 0.02, 0), Vector3.UP, Color(1.0, 0.85, 0.2), Vector2(0.0, 1.0))
			MU.vtx_uv(st, p1, Vector3.UP, Color.WHITE, Vector2(1.0, 1.0))
			MU.vtx_uv(st, p2, Vector3.UP, Color.WHITE, Vector2(1.0, 1.0))
	return _finish(key, st)


static func fern_mesh() -> ArrayMesh:
	var key := "fern"
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 2718
	var st := _begin()
	var fronds := 8
	for i in fronds:
		var a := TAU * i / fronds + rng.randf_range(-0.2, 0.2)
		MU.add_frond(st, a, rng.randf_range(0.7, 1.0), rng.randf_range(0.35, 0.55), 0.13,
			Color(0.09, 0.2, 0.06), Color(0.3, 0.48, 0.14))
	return _finish(key, st)
