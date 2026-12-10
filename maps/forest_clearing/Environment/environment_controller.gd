@tool
extends Node3D
## Sun, sky, fog, post-processing and ambient particles, scaled per quality.
##   LOW    : orthogonal shadows 35 m, no glow, no shafts, few particles
##   MEDIUM : 2-split shadows 55 m, glow, fake light shafts
##   HIGH   : 4-split shadows 80 m, SSAO + volumetric fog god rays (Forward+)
## V2: render-resolution scale per quality, softer sun on HIGH, texture detail
## toggle on the shared foliage material, ambient/fog tuned per quality. Baked
## vertex AO (canopy shade on the ground, dark canopy cores) provides ambient
## occlusion on LOW/MED where SSAO is unavailable.

const Config = preload("res://maps/forest_clearing/Shared/forest_config.gd")
const FOLIAGE = preload("res://maps/forest_clearing/Shared/foliage_material.tres")
const FOLIAGE_SHADER = preload("res://maps/forest_clearing/Shared/foliage.gdshader")
const FOLIAGE_FADE_SHADER = preload("res://maps/forest_clearing/Shared/foliage_fade.gdshader")

@export_range(5.0, 85.0) var sun_elevation := 38.0:
	set(v):
		sun_elevation = v
		_apply_sun()
@export_range(0.0, 360.0) var sun_azimuth := 215.0:
	set(v):
		sun_azimuth = v
		_apply_sun()


func _ready() -> void:
	_apply_sun()


## Unit vector pointing from the ground towards the sun.
func get_sun_direction() -> Vector3:
	var el := deg_to_rad(sun_elevation)
	var az := deg_to_rad(sun_azimuth)
	return Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az)).normalized()


func _apply_sun() -> void:
	var sun := get_node_or_null(^"Sun") as DirectionalLight3D
	if sun == null:
		return
	# A DirectionalLight3D shines along its -Z axis.
	sun.transform = Transform3D(Basis.looking_at(-get_sun_direction(), Vector3.UP), Vector3(0, 40, 0))


func apply_quality(cfg: Config) -> void:
	_apply_sun()
	var sun := $Sun as DirectionalLight3D
	sun.directional_shadow_mode = cfg.shadow_mode
	sun.directional_shadow_max_distance = cfg.shadow_distance
	sun.shadow_blur = 1.0 if cfg.quality == Config.Quality.LOW else 1.5
	$LightShafts.build(cfg, get_sun_direction())
	if Engine.is_editor_hint():
		return   # don't write runtime quality into the saved scene resources
	RenderingServer.directional_shadow_atlas_set_size(cfg.shadow_atlas, true)
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = cfg.render_scale
	# V3: MED/HIGH fade foliage that blocks the camera (dither); LOW keeps the
	# discard-free shader for early-z on weak GPUs.
	var foliage_mat: ShaderMaterial = FOLIAGE
	foliage_mat.shader = FOLIAGE_FADE_SHADER if cfg.quality != Config.Quality.LOW else FOLIAGE_SHADER
	FOLIAGE.set_shader_parameter(&"detail_strength", cfg.surface_detail)
	sun.light_angular_distance = 0.6 if cfg.quality == Config.Quality.HIGH else 0.0
	var env := ($WorldEnvironment as WorldEnvironment).environment
	env.ssao_enabled = cfg.ssao
	env.glow_enabled = cfg.glow
	env.volumetric_fog_enabled = cfg.volumetric_fog
	env.sdfgi_enabled = false
	env.ssil_enabled = false
	env.ssr_enabled = false
	# Without SSAO the ambient term is lowered a bit so baked AO reads stronger.
	env.ambient_light_energy = 0.9 if cfg.ssao else 0.8
	env.fog_density = 0.0075 if cfg.quality == Config.Quality.LOW else 0.0065
	sun.light_volumetric_fog_energy = 1.0 if cfg.volumetric_fog else 0.0
	var leaves := $FallingLeaves as GPUParticles3D
	var pollen := $Pollen as GPUParticles3D
	leaves.amount = cfg.leaf_particles
	pollen.amount = cfg.pollen_particles
	for p in [leaves, pollen]:
		var mat := (p as GPUParticles3D).process_material as ParticleProcessMaterial
		if mat != null:
			mat.turbulence_enabled = cfg.particle_turbulence
