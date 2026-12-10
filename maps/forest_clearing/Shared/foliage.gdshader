// Shared opaque material for trees, bushes, rocks, logs and mushrooms.
// Colour comes from vertex colours (no textures -> no atlas needed, 1 material).
// COLOR.a = wind weight (0 = rigid, 1 = leaves).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float wind_strength = 0.07;
uniform float wind_speed = 1.1;
uniform vec2 wind_direction = vec2(1.0, 0.35);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;
uniform float specular_value : hint_range(0.0, 1.0) = 0.25;
uniform vec3 backlight_color : source_color = vec3(0.32, 0.38, 0.1);
uniform float tint_variation : hint_range(0.0, 0.5) = 0.14;
uniform float saturation : hint_range(0.0, 2.0) = 1.08;

varying float v_leaf;
varying float v_tint;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_leaf = COLOR.a;
	// Per-tree tint: use a coarse cell of the world position so a merged chunk
	// still gets per-tree variation.
	v_tint = hash12(floor(world.xz * 0.25));
	float phase = dot(world.xz, vec2(0.11, 0.07));
	float t = TIME * wind_speed + phase;
	float sway = (sin(t) * 0.65 + sin(t * 2.3 + world.y * 0.4) * 0.25) * wind_strength * COLOR.a;
	vec2 wd = normalize(wind_direction);
	vec3 local_dir = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(wd.x, 0.0, wd.y));
	VERTEX += local_dir * sway + vec3(0.0, sin(t * 1.7) * sway * 0.2, 0.0);
}

void fragment() {
	vec3 col = COLOR.rgb * (1.0 + (v_tint - 0.5) * tint_variation * (0.4 + v_leaf));
	float grey = dot(col, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(vec3(grey), col, saturation);
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value * (1.0 - v_leaf * 0.6);
	BACKLIGHT = backlight_color * v_leaf;
}
