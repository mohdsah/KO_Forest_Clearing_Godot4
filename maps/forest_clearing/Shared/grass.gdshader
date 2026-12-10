// Opaque, double-sided grass / flowers / ferns for MultiMeshInstance3D.
// No alpha testing or blending: blades are real geometry, which is much
// cheaper on mobile tile-based GPUs than alpha-scissor cards.
//   UV.x            : 1 = petal (coloured by INSTANCE_CUSTOM.rgb)
//   UV.y            : 0 at the root .. 1 at the tip (wind + fake AO)
//   INSTANCE_CUSTOM (V2):
//     flowers (a >= 0.5): rgb = petal colour
//     grass/ferns (a < 0.5): r = dryness 0..1, g = brightness (incl. canopy AO)
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_disabled;

uniform float wind_strength = 0.22;
uniform float wind_speed = 1.6;
uniform vec2 wind_direction = vec2(1.0, 0.35);
uniform float gust_scale = 0.06;
uniform float normal_flatten : hint_range(0.0, 1.0) = 0.7;
uniform float root_darkness : hint_range(0.0, 1.0) = 0.5;
uniform vec3 backlight_color : source_color = vec3(0.24, 0.3, 0.06);
uniform vec3 dry_color : source_color = vec3(0.66, 0.6, 0.28);

varying float v_height;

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
	if (INSTANCE_CUSTOM.a >= 0.5) {
		COLOR.rgb = mix(COLOR.rgb, INSTANCE_CUSTOM.rgb, UV.x);
	} else {
		vec3 dry = dry_color * (0.45 + 0.55 * UV.y);
		COLOR.rgb = mix(COLOR.rgb, dry, INSTANCE_CUSTOM.r * 0.85) * (0.55 + 0.6 * INSTANCE_CUSTOM.g);
	}
	v_height = UV.y;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 wd = normalize(wind_direction);
	float gust = vnoise(world.xz * gust_scale - wd * TIME * wind_speed * 0.5);
	float wave = sin(TIME * wind_speed * 2.0 + dot(world.xz, vec2(0.7, 0.4))) * 0.3;
	float sway = (wave + gust) * wind_strength * UV.y * UV.y;
	vec3 local_dir = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(wd.x, 0.0, wd.y));
	VERTEX += local_dir * sway;
	VERTEX.y -= sway * sway * 0.3;
	// Soft, painterly lighting: bend normals towards the sky.
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), normal_flatten));
}

void fragment() {
	// V3 fix: double-sided blades - back faces get a flipped (downward) normal
	// and rendered almost black. Light both sides like the front face.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = COLOR.rgb * mix(1.0 - root_darkness, 1.0, v_height);
	ROUGHNESS = 0.85;
	BACKLIGHT = backlight_color * v_height;
}
