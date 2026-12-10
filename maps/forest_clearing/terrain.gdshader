// V2 painterly ground. Vertex colour mask from MapLayout.ground_mask():
//   R = worn dirt (trails, arena centre)   G = meadow   B = forest floor
//   A = baked canopy ambient occlusion (1 = open sky)
// Detail texture (tileable, generated): R colour blotches, G pebbles,
// B leaf litter, A fine grain. Sampled at two scales to hide tiling.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D ground_detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 grass_light : source_color = vec3(0.37, 0.48, 0.15);
uniform vec3 grass_dark : source_color = vec3(0.18, 0.29, 0.08);
uniform vec3 grass_dry : source_color = vec3(0.5, 0.47, 0.22);
uniform vec3 forest_floor : source_color = vec3(0.22, 0.17, 0.1);
uniform vec3 moss_color : source_color = vec3(0.16, 0.26, 0.08);
uniform vec3 litter_color : source_color = vec3(0.45, 0.28, 0.12);
uniform vec3 dirt_color : source_color = vec3(0.47, 0.36, 0.23);
uniform vec3 dirt_dark : source_color = vec3(0.29, 0.21, 0.13);
uniform vec3 pebble_color : source_color = vec3(0.6, 0.57, 0.52);
uniform vec3 rock_color : source_color = vec3(0.4, 0.38, 0.34);
uniform float detail_scale = 0.22;
uniform float macro_scale = 0.045;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.85;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.8;

varying vec3 v_world;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	// Rotated second sample breaks up visible repetition.
	vec2 p2 = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * p;
	vec4 d1 = texture(ground_detail, p * detail_scale);
	vec4 d2 = texture(ground_detail, p2 * macro_scale);
	float n1 = vnoise(p * 0.07);
	float blotch = d2.r * 0.6 + n1 * 0.4;

	vec3 grass = mix(grass_dark, grass_light, smoothstep(0.25, 0.8, blotch * 0.7 + d1.r * 0.3));
	grass = mix(grass, grass_dry, smoothstep(0.62, 0.85, d2.r) * 0.55);
	vec3 floor_col = mix(forest_floor, moss_color, smoothstep(0.4, 0.75, d2.r));
	floor_col = mix(floor_col, litter_color * (0.7 + 0.5 * d1.a), d1.b * 0.7 * detail_strength);
	vec3 col = mix(grass, floor_col, COLOR.b);

	float dirt_mask = smoothstep(0.25, 0.75, COLOR.r + (d2.r - 0.5) * 0.45 + (d1.a - 0.5) * 0.25);
	vec3 dirt = mix(dirt_dark, dirt_color, d1.r * 0.7 + d1.a * 0.3);
	dirt = mix(dirt, pebble_color * (0.75 + 0.4 * d1.a), d1.g * detail_strength);
	// Trail edges: darker trampled border between grass and dirt.
	float edge = dirt_mask * (1.0 - dirt_mask) * 4.0;
	col = mix(col, dirt, dirt_mask);
	col *= 1.0 - edge * 0.18;

	vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float slope = 1.0 - world_normal.y;
	col = mix(col, rock_color * (0.75 + 0.4 * d1.a), smoothstep(0.3, 0.5, slope));
	col *= mix(1.0, 0.85 + 0.3 * d1.a, detail_strength);

	float ao = mix(1.0, COLOR.a, ao_strength);
	ALBEDO = col * (0.55 + 0.45 * ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
}
