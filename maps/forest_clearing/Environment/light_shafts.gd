@tool
extends MeshInstance3D
## Builds all light shafts into ONE mesh (1 draw call). Shafts start in the
## sunlit side of the clearing and rise towards the sun through the canopy.

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const Config = preload("res://maps/forest_clearing/Shared/forest_config.gd")

@export var shaft_count := 7
@export var shaft_length := 22.0


func build(cfg: Config, to_sun: Vector3) -> void:
	if not cfg.light_shafts:
		mesh = null
		visible = false
		return
	visible = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := cfg.make_rng("shafts")
	var horiz := Vector3(to_sun.x, 0, to_sun.z).normalized()
	var base_angle := atan2(horiz.z, horiz.x)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in shaft_count:
		var a := base_angle + rng.randf_range(-0.9, 0.9)
		var r := rng.randf_range(15.0, 26.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var ground := Vector3(x, Layout.sample_height(x, z) - 0.5, z)
		var width := rng.randf_range(1.6, 3.6)
		var length := shaft_length * rng.randf_range(0.8, 1.2)
		var w1 := to_sun.cross(Vector3.UP).normalized() * width
		var w2 := to_sun.cross(w1).normalized() * width
		var id := Color(rng.randf(), 0, 0, 1)
		for wv in [w1, w2]:
			var w: Vector3 = wv
			var p0 := ground - w * 0.5
			var p1 := ground + w * 0.5
			var p2 := p1 + to_sun * length
			var p3 := p0 + to_sun * length
			for v in [[p0, Vector2(0, 0)], [p1, Vector2(1, 0)], [p2, Vector2(1, 1)], [p0, Vector2(0, 0)], [p2, Vector2(1, 1)], [p3, Vector2(0, 1)]]:
				st.set_color(id)
				st.set_uv(v[1])
				st.add_vertex(v[0])
	mesh = st.commit()
