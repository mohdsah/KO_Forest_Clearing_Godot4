// Skeleton-free creature / knight animation in ONE mesh (1 draw call each).
// Vertex data written by creature_mesh_builder.gd:
//   UV.x  limb group: 0 rigid, 1 swing +phase, 2 swing -phase,
//         3 weapon arm (walk swing + attack), 4/5 wings L/R, 6 sway (tail/cape/worm)
//   UV.y  metallic flag (0 cloth/fur .. 1 polished armour)
//   UV2   pivot: (y, z) for X-axis swings, (y, x) for wings
// Per-instance uniforms are set from creature_model.gd.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

instance uniform float walk_phase = 0.0;
instance uniform float walk_amount = 0.0;
instance uniform float attack_amount = 0.0;
instance uniform float flap_phase = 0.0;
instance uniform float hit_flash = 0.0;
instance uniform float swing_scale = 1.0;      // V3: bigger stride when running
instance uniform vec4 tint = vec4(1.0);

uniform float limb_swing = 0.65;
uniform vec3 flash_color : source_color = vec3(1.0, 0.35, 0.25);

vec3 rot_x(vec3 v, vec2 pivot, float a) {
	vec2 p = v.yz - pivot;
	float c = cos(a);
	float s = sin(a);
	return vec3(v.x, pivot.x + p.x * c - p.y * s, pivot.y + p.x * s + p.y * c);
}

vec3 rot_z(vec3 v, vec2 pivot_yx, float a) {
	vec2 p = vec2(v.x - pivot_yx.y, v.y - pivot_yx.x);
	float c = cos(a);
	float s = sin(a);
	return vec3(pivot_yx.y + p.x * c - p.y * s, pivot_yx.x + p.x * s + p.y * c, v.z);
}

void vertex() {
	float g = UV.x;
	float a = 0.0;
	if (g > 0.5 && g < 1.5) {
		a = sin(walk_phase) * limb_swing * swing_scale * walk_amount;
	} else if (g > 1.5 && g < 2.5) {
		a = -sin(walk_phase) * limb_swing * swing_scale * walk_amount;
	} else if (g > 2.5 && g < 3.5) {
		a = -sin(walk_phase) * limb_swing * swing_scale * 0.6 * walk_amount * (1.0 - attack_amount) + attack_amount * 1.9;
	}
	if (a != 0.0) {
		VERTEX = rot_x(VERTEX, UV2, a);
		NORMAL = rot_x(NORMAL, vec2(0.0), a);
	}
	if (g > 3.5 && g < 5.5) {
		float side = g < 4.5 ? 1.0 : -1.0;
		float w = (sin(flap_phase) * 0.75 + 0.1) * side;
		VERTEX = rot_z(VERTEX, UV2, w);
		NORMAL = rot_z(NORMAL, vec2(0.0), w);
	}
	if (g > 5.5 && g < 6.5) {
		VERTEX.x += sin(walk_phase * 0.5 + TIME * 2.5 + VERTEX.z * 4.0) * 0.06 * (0.35 + walk_amount);
	}
}

void fragment() {
	vec3 col = COLOR.rgb * tint.rgb;
	ALBEDO = mix(col, flash_color, hit_flash * 0.7);
	METALLIC = UV.y * 0.85;
	ROUGHNESS = mix(0.85, 0.32, UV.y);
	EMISSION = flash_color * hit_flash * 0.6;
}
