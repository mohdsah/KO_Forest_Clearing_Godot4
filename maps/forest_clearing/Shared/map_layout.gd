@tool
class_name MapLayout
extends RefCounted
## Deterministic description of the Forest Clearing map.
##
## Every generator (terrain, trees, grass, rocks, navigation) and every gameplay
## system samples THIS file, so server and clients agree on the same world
## without sending geometry over the network.
##
## Coordinate convention: x = r * cos(angle), z = r * sin(angle), origin = arena centre.

const NAV_GROUP := &"forest_nav_source"

const MAP_SIZE := 200.0
const HALF_SIZE := 100.0
const GRID_RES := 201                 # 1 m height samples (matches HeightMapShape3D)

const CLEARING_RADIUS := 25.0         # flat combat arena -> 50 m diameter
const FOREST_INNER := 30.0            # first tree line
const PLAYABLE_RADIUS := 76.0         # invisible boundary wall
const FOREST_OUTER := 96.0            # backdrop trees (visual only)
const PATH_WIDTH := 4.0
const PATH_ANGLES: Array[float] = [0.35, 1.92, 3.49, 5.06]

## Rock formations: [angle, distance, size]. Two small ones sit inside the arena
## as light tactical cover; the rest frame the monster spawn areas.
const ROCK_FORMATIONS := [
	[0.95, 33.5, 1.2], [1.40, 38.0, 1.0], [2.45, 34.0, 1.4], [3.05, 40.0, 0.9],
	[4.00, 33.0, 1.1], [4.60, 41.0, 1.3], [5.60, 34.0, 1.0], [6.10, 56.0, 0.9],
	[2.60, 21.0, 0.65], [5.55, 20.0, 0.6],
]

## V2 exploration network: a winding ring trail links the four radial trails
## and every spawn camp; short spur trails lead to points of interest.
const RING_RADIUS := 48.0
const RING_WIDTH_SCALE := 0.8          # ring trail is a bit narrower
## Points of interest: [id, angle, distance, clear radius]
const POIS := [
	["ruins", 5.45, 56.0, 7.5],
	["camp", 2.20, 58.0, 6.5],
	# V6: Greenleaf Village (west forest, between the Bandicoot burrow and the
	# west trail; reached by its own spur trail from the ring trail).
	["village", 3.10, 57.0, 15.0],
]
## V6: the village floor is levelled inside this radius (blends out to +5 m).
const VILLAGE_FLAT_RADIUS := 13.5

static var _ao_grid := PackedFloat32Array()

static var _macro: FastNoiseLite
static var _micro: FastNoiseLite
static var _patch: FastNoiseLite
static var _grid := PackedFloat32Array()


# --------------------------------------------------------------------- noise
static func _get_macro() -> FastNoiseLite:
	if _macro == null:
		_macro = FastNoiseLite.new()
		_macro.seed = 1337
		_macro.frequency = 0.018
		_macro.fractal_octaves = 3
	return _macro


static func _get_micro() -> FastNoiseLite:
	if _micro == null:
		_micro = FastNoiseLite.new()
		_micro.seed = 4242
		_micro.frequency = 0.15
		_micro.fractal_octaves = 2
	return _micro


static func _get_patch() -> FastNoiseLite:
	if _patch == null:
		_patch = FastNoiseLite.new()
		_patch.seed = 909
		_patch.frequency = 0.045
		_patch.fractal_octaves = 2
	return _patch


# ------------------------------------------------------------------- terrain
## Analytic height. Use sample_height() at runtime: it is cached and matches collision.
static func height(x: float, z: float) -> float:
	var h := _raw_height(x, z)
	# V6: level the village floor (local change only; the rest of the map and
	# every spawn area keep their V2 terrain).
	var vc := _village_center_xz()
	var dv := Vector2(x, z).distance_to(vc)
	if dv < VILLAGE_FLAT_RADIUS + 5.0:
		var w := 1.0 - smoothstep(VILLAGE_FLAT_RADIUS, VILLAGE_FLAT_RADIUS + 5.0, dv)
		h = lerpf(h, _raw_height(vc.x, vc.y) + _get_micro().get_noise_2d(x, z) * 0.04, w)
	return h


static func _village_center_xz() -> Vector2:
	var p: Array = POIS[2]
	return Vector2(cos(p[1]), sin(p[1])) * float(p[2])


static func _raw_height(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	var n := _get_macro().get_noise_2d(x, z)
	var d := _get_micro().get_noise_2d(x, z)
	var edge := smoothstep(CLEARING_RADIUS + 2.0, PLAYABLE_RADIUS + 6.0, r)
	var h := d * 0.12                                     # micro undulation everywhere
	h += edge * (1.4 + n * 2.4)                           # rolling forest floor
	h += smoothstep(PLAYABLE_RADIUS - 4.0, FOREST_OUTER, r) * 9.0   # rim hills = natural boundary
	var p := path_weight(x, z)
	h = lerpf(h, h * 0.6 + d * 0.05, p * 0.8)             # trails sit slightly sunken
	return h


static func _ensure_grid() -> void:
	if _grid.size() == GRID_RES * GRID_RES:
		return
	_grid.resize(GRID_RES * GRID_RES)
	for iz in GRID_RES:
		for ix in GRID_RES:
			_grid[iz * GRID_RES + ix] = height(-HALF_SIZE + ix, -HALF_SIZE + iz)


## 1 m height grid, row-major (index = z * GRID_RES + x). Same data as the collision shape.
static func get_height_grid() -> PackedFloat32Array:
	_ensure_grid()
	return _grid


## Fast bilinear ground height; matches the physics heightmap.
static func sample_height(x: float, z: float) -> float:
	_ensure_grid()
	var fx := clampf(x + HALF_SIZE, 0.0, GRID_RES - 1.001)
	var fz := clampf(z + HALF_SIZE, 0.0, GRID_RES - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * GRID_RES + ix
	var a := lerpf(_grid[i], _grid[i + 1], tx)
	var b := lerpf(_grid[i + GRID_RES], _grid[i + GRID_RES + 1], tx)
	return lerpf(a, b, tz)


static func sample_normal(x: float, z: float) -> Vector3:
	var e := 0.75
	return Vector3(sample_height(x - e, z) - sample_height(x + e, z), 2.0 * e,
		sample_height(x, z - e) - sample_height(x, z + e)).normalized()


# --------------------------------------------------------------------- paths
static func path_angle(index: int, r: float) -> float:
	var base: float = PATH_ANGLES[index]
	return base + 0.22 * sin(r * 0.075 + base * 3.0)


static func ring_radius(theta: float) -> float:
	return RING_RADIUS + 2.5 * sin(theta * 3.0 + 0.7)


static func poi_position(index: int) -> Vector3:
	var p: Array = POIS[index]
	var a: float = p[1]
	var d: float = p[2]
	var x := cos(a) * d
	var z := sin(a) * d
	return Vector3(x, sample_height(x, z), z)


static func poi_radius(index: int) -> float:
	return POIS[index][3]


static func poi_index(id: String) -> int:
	for i in POIS.size():
		if POIS[i][0] == id:
			return i
	return -1


## Spur trail: from the ring trail to the edge of the POI glade.
static func _spur_segment(index: int) -> PackedVector2Array:
	var p: Array = POIS[index]
	var a: float = p[1]
	var d: float = p[2]
	var rr := ring_radius(a)
	return PackedVector2Array([Vector2(cos(a), sin(a)) * rr, Vector2(cos(a), sin(a)) * (d - 2.0)])


static func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Lateral distance (m) to the nearest forest trail (radial, ring or spur).
## INF inside the arena.
static func path_distance(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	if r < CLEARING_RADIUS - 4.0:
		return INF
	var theta := atan2(z, x)
	var best := INF
	for i in PATH_ANGLES.size():
		var d := wrapf(theta - path_angle(i, r), -PI, PI)
		best = minf(best, absf(d) * r)
	if r > CLEARING_RADIUS + 6.0 and r < PLAYABLE_RADIUS:
		best = minf(best, absf(r - ring_radius(theta)) / RING_WIDTH_SCALE)
		var p := Vector2(x, z)
		for i in POIS.size():
			var seg := _spur_segment(i)
			best = minf(best, _segment_distance(p, seg[0], seg[1]) / RING_WIDTH_SCALE)
	return best


## Where the ring trail crosses radial trail `index` (for signposts).
static func junction_point(index: int) -> Vector3:
	var r := RING_RADIUS
	for _i in 6:
		r = ring_radius(path_angle(index, r))
	return path_point(index, r)


# ---------------------------------------------------------------- baked AO
## Ground ambient occlusion grid (same layout as the height grid), written by
## the tree/rock generators: 1 = open sky, lower = under canopy.
static func set_ao_grid(grid: PackedFloat32Array) -> void:
	_ao_grid = grid


static func sample_ao(x: float, z: float) -> float:
	if _ao_grid.size() != GRID_RES * GRID_RES:
		return 1.0
	var ix := clampi(int(round(x + HALF_SIZE)), 0, GRID_RES - 1)
	var iz := clampi(int(round(z + HALF_SIZE)), 0, GRID_RES - 1)
	return _ao_grid[iz * GRID_RES + ix]


## 0..1 dry/golden grass patches (V2 grass variation).
static func dryness(x: float, z: float) -> float:
	var n := _get_patch().get_noise_2d(x * 0.6 + 40.0, z * 0.6 - 25.0)
	var d := smoothstep(0.15, 0.55, n)
	var pd := path_distance(x, z)
	if pd < PATH_WIDTH * 1.2:
		d = maxf(d, 0.5 * (1.0 - pd / (PATH_WIDTH * 1.2)))
	return d


## 0..1 worn-dirt weight (trails + trampled arena centre).
static func path_weight(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	var w := 1.0 - smoothstep(PATH_WIDTH * 0.35, PATH_WIDTH * 0.7, path_distance(x, z))
	w *= smoothstep(CLEARING_RADIUS - 6.0, CLEARING_RADIUS + 2.0, r)
	w = maxf(w, (1.0 - smoothstep(2.0, 8.0, r)) * 0.55)
	return w


## Point on trail `index` at distance r from the centre.
static func path_point(index: int, r: float) -> Vector3:
	var a := path_angle(index, r)
	var x := cos(a) * r
	var z := sin(a) * r
	return Vector3(x, sample_height(x, z), z)


# ---------------------------------------------------------------- vegetation
## Vertex colour mask for the terrain shader: R = dirt, G = meadow, B = forest floor.
static func ground_mask(x: float, z: float) -> Color:
	var r := sqrt(x * x + z * z)
	var forest := smoothstep(CLEARING_RADIUS + 1.0, FOREST_INNER + 4.0, r)
	return Color(path_weight(x, z), 1.0 - forest, forest, 1.0)


## Probability (0..1) that a tree candidate survives.
static func tree_density(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	if r < FOREST_INNER + 4.0:
		return 0.5                                     # readable tree line around the arena
	var n := _get_patch().get_noise_2d(x * 2.1, z * 2.1)
	return clampf(0.8 + n * 0.35, 0.35, 0.95)          # small glades inside the forest


static func grass_density(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	var d := 1.0 - path_weight(x, z) * 0.9
	if r > FOREST_INNER:
		d *= lerpf(0.35, 0.05, smoothstep(FOREST_INNER, 55.0, r))
	return d


## Short grass in the combat centre (visibility), tall grass ring at the edge.
static func grass_height(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	if r > FOREST_INNER:
		return 0.45
	return lerpf(0.3, 0.85, smoothstep(13.0, CLEARING_RADIUS + 2.0, r))


static func rock_formations() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for i in ROCK_FORMATIONS.size():
		var f: Array = ROCK_FORMATIONS[i]
		var a: float = f[0]
		var dist: float = f[1]
		out.append(Vector4(cos(a) * dist, sin(a) * dist, f[2], 1000 + i * 97))
	return out


static func is_in_arena(pos: Vector3) -> bool:
	return Vector2(pos.x, pos.z).length() <= CLEARING_RADIUS
