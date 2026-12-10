@tool
class_name ForestConfig
extends RefCounted
## Quality preset + seed shared by every generator.
##
## Rule: anything with COLLISION (trees inside the playable area, rocks, logs)
## is placed independently of quality, so a LOW Android client and a HIGH PC
## client collide with exactly the same world. Quality only changes visuals.

enum Quality { LOW, MEDIUM, HIGH }
const AUTO := -1

var quality: int = Quality.MEDIUM
var map_seed := 1
var density := 1.0
## Tree-free circles: Vector3(x, z, radius). Filled from spawn zones, rocks, hero props.
var exclusions: Array[Vector3] = []

# terrain
var terrain_segments := 160
var terrain_shadows := false
# trees: LOD0 (full) -> LOD1 (mid) -> LOD2 (impostor-like) -> culled
var backdrop_density := 0.8
var tree_lod_distance := 30.0          # LOD0 -> LOD1
var tree_lod2_distance := 70.0         # LOD1 -> LOD2
var tree_max_distance := 140.0
## Triplanar bark/stone/leaf texture detail on trees, rocks and props (0..1).
var surface_detail := 1.0
# grass / vegetation
var grass_density := 3.0           # clumps per m2
var grass_distance := 30.0
var grass_blades := 5
var vegetation_distance := 45.0
var bush_variants := 2
var fern_density := 1.0
var mushrooms := true
var vegetation_shadows := false
# lighting / fx
var shadow_mode: int = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
var shadow_distance := 55.0
var shadow_atlas := 4096
var ssao := false
var glow := true
var volumetric_fog := false
var light_shafts := true
var leaf_particles := 70
var pollen_particles := 60
var particle_turbulence := true
var view_distance := 150.0
## 3D render resolution scale (big win on phones). 1.0 = native.
var render_scale := 0.9
var campfire_light := true
var label_distance := 28.0


static func create(requested_quality: int = AUTO, density_mult := 1.0, seed_value := 1) -> ForestConfig:
	var c := ForestConfig.new()
	c.quality = detect_quality() if requested_quality == AUTO else requested_quality
	c.map_seed = seed_value
	c.density = clampf(density_mult, 0.05, 3.0)
	match c.quality:
		Quality.LOW:
			c.terrain_segments = 100
			c.backdrop_density = 0.5
			c.tree_lod_distance = 20.0
			c.tree_lod2_distance = 50.0
			c.tree_max_distance = 110.0
			c.surface_detail = 0.0
			c.render_scale = 0.75
			c.campfire_light = false
			c.label_distance = 22.0
			c.grass_density = 1.2
			c.grass_distance = 22.0
			c.grass_blades = 3
			c.vegetation_distance = 35.0
			c.bush_variants = 1
			c.fern_density = 0.5
			c.mushrooms = false
			c.shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			c.shadow_distance = 35.0
			c.shadow_atlas = 2048
			c.glow = false
			c.light_shafts = false
			c.leaf_particles = 30
			c.pollen_particles = 24
			c.particle_turbulence = false
			c.view_distance = 120.0
		Quality.MEDIUM:
			pass   # defaults above
		Quality.HIGH:
			c.terrain_segments = 200
			c.terrain_shadows = true
			c.backdrop_density = 1.0
			c.tree_lod_distance = 42.0
			c.tree_lod2_distance = 90.0
			c.tree_max_distance = 170.0
			c.render_scale = 1.0
			c.label_distance = 35.0
			c.grass_density = 6.0
			c.grass_distance = 42.0
			c.grass_blades = 7
			c.vegetation_distance = 60.0
			c.vegetation_shadows = true
			c.shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			c.shadow_distance = 80.0
			c.ssao = true
			c.volumetric_fog = true
			c.leaf_particles = 140
			c.pollen_particles = 120
			c.view_distance = 180.0
	# Effects that only exist in the Forward+ renderer.
	if not is_forward_plus():
		c.ssao = false
		c.volumetric_fog = false
	c.grass_density *= c.density
	c.fern_density *= c.density
	return c


## Renderer actually in use (command-line / feature overrides included).
static func current_rendering_method() -> String:
	if RenderingServer.has_method(&"get_current_rendering_method"):
		var m := str(RenderingServer.call(&"get_current_rendering_method"))
		if m != "":
			return m
	return str(ProjectSettings.get_setting_with_override("rendering/renderer/rendering_method"))


static func detect_quality() -> int:
	if OS.has_feature("mobile") or OS.has_feature("web"):
		return Quality.LOW
	var method := current_rendering_method()
	if method == "gl_compatibility":
		return Quality.LOW
	if method == "mobile":
		return Quality.MEDIUM
	return Quality.HIGH


static func is_forward_plus() -> bool:
	if OS.has_feature("mobile"):
		return false
	return current_rendering_method() == "forward_plus"


static func quality_name(q: int) -> String:
	return ["LOW", "MEDIUM", "HIGH"][clampi(q, 0, 2)]


## Deterministic RNG per subsystem (same seed -> same world on every peer).
func make_rng(tag: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s" % [map_seed, tag])
	return rng


func add_exclusion(x: float, z: float, radius: float) -> void:
	exclusions.append(Vector3(x, z, radius))


func is_blocked(x: float, z: float, margin := 0.0) -> bool:
	for ev in exclusions:
		var e: Vector3 = ev
		var dx := x - e.x
		var dz := z - e.y
		var rr := e.z + margin
		if dx * dx + dz * dz < rr * rr:
			return true
	return false
