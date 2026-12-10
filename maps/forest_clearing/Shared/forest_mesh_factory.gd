@tool
class_name ForestMeshFactory
extends RefCounted
## Builds and caches every procedural mesh used by the map (V2).
##
## V2 changes: layered canopies with an inner shadow core and root flares,
## birch trees, pines with drooping double layers, 3 LOD levels for every tree,
## strata/faceted rocks with crisp moss caps, stumps and saplings. Every
## foliage mesh writes a surface id in UV.x (leaf / bark / stone / wood) so the
## shared foliage shader can add triplanar texture detail.
##
## Painterly palette: warm sunlit tops, cool dark undersides baked into vertex
## colours = cheap fake ambient occlusion that also works on low-end GPUs.

const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")

const BROADLEAF_VARIANTS := 4
const PINE_VARIANTS := 3
const BIRCH_VARIANTS := 2
const PINE_START := BROADLEAF_VARIANTS
const BIRCH_START := BROADLEAF_VARIANTS + PINE_VARIANTS
const TREE_VARIANTS := BROADLEAF_VARIANTS + PINE_VARIANTS + BIRCH_VARIANTS
const TREE_LODS := 3
const BUSH_VARIANTS := 2
const ROCK_VARIANTS := 4

const BARK_DARK := Color(0.2, 0.15, 0.1)
const BARK_LIGHT := Color(0.4, 0.31, 0.2)
const BIRCH_BARK := Color(0.86, 0.84, 0.78)
const BIRCH_MARK := Color(0.16, 0.15, 0.14)
const LEAF_PALETTES := [
	[Color(0.47, 0.6, 0.2), Color(0.11, 0.23, 0.06)],     # lush green
	[Color(0.58, 0.62, 0.21), Color(0.15, 0.25, 0.07)],   # sunlit yellow-green
	[Color(0.34, 0.52, 0.18), Color(0.07, 0.18, 0.06)],   # deep green
	[Color(0.66, 0.56, 0.22), Color(0.2, 0.23, 0.08)],    # warm olive / early autumn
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
	MU.set_material(MU.MAT_LEAF)
	return st


static func _finish(key: String, st: SurfaceTool) -> ArrayMesh:
	st.index()
	var mesh := st.commit()
	_cache[key] = mesh
	MU.set_material(MU.MAT_LEAF)
	return mesh


# ---------------------------------------------------------------------- trees
static func is_pine(variant: int) -> bool:
	return variant >= PINE_START and variant < BIRCH_START


static func is_birch(variant: int) -> bool:
	return variant >= BIRCH_START


static func trunk_radius(variant: int) -> float:
	if is_birch(variant):
		return 0.25
	return 0.35 if is_pine(variant) else 0.45


## variant 0..TREE_VARIANTS-1, lod 0 (near, full), 1 (mid), 2 (far, ~60 tris)
static func tree_mesh(variant: int, lod: int) -> ArrayMesh:
	var key := "tree_%d_%d" % [variant, lod]
	if _cache.has(key):
		return _cache[key]
	var st := _begin()
	if is_birch(variant):
		_build_birch(st, variant - BIRCH_START, lod)
	elif is_pine(variant):
		_build_pine(st, variant - PINE_START, lod)
	else:
		_build_broadleaf(st, variant, lod)
	return _finish(key, st)


static func _roots(st: SurfaceTool, rng: RandomNumberGenerator, count: int, radius: float, size: float) -> void:
	MU.set_material(MU.MAT_BARK)
	for i in count:
		var a := TAU * i / count + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		MU.add_cylinder(st, Vector3(0, 0.55, 0) * size + d * radius * 0.3, d * radius * rng.randf_range(2.2, 3.0) - Vector3(0, 0.25, 0),
			0.2 * size, 0.05 * size, 5, BARK_DARK.darkened(0.2), BARK_DARK, 0.0, 0.0, false, false, 0.5)


static func _build_broadleaf(st: SurfaceTool, variant: int, lod: int, size := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7001 + variant * 131
	var noise := _noise(300 + variant)
	var pal: Array = LEAF_PALETTES[variant % LEAF_PALETTES.size()]
	var leaf_top: Color = pal[0]
	var leaf_bottom: Color = pal[1]
	var core := leaf_bottom.darkened(0.35)
	var h := rng.randf_range(4.6, 6.0) * size
	var lean := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35)) * size
	var top := lean + Vector3(0, h, 0)
	MU.set_material(MU.MAT_BARK)
	if lod == 0:
		var pts: Array[Vector3] = [Vector3(0, -0.4, 0), Vector3(0, 0.7, 0) * size, lean * 0.35 + Vector3(0, h * 0.5, 0), top]
		var radii: Array[float] = [0.62 * size, 0.4 * size, 0.31 * size, 0.2 * size]
		for i in 3:
			var t0 := float(i) / 3.0
			var t1 := float(i + 1) / 3.0
			MU.add_cylinder(st, pts[i], pts[i + 1], radii[i], radii[i + 1], 8,
				BARK_DARK.lerp(BARK_LIGHT, t0), BARK_DARK.lerp(BARK_LIGHT, t1), t0 * 0.12, t1 * 0.12, false, false, 0.45)
		_roots(st, rng, 4, 0.5 * size, size)
		MU.set_material(MU.MAT_BARK)
		for b in rng.randi_range(3, 4):
			var ang := rng.randf() * TAU
			var start := lean * 0.6 + Vector3(0, h * rng.randf_range(0.55, 0.78), 0)
			var tip := start + Vector3(cos(ang), rng.randf_range(0.6, 1.0), sin(ang)) * rng.randf_range(1.4, 2.1) * size
			MU.add_cylinder(st, start, tip, 0.14 * size, 0.05 * size, 5, BARK_DARK, BARK_LIGHT, 0.12, 0.5)
		MU.set_material(MU.MAT_LEAF)
		# Dark inner core: fills gaps between clumps -> depth instead of see-through.
		MU.add_blob(st, top + Vector3(0, 1.1, 0) * size, Vector3(2.2, 1.6, 2.2) * size, 1, noise, 0.15, core.lightened(0.1), core, 0.8)
		# Lower tier
		var lower := rng.randi_range(5, 6)
		for i in lower:
			var a := TAU * float(i) / lower + rng.randf() * 0.5
			var spread := rng.randf_range(1.6, 2.3) * size
			var r := rng.randf_range(1.3, 1.8) * size
			var off := Vector3(cos(a) * spread, rng.randf_range(0.0, 0.7) * size, sin(a) * spread)
			MU.add_blob(st, top + off, Vector3(r, r * 0.75, r), 1, noise, 0.25, leaf_top.darkened(0.08), leaf_bottom, 1.0)
		# Upper tier + crown
		for i in 3:
			var a := TAU * float(i) / 3.0 + rng.randf()
			var off := Vector3(cos(a) * 1.0, 1.5, sin(a) * 1.0) * size
			var r := rng.randf_range(1.3, 1.6) * size
			MU.add_blob(st, top + off, Vector3(r, r * 0.8, r), 1, noise, 0.25, leaf_top, leaf_bottom, 1.0)
		MU.add_blob(st, top + Vector3(0, 2.4, 0) * size, Vector3(1.2, 1.0, 1.2) * size, 1, noise, 0.25, leaf_top.lightened(0.08), leaf_bottom, 1.0)
	elif lod == 1:
		MU.add_cylinder(st, Vector3(0, -0.4, 0), top, 0.5 * size, 0.2 * size, 6, BARK_DARK, BARK_LIGHT, 0.0, 0.1)
		MU.set_material(MU.MAT_LEAF)
		for i in 4:
			var a := TAU * float(i) / 4.0 + 0.4
			var off := Vector3(cos(a) * 1.5, 0.4 + (i % 2) * 0.9, sin(a) * 1.5) * size
			MU.add_blob(st, top + off, Vector3(1.9, 1.5, 1.9) * size, 1, noise, 0.2, leaf_top, leaf_bottom, 1.0)
		MU.add_blob(st, top + Vector3(0, 2.0, 0) * size, Vector3(1.5, 1.2, 1.5) * size, 0, noise, 0.2, leaf_top, leaf_bottom, 1.0)
	else:
		MU.add_cylinder(st, Vector3(0, -0.4, 0), top, 0.45 * size, 0.2 * size, 5, BARK_DARK, BARK_LIGHT, 0.0, 0.1)
		MU.set_material(MU.MAT_LEAF)
		MU.add_blob(st, top + Vector3(0, 0.9, 0) * size, Vector3(3.1, 2.3, 3.1) * size, 0, noise, 0.18, leaf_top, leaf_bottom, 1.0)
		MU.add_blob(st, top + Vector3(0.4, 2.3, -0.3) * size, Vector3(2.0, 1.5, 2.0) * size, 0, noise, 0.18, leaf_top, leaf_bottom, 1.0)


static func _build_pine(st: SurfaceTool, variant: int, lod: int, size := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + variant * 211
	var h := rng.randf_range(8.0, 10.8) * size
	var lean := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)) * size
	var needle_dark := Color(0.06, 0.16, 0.08).lerp(Color(0.1, 0.2, 0.08), rng.randf())
	var needle_light := Color(0.19, 0.34, 0.15).lerp(Color(0.28, 0.4, 0.15), rng.randf())
	MU.set_material(MU.MAT_BARK)
	MU.add_cylinder(st, Vector3(0, -0.4, 0), lean + Vector3(0, h, 0), 0.4 * size, 0.07 * size,
		[7, 5, 4][lod], BARK_DARK, BARK_LIGHT, 0.0, 0.25, false, false, 0.3)
	if lod == 0:
		_roots(st, rng, 3, 0.4 * size, size)
	MU.set_material(MU.MAT_LEAF)
	var layers: int = [6, 3, 2][lod]
	var sides: int = [11, 7, 5][lod]
	for i in layers:
		var t := float(i) / (layers - 1)
		var y := lerpf(1.9, h - 1.8, t)
		var radius := lerpf(2.9, 0.85, t) * rng.randf_range(0.9, 1.1) * size
		var cone_h := lerpf(2.6, 2.0, t) * size
		if lod > 0:
			radius = lerpf(3.0, 1.6, t) * size
			cone_h = h * (0.5 if lod == 1 else 0.58)
		var base := lean * (y / h) + Vector3(0, y, 0)
		MU.add_cone(st, base, cone_h, radius, sides, needle_dark, needle_light, 0.55, 1.0, rng, 0.45 * size)
		if lod == 0:
			# Inner darker layer = depth between the drooping skirts.
			MU.add_cone(st, base + Vector3(0, 0.35, 0) * size, cone_h * 0.8, radius * 0.7, 7,
				needle_dark.darkened(0.3), needle_dark, 0.6, 0.9, rng, 0.2 * size)
	if lod == 0:
		var tip := lean + Vector3(0, h, 0)
		MU.add_cone(st, tip - Vector3(0, 0.6, 0) * size, 1.6 * size, 0.35 * size, 6, needle_dark, needle_light, 0.8, 1.0, rng, 0.0)


static func _build_birch(st: SurfaceTool, variant: int, lod: int, size := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12100 + variant * 53
	var noise := _noise(1300 + variant, 1.1)
	var h := rng.randf_range(7.0, 8.8) * size
	var lean := Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.45, 0.45)) * size
	var leaf_top := Color(0.66, 0.7, 0.26).lerp(Color(0.74, 0.68, 0.24), rng.randf() * 0.5)
	var leaf_bottom := Color(0.2, 0.3, 0.08)
	MU.set_material(MU.MAT_BARK)
	var segs: int = [6, 3, 1][lod]
	for i in segs:
		var t0 := float(i) / segs
		var t1 := float(i + 1) / segs
		var p0 := lean * t0 * t0 + Vector3(0, -0.3 + h * t0, 0)
		var p1 := lean * t1 * t1 + Vector3(0, -0.3 + h * t1, 0)
		# Alternating white bark and dark lenticel bands.
		var c0 := BIRCH_BARK.lerp(BIRCH_MARK, 0.75 if (lod == 0 and i % 2 == 1 and rng.randf() < 0.6) else rng.randf() * 0.15)
		MU.add_cylinder(st, p0, p1, lerpf(0.28, 0.08, t0) * size, lerpf(0.28, 0.08, t1) * size, [7, 5, 4][lod],
			c0, BIRCH_BARK.darkened(rng.randf() * 0.1), t0 * 0.2, t1 * 0.2)
	MU.set_material(MU.MAT_LEAF)
	var blobs: int = [6, 3, 2][lod]
	for i in blobs:
		var t := float(i) / maxi(blobs - 1, 1)
		var y := lerpf(h * 0.45, h * 0.98, t)
		var a := rng.randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.3, 0.9) * size * (1.0 - t * 0.5)
		var r := lerpf(1.25, 0.8, t) * size * (1.3 if lod == 2 else 1.0)
		MU.add_blob(st, lean * (y / h) * (y / h) + Vector3(0, y, 0) + off, Vector3(r, r * 1.15, r),
			1 if lod < 2 else 0, noise, 0.3, leaf_top, leaf_bottom, 1.0)


## Single hero tree (bigger) for hand placement.
static func hero_tree_mesh(pine: bool, variant: int, lod: int, size: float) -> ArrayMesh:
	var key := "hero_%s_%d_%d_%.2f" % [pine, variant, lod, size]
	if _cache.has(key):
		return _cache[key]
	var st := _begin()
	if pine:
		_build_pine(st, variant % PINE_VARIANTS, lod, size)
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
	var top := Color(0.38, 0.52, 0.16) if variant == 0 else Color(0.31, 0.46, 0.17)
	var bottom := Color(0.07, 0.16, 0.05)
	MU.add_blob(st, Vector3(0, 0.4, 0), Vector3(0.7, 0.45, 0.7), 0, noise, 0.2, bottom.lightened(0.1), bottom.darkened(0.3), 0.4)
	var count := rng.randi_range(4, 5) if lod == 0 else 1
	for i in count:
		var a := rng.randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * (rng.randf_range(0.3, 0.6) if i > 0 else 0.0)
		var r := rng.randf_range(0.5, 0.8) if lod == 0 else 0.95
		MU.add_blob(st, off + Vector3(0, r * 0.6, 0), Vector3(r, r * 0.8, r), 1 if lod == 0 else 0,
			noise, 0.3, top, bottom, 0.5, false, -0.05)
	if variant == 1 and lod == 0:   # berry bush
		for i in 9:
			var a := rng.randf() * TAU
			var p := Vector3(cos(a) * 0.78, rng.randf_range(0.4, 0.95), sin(a) * 0.78)
			MU.add_blob(st, p, Vector3.ONE * 0.07, 0, null, 0.0, Color(0.8, 0.13, 0.12), Color(0.4, 0.05, 0.08), 0.5)
	return _finish(key, st)


## Young tree (no collision) to break up the forest floor.
static func sapling_mesh() -> ArrayMesh:
	var key := "sapling"
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 333
	var noise := _noise(334, 1.3)
	var st := _begin()
	MU.set_material(MU.MAT_BARK)
	MU.add_cylinder(st, Vector3(0, -0.1, 0), Vector3(0.1, 1.6, 0.05), 0.06, 0.03, 5, BARK_DARK, BARK_LIGHT, 0.0, 0.4)
	MU.set_material(MU.MAT_LEAF)
	for i in 3:
		var a := TAU * i / 3.0
		MU.add_blob(st, Vector3(cos(a) * 0.35, 1.5 + i * 0.25, sin(a) * 0.35), Vector3(0.5, 0.4, 0.5), 1, noise, 0.3,
			Color(0.5, 0.62, 0.22), Color(0.14, 0.26, 0.07), 1.0)
	return _finish(key, st)


static func mushroom_mesh() -> ArrayMesh:
	var key := "mushroom"
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var st := _begin()
	MU.set_material(MU.MAT_WOOD)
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
	MU.set_material(MU.MAT_BARK)
	var length := rng.randf_range(4.0, 5.2)
	var r := 0.4
	MU.add_cylinder(st, Vector3(-length * 0.5, r - 0.08, 0), Vector3(length * 0.5, r - 0.1, 0.15),
		r, r * 0.8, 10, BARK_DARK, BARK_LIGHT, 0.0, 0.0, false, false, 0.9)
	# Cut ends show light wood.
	MU.set_material(MU.MAT_WOOD)
	var wood := Color(0.62, 0.48, 0.3)
	MU.add_cylinder(st, Vector3(-length * 0.5 - 0.01, r - 0.08, 0), Vector3(-length * 0.5 + 0.01, r - 0.08, 0),
		r * 0.98, r * 0.98, 10, wood, wood, 0.0, 0.0, true, true)
	MU.set_material(MU.MAT_BARK)
	MU.add_cylinder(st, Vector3(0.6, r, 0.1), Vector3(1.0, r + 0.7, 0.5), 0.1, 0.05, 5, BARK_DARK, BARK_LIGHT, 0.0, 0.0)
	return _finish(key, st)


static func log_length(variant: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4400 + variant
	return rng.randf_range(4.0, 5.2)


static func stump_mesh(variant: int) -> ArrayMesh:
	var key := "stump_%d" % variant
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 8800 + variant
	var st := _begin()
	var h := rng.randf_range(0.35, 0.7)
	var r := rng.randf_range(0.32, 0.45)
	MU.set_material(MU.MAT_BARK)
	MU.add_cylinder(st, Vector3(0, -0.2, 0), Vector3(0, h, 0), r * 1.15, r, 9, BARK_DARK, BARK_LIGHT, 0.0, 0.0, false, false, 0.7)
	_roots(st, rng, 4, r, 0.7)
	MU.set_material(MU.MAT_WOOD)
	MU.add_cylinder(st, Vector3(0, h - 0.02, 0), Vector3(0, h + rng.randf_range(0.0, 0.06), 0), r * 0.95, r * 0.9, 9,
		Color(0.58, 0.45, 0.28), Color(0.68, 0.54, 0.34), 0.0, 0.0, true)
	return _finish(key, st)


# ----------------------------------------------------------------------- rocks
## Faceted, noise-displaced rock with optional strata terraces and crisp moss
## caps. variant 0 boulder, 1 angular, 2 tall standing stone, 3 flat slab.
static func rock_mesh(variant: int, lod: int) -> ArrayMesh:
	var key := "rock_%d_%d" % [variant, lod]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 6200 + variant * 29
	var noise := _noise(620 + variant, 1.1)
	var st := _begin()
	MU.set_material(MU.MAT_STONE)
	var radii: Vector3
	var strata := 0.0
	match variant % ROCK_VARIANTS:
		0: radii = Vector3(rng.randf_range(1.0, 1.3), rng.randf_range(0.7, 0.9), rng.randf_range(0.9, 1.1))
		1:
			radii = Vector3(1.3, 0.75, 1.0)
			strata = 0.45
		2: radii = Vector3(0.6, 1.5, 0.55)
		_:
			radii = Vector3(1.5, 0.4, 1.1)
			strata = 0.3
	var data := MU.icosphere(2 if lod == 0 else 1)
	var dirs: Array[Vector3] = data[0]
	var faces: Array[Vector3i] = data[1]
	var pts := PackedVector3Array()
	pts.resize(dirs.size())
	var crev := PackedFloat32Array()
	crev.resize(dirs.size())
	for i in dirs.size():
		var d := dirs[i]
		var n := noise.get_noise_3dv(d * 1.6 + Vector3(variant * 3.1, 0, 0))
		var n2 := noise.get_noise_3dv(d * 4.0 + Vector3(0, variant * 2.3, 0)) * 0.35
		var p := Vector3(d.x * radii.x, d.y * radii.y, d.z * radii.z) * (1.0 + (n + n2) * 0.3)
		if strata > 0.0:
			var layer := 0.28
			p.y = lerpf(p.y, floor(p.y / layer) * layer + layer * 0.5, strata)
		p.y = maxf(p.y, -0.3)
		pts[i] = p
		crev[i] = clampf(-(n + n2) * 2.0, 0.0, 1.0)
	var stone_light := Color(0.52, 0.5, 0.46)
	var stone_dark := Color(0.25, 0.24, 0.23)
	var moss := Color(0.27, 0.38, 0.13)
	for f in faces:
		var a := pts[f.x]
		var b := pts[f.y]
		var c := pts[f.z]
		var fn := (b - a).cross(c - a).normalized()
		var h := clampf(((a.y + b.y + c.y) / 3.0 + 0.3) / (radii.y + 0.3), 0.0, 1.0)
		var cv := (crev[f.x] + crev[f.y] + crev[f.z]) / 3.0
		var col := stone_dark.lerp(stone_light, h * 0.7 + 0.3).lerp(stone_dark.darkened(0.3), cv * 0.6)
		col = col.lerp(Color(0.5, 0.46, 0.38), rng.randf() * 0.15)   # warm/cool facet variation
		if fn.y > 0.6:
			col = col.lerp(moss, smoothstep(0.6, 0.9, fn.y) * 0.85)
		col.a = 0.0
		MU.tri(st, a, b, c, fn, fn, fn, col, col, col)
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
		var base := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.2)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.3)
		var tip := Color(0.5, 0.63, 0.2).lerp(Color(0.64, 0.62, 0.26), rng.randf() * 0.45)
		var wide := i % 4 == 0
		MU.add_blade(st, base, rng.randf() * TAU, rng.randf_range(0.08, 0.11) if wide else rng.randf_range(0.04, 0.07),
			rng.randf_range(0.55, 0.75) if wide else rng.randf_range(0.75, 1.05), lean, Color(0.13, 0.22, 0.06), tip)
	return _finish(key, st)


## Wildflower clump: stems + star petals (UV.x = 1 -> tinted per instance).
static func flower_clump() -> ArrayMesh:
	var key := "flowers"
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 512
	var st := _begin()
	for i in 4:
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.14)
		var h := rng.randf_range(0.28, 0.48)
		var lean := Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
		MU.add_blade(st, base, rng.randf() * TAU, 0.025, h, lean, Color(0.14, 0.25, 0.07), Color(0.3, 0.45, 0.14))
		MU.add_blade(st, base, rng.randf() * TAU, 0.06, h * 0.45, Vector3(cos(a), 0, sin(a)) * 0.08, Color(0.12, 0.24, 0.06), Color(0.28, 0.44, 0.13))
		var head := base + lean + Vector3(0, h, 0)
		var petals := 5 if i % 2 == 0 else 6
		var pr := 0.065 if i % 2 == 0 else 0.05
		for p in petals:
			var a0 := TAU * p / petals
			var a1 := TAU * (p + 0.5) / petals
			var p0 := head + Vector3(cos(a0) * pr, 0.01, sin(a0) * pr)
			var p1 := head + Vector3(cos(a1) * pr * 0.45, 0.015, sin(a1) * pr * 0.45)
			var p2 := head + Vector3(cos(a0 + TAU / petals) * pr, 0.01, sin(a0 + TAU / petals) * pr)
			var center := head + Vector3(0, 0.02, 0)
			var yellow := Color(1.0, 0.85, 0.2)
			MU.vtx_uv(st, center, Vector3.UP, yellow, Vector2(0.0, 1.0))
			MU.vtx_uv(st, p0, Vector3.UP, Color.WHITE, Vector2(1.0, 1.0))
			MU.vtx_uv(st, p1, Vector3.UP, Color.WHITE, Vector2(1.0, 1.0))
			MU.vtx_uv(st, center, Vector3.UP, yellow, Vector2(0.0, 1.0))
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
	var fronds := 9
	for i in fronds:
		var a := TAU * i / fronds + rng.randf_range(-0.2, 0.2)
		MU.add_frond(st, a, rng.randf_range(0.7, 1.05), rng.randf_range(0.35, 0.6), 0.14,
			Color(0.08, 0.19, 0.06), Color(0.32, 0.5, 0.15))
	return _finish(key, st)
