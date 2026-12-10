// Shared body of foliage.gdshader / foliage_fade.gdshader (V3).
uniform sampler2D surface_detail : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float detail_strength : hint_range(0.0, 1.0) = 1.0;
uniform vec3 moss_color : source_color = vec3(0.24, 0.35, 0.11);
uniform float wind_strength = 0.07;
uniform float wind_speed = 1.1;
uniform vec2 wind_direction = vec2(1.0, 0.35);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;
uniform float specular_value : hint_range(0.0, 1.0) = 0.25;
uniform vec3 backlight_color : source_color = vec3(0.34, 0.4, 0.1);
uniform float tint_variation : hint_range(0.0, 0.5) = 0.14;
uniform float saturation : hint_range(0.0, 2.0) = 1.08;
uniform float camera_fade_start = 1.2;
uniform float camera_fade_end = 4.0;

varying float v_leaf;
varying float v_tint;
varying float v_mat;
varying vec3 v_world;
varying vec3 v_wnormal;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_leaf = COLOR.a;
	v_mat = UV.x;
	v_tint = hash12(floor(world.xz * 0.25));
	float phase = dot(world.xz, vec2(0.11, 0.07));
	float t = TIME * wind_speed + phase;
	float sway = (sin(t) * 0.65 + sin(t * 2.3 + world.y * 0.4) * 0.25) * wind_strength * COLOR.a;
	vec2 wd = normalize(wind_direction);
	vec3 local_dir = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(wd.x, 0.0, wd.y));
	VERTEX += local_dir * sway + vec3(0.0, sin(t * 1.7) * sway * 0.2, 0.0);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
#ifdef CAMERA_FADE
	// V3: dithered fade of foliage right in front of the camera (camera
	// inside a canopy). Only in the *_fade variant: `discard` costs early-z
	// on mobile GPUs, so LOW quality uses the plain shader.
	float cam_d = length(VERTEX);
	if (cam_d < camera_fade_end) {
		float f = clamp((cam_d - camera_fade_start) / (camera_fade_end - camera_fade_start), 0.0, 1.0);
		float dither = fract(dot(floor(FRAGCOORD.xy), vec2(0.5, 0.25)) + 0.125 * mod(floor(FRAGCOORD.y), 2.0));
		if (f < 0.999 && dither > f) {
			discard;
		}
	}
#endif
	vec3 col = COLOR.rgb * (1.0 + (v_tint - 0.5) * tint_variation * (0.4 + v_leaf));
	if (detail_strength > 0.0) {
		if (v_mat > 0.5) {
			vec3 w = pow(abs(v_wnormal), vec3(4.0));
			w /= (w.x + w.y + w.z);
			vec4 t = texture(surface_detail, v_world.zy * 0.55) * w.x
				+ texture(surface_detail, v_world.xz * 0.4) * w.y
				+ texture(surface_detail, v_world.xy * 0.55) * w.z;
			if (v_mat < 1.5) {
				col *= mix(1.0, 0.5 + 0.75 * t.r, detail_strength);           // bark
			} else if (v_mat < 2.5) {
				col *= mix(1.0, 0.55 + 0.65 * t.g, detail_strength);          // stone
				float moss = t.b * smoothstep(0.3, 0.8, v_wnormal.y);
				col = mix(col, moss_color * (0.7 + 0.5 * t.a), moss * 0.75 * detail_strength);
			} else {
				col *= mix(1.0, 0.75 + 0.4 * t.a, detail_strength);           // cut wood
			}
		} else {
			// Leaf clumps: break up smooth blobs into painterly patches.
			float leaf = texture(surface_detail, v_world.xz * 0.35 + vec2(v_world.y * 0.25)).g;
			col *= mix(1.0, 0.78 + 0.42 * leaf, detail_strength * 0.8);
		}
	}
	float grey = dot(col, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(vec3(grey), col, saturation);
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value * (1.0 - v_leaf * 0.6) * (v_mat > 1.5 && v_mat < 2.5 ? 1.3 : 1.0);
	BACKLIGHT = backlight_color * v_leaf;
}
