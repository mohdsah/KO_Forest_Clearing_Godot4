// Procedural painterly ground. Vertex colour mask from MapLayout.ground_mask():
//   R = worn dirt (trails, arena centre)   G = meadow   B = forest floor
// Steep slopes blend to rock. No textures are sampled at all.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 grass_light : source_color = vec3(0.36, 0.47, 0.15);
uniform vec3 grass_dark : source_color = vec3(0.19, 0.3, 0.09);
uniform vec3 forest_floor : source_color = vec3(0.22, 0.18, 0.1);
uniform vec3 moss_color : source_color = vec3(0.17, 0.27, 0.08);
uniform vec3 dirt_color : source_color = vec3(0.45, 0.35, 0.22);
uniform vec3 dirt_dark : source_color = vec3(0.3, 0.22, 0.14);
uniform vec3 rock_color : source_color = vec3(0.4, 0.38, 0.34);
uniform float detail_strength : hint_range(0.0, 0.5) = 0.18;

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
	float n1 = vnoise(p * 0.07);
	float n2 = vnoise(p * 0.55);
	float n3 = vnoise(p * 2.6);
	vec3 grass = mix(grass_dark, grass_light, smoothstep(0.2, 0.85, n1 * 0.65 + n2 * 0.35));
	vec3 floor_col = mix(forest_floor, moss_color, smoothstep(0.35, 0.75, n2));
	vec3 col = mix(grass, floor_col, COLOR.b);
	float dirt_mask = smoothstep(0.25, 0.75, COLOR.r + (n2 - 0.5) * 0.5 + (n3 - 0.5) * 0.25);
	col = mix(col, mix(dirt_dark, dirt_color, n3), dirt_mask);
	vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float slope = 1.0 - world_normal.y;
	col = mix(col, rock_color * (0.8 + 0.4 * n3), smoothstep(0.3, 0.5, slope));
	col *= 1.0 - detail_strength * 0.5 + detail_strength * n3;
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
