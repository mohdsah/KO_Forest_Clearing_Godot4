// V3 camera-fade variant of the shared opaque material for trees, bushes, rocks, logs, stumps and props.
// Colour comes from vertex colours; COLOR.a = wind weight (0 rigid .. 1 leaves).
// UV.x = surface id (0 leaf, 1 bark, 2 stone, 3 cut wood) -> triplanar detail
// from one tileable texture (R bark streaks, G stone, B moss, A grain).
// detail_strength = 0 skips every texture fetch (LOW quality).
shader_type spatial;
#define CAMERA_FADE
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://maps/forest_clearing/Shared/foliage_common.gdshaderinc"
