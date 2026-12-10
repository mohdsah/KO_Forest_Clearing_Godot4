// Cheap fake god rays: a few additive crossed planes aligned to the sun.
// Used instead of volumetric fog on Mobile / Compatibility renderers.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 shaft_color : source_color = vec4(1.0, 0.84, 0.55, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.16;
uniform float near_fade_start = 2.0;
uniform float near_fade_end = 9.0;

void fragment() {
	float edge = sin(UV.x * PI);
	float along = smoothstep(0.0, 0.2, UV.y) * (1.0 - smoothstep(0.5, 1.0, UV.y));
	float near_fade = smoothstep(near_fade_start, near_fade_end, length(VERTEX));
	float flicker = 0.8 + 0.2 * sin(TIME * 0.35 + COLOR.r * 31.0 + UV.y * 2.0);
	ALBEDO = shaft_color.rgb;
	ALPHA = intensity * edge * edge * along * near_fade * flicker;
}
