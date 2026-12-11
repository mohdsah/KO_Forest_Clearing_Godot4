@tool
extends Node3D
## V2 environmental details along the exploration network:
##   * "Old Shrine" ruins glade (broken pillars, walls, altar)
##   * Hunter camp (campfire with light + fire particles, tent, benches, crates)
##   * Signposts at every ring/radial trail junction and at the spur trails
##   * Tree stumps scattered through the forest
## Each group = ONE merged mesh (shared foliage material) + ONE StaticBody3D
## with primitive colliders. Layout is deterministic (quality-independent).

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const Config = preload("res://maps/forest_clearing/Shared/forest_config.gd")
const Factory = preload("res://maps/forest_clearing/Shared/forest_mesh_factory.gd")
const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")
const FOLIAGE = preload("res://maps/forest_clearing/Shared/foliage_material.tres")

const EXIT_NAMES := ["East Gate", "North Gate", "West Gate", "South Gate"]
const POI_LABELS := {"ruins": "Old Shrine", "camp": "Hunter Camp", "village": "Greenleaf Village"}
const STONE_TOP := Color(0.62, 0.6, 0.55)
const STONE_SIDE := Color(0.5, 0.48, 0.44)
const WOOD := Color(0.42, 0.3, 0.18)
const CLOTH := Color(0.5, 0.16, 0.12)

var _generated: Node3D
var _fire_light: OmniLight3D
var _flicker_t := 0.0


# ------------------------------------------------------------------ planning
## Deterministic stump layout; call after the other exclusions are collected.
static func plan_stumps(cfg: Config) -> Array:
	var rng := cfg.make_rng("stumps")
	var out: Array = []
	for i in 70:
		var a := rng.randf() * TAU
		var r := rng.randf_range(Layout.FOREST_INNER + 1.0, Layout.PLAYABLE_RADIUS - 3.0)
		var v := rng.randi_range(0, 2)
		var rot := rng.randf() * TAU
		var x := cos(a) * r
		var z := sin(a) * r
		if Layout.path_distance(x, z) < Layout.PATH_WIDTH * 0.5 + 1.0 or cfg.is_blocked(x, z, 1.0):
			continue
		out.append([x, z, v, rot])
		if out.size() >= 28:
			break
	return out


## [position, yaw, [text...]] for every signpost.
static func plan_signposts() -> Array:
	var out: Array = []
	for i in Layout.PATH_ANGLES.size():
		var j := Layout.junction_point(i)
		var a := atan2(j.z, j.x)
		var side := Vector3(-sin(a), 0, cos(a)) * 2.9
		out.append([j + side, a, ["Arena", EXIT_NAMES[i]]])
	for i in Layout.POIS.size():
		var pa: float = Layout.POIS[i][1]
		var rr := Layout.ring_radius(pa)
		var p := Vector3(cos(pa) * rr, 0, sin(pa) * rr) + Vector3(-sin(pa), 0, cos(pa)) * 2.6
		out.append([p, pa, [POI_LABELS.get(Layout.POIS[i][0], "?")]])
	return out


static func plan_exclusions(cfg: Config) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in Layout.POIS.size():
		var p := Layout.poi_position(i)
		out.append(Vector3(p.x, p.z, Layout.poi_radius(i)))
	for s in plan_signposts():
		var p: Vector3 = s[0]
		out.append(Vector3(p.x, p.z, 1.3))
	# Plan stumps ONCE (before their own exclusions exist) and remember them.
	var stumps := plan_stumps(cfg)
	cfg.set_meta(&"stumps", stumps)
	for st in stumps:
		out.append(Vector3(st[0], st[1], 1.4))
	return out


# --------------------------------------------------------------------- build
func build(cfg: Config) -> void:
	if _generated != null:
		remove_child(_generated)
		_generated.queue_free()
	_generated = Node3D.new()
	_generated.name = "Generated"
	add_child(_generated)
	_fire_light = null
	var ri := Layout.poi_index("ruins")
	if ri >= 0:
		_build_ruins(Layout.poi_position(ri))
	var ci := Layout.poi_index("camp")
	if ci >= 0:
		_build_camp(cfg, Layout.poi_position(ci))
	_build_signposts(cfg)
	_build_stumps(cfg)
	set_process(_fire_light != null and not Engine.is_editor_hint())


func _new_group(name_: String, center: Vector3) -> Array:
	var body := StaticBody3D.new()
	body.name = name_
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	body.add_to_group(Layout.NAV_GROUP)
	_generated.add_child(body)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MU.set_material(MU.MAT_STONE)
	return [body, st]


func _finish_group(group: Array, max_dist := 110.0) -> void:
	var st: SurfaceTool = group[1]
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = st.commit()
	mi.material_override = FOLIAGE
	MU.set_visibility(mi, 0.0, max_dist)
	(group[0] as Node).add_child(mi)
	MU.set_material(MU.MAT_LEAF)


func _add_shape(body: StaticBody3D, shape: Shape3D, xform: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xform
	body.add_child(cs)


func _ground(center: Vector3, local_x: float, local_z: float) -> float:
	return Layout.sample_height(center.x + local_x, center.z + local_z) - center.y


func _pillar(st: SurfaceTool, body: StaticBody3D, center: Vector3, p: Vector3, h: float, broken: bool) -> void:
	MU.set_material(MU.MAT_STONE)
	var y := _ground(center, p.x, p.z)
	var base := Vector3(p.x, y, p.z)
	MU.add_box(st, base + Vector3(0, 0.15, 0), Vector3(1.1, 0.4, 1.1), Basis.IDENTITY, STONE_TOP, STONE_SIDE)
	MU.add_cylinder(st, base + Vector3(0, 0.3, 0), base + Vector3(0, h, 0), 0.42, 0.38 if not broken else 0.4, 8,
		STONE_SIDE, STONE_TOP, 0.0, 0.0, broken, false, 0.6)
	if not broken:
		MU.add_box(st, base + Vector3(0, h + 0.15, 0), Vector3(1.0, 0.3, 1.0), Basis.IDENTITY, STONE_TOP, STONE_SIDE)
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.5
	cyl.height = h + 0.3
	_add_shape(body, cyl, Transform3D(Basis.IDENTITY, base + Vector3(0, (h + 0.3) * 0.5, 0)))


func _build_ruins(center: Vector3) -> void:
	var g := _new_group("OldShrineRuins", center)
	var body: StaticBody3D = g[0]
	var st: SurfaceTool = g[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var entrance := atan2(-center.z, -center.x)       # gap faces the spur trail
	for k in range(1, 8):
		var a := entrance + k * TAU / 8.0
		var p := Vector3(cos(a), 0, sin(a)) * 5.2
		var roll := rng.randf()
		if roll < 0.45:
			_pillar(st, body, center, p, rng.randf_range(3.0, 3.8), false)
		elif roll < 0.8:
			_pillar(st, body, center, p, rng.randf_range(0.8, 2.0), true)
		else:
			# Low broken wall segment, tangential to the circle.
			var y := _ground(center, p.x, p.z)
			var b := Basis(Vector3.UP, -a + PI * 0.5)
			var size := Vector3(2.6, rng.randf_range(0.7, 1.3), 0.6)
			MU.add_box(st, Vector3(p.x, y + size.y * 0.5 - 0.1, p.z), size, b, STONE_TOP, STONE_SIDE)
			var box := BoxShape3D.new()
			box.size = size
			_add_shape(body, box, Transform3D(b, Vector3(p.x, y + size.y * 0.5 - 0.1, p.z)))
	# Fallen pillar lying in the glade.
	var fa := entrance + 2.2
	var fp := Vector3(cos(fa), 0, sin(fa)) * 2.6
	var fy := _ground(center, fp.x, fp.z) + 0.38
	var axis := Vector3(cos(fa + 1.2), 0.0, sin(fa + 1.2))
	MU.add_cylinder(st, Vector3(fp.x, fy, fp.z) - axis * 1.6, Vector3(fp.x, fy + 0.05, fp.z) + axis * 1.6, 0.4, 0.38, 8,
		STONE_SIDE, STONE_TOP, 0.0, 0.0, true, true, 0.5)
	var fcyl := CylinderShape3D.new()
	fcyl.radius = 0.42
	fcyl.height = 3.2
	var fb := Basis.looking_at(axis, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
	_add_shape(body, fcyl, Transform3D(fb, Vector3(fp.x, fy, fp.z)))
	# Altar
	var ay := _ground(center, 0, 0)
	MU.add_box(st, Vector3(0, ay + 0.35, 0), Vector3(1.8, 0.8, 1.1), Basis(Vector3.UP, entrance), STONE_TOP, STONE_SIDE)
	MU.add_box(st, Vector3(0, ay + 0.85, 0), Vector3(2.1, 0.2, 1.3), Basis(Vector3.UP, entrance), STONE_TOP, STONE_SIDE)
	var abox := BoxShape3D.new()
	abox.size = Vector3(2.1, 1.0, 1.3)
	_add_shape(body, abox, Transform3D(Basis(Vector3.UP, entrance), Vector3(0, ay + 0.5, 0)))
	# Cracked floor slabs (decor, walkable).
	for i in 14:
		var a := rng.randf() * TAU
		var d := rng.randf_range(1.5, 4.5)
		var sp := Vector3(cos(a), 0, sin(a)) * d
		var sy := _ground(center, sp.x, sp.z)
		MU.add_box(st, Vector3(sp.x, sy + 0.02, sp.z), Vector3(rng.randf_range(0.7, 1.2), 0.08, rng.randf_range(0.6, 1.0)),
			Basis(Vector3.UP, rng.randf() * TAU), STONE_TOP.darkened(0.1), STONE_SIDE)
	_finish_group(g, 130.0)


func _build_camp(cfg: Config, center: Vector3) -> void:
	var g := _new_group("HunterCamp", center)
	var body: StaticBody3D = g[0]
	var st: SurfaceTool = g[1]
	# Primitives go into their own SurfaceTool: mixing indexed append_from()
	# data with raw triangles in one SurfaceTool would drop the raw ones.
	var prim := SurfaceTool.new()
	prim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inward := atan2(-center.z, -center.x)
	var fwd := Vector3(cos(inward), 0, sin(inward))
	var side := Vector3(-fwd.z, 0, fwd.x)
	var fy := _ground(center, 0, 0)
	# Fire pit: stone ring + charred logs + ash.
	for i in 9:
		var a := TAU * i / 9.0
		var p := Vector3(cos(a) * 0.75, fy, sin(a) * 0.75)
		st.append_from(Factory.rock_mesh(i % 2, 1), 0, Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * 0.2), p))
	MU.set_material(MU.MAT_WOOD)
	MU.add_cylinder(prim, Vector3(0, fy, 0), Vector3(0, fy + 0.03, 0), 0.65, 0.65, 10, Color(0.12, 0.11, 0.1), Color(0.18, 0.16, 0.14), 0.0, 0.0, true)
	for i in 3:
		var a := TAU * i / 3.0
		var d := Vector3(cos(a), 0, sin(a))
		MU.add_cylinder(prim, Vector3(0, fy + 0.05, 0) + d * 0.55, Vector3(0, fy + 0.35, 0) - d * 0.1, 0.07, 0.06, 5,
			Color(0.1, 0.08, 0.06), Color(0.3, 0.14, 0.05), 0.0, 0.0)
	# Log benches with collision.
	for sgn in [-1.0, 1.0]:
		var bp: Vector3 = side * 2.3 * sgn
		var by := _ground(center, bp.x, bp.z)
		var b := Basis(Vector3.UP, -inward)
		st.append_from(Factory.log_mesh(1), 0, Transform3D(b.scaled(Vector3(0.5, 0.75, 0.75)), Vector3(bp.x, by - 0.05, bp.z)))
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.3
		cyl.height = Factory.log_length(1) * 0.5
		_add_shape(body, cyl, Transform3D(b * Basis(Vector3.FORWARD, PI * 0.5), Vector3(bp.x, by + 0.22, bp.z)))
	# Lean-to tent behind the fire (away from the trail).
	var tp := -fwd * 3.4
	var ty := _ground(center, tp.x, tp.z)
	var tb := Basis(Vector3.UP, -inward + PI * 0.5)
	MU.set_material(MU.MAT_WOOD)
	for sgn in [-1.0, 1.0]:
		var pole: Vector3 = tp + side * 1.1 * sgn
		MU.add_cylinder(prim, Vector3(pole.x, ty - 0.1, pole.z), Vector3(pole.x, ty + 1.7, pole.z), 0.05, 0.04, 5, WOOD, WOOD, 0.0, 0.0)
	var cloth_basis := tb * Basis(Vector3.RIGHT, -0.85)
	MU.add_box(prim, Vector3(tp.x, ty + 0.9, tp.z) - fwd * 0.55, Vector3(2.4, 0.05, 2.2), cloth_basis, CLOTH, CLOTH.darkened(0.25))
	var tbox := BoxShape3D.new()
	tbox.size = Vector3(2.4, 1.6, 1.4)
	_add_shape(body, tbox, Transform3D(tb, Vector3(tp.x, ty + 0.8, tp.z) - fwd * 0.6))
	# Crates + barrel.
	var cp := side * -3.2 - fwd * 1.5
	var cy := _ground(center, cp.x, cp.z)
	for i in 2:
		MU.add_box(prim, Vector3(cp.x, cy + 0.35 + i * 0.7, cp.z), Vector3(0.7, 0.7, 0.7), Basis(Vector3.UP, inward + i * 0.4),
			Color(0.55, 0.42, 0.25), Color(0.45, 0.33, 0.19))
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(0.8, 1.4, 0.8)
	_add_shape(body, cbox, Transform3D(Basis(Vector3.UP, inward), Vector3(cp.x, cy + 0.7, cp.z)))
	var bp2 := cp + side * -0.9
	var by2 := _ground(center, bp2.x, bp2.z)
	MU.add_cylinder(prim, Vector3(bp2.x, by2 - 0.05, bp2.z), Vector3(bp2.x, by2 + 0.95, bp2.z), 0.34, 0.34, 10,
		Color(0.45, 0.3, 0.17), Color(0.5, 0.35, 0.2), 0.0, 0.0, true)
	for hy in [0.2, 0.75]:
		MU.add_cylinder(prim, Vector3(bp2.x, by2 + hy, bp2.z), Vector3(bp2.x, by2 + hy + 0.06, bp2.z), 0.36, 0.36, 10,
			Color(0.25, 0.24, 0.22), Color(0.3, 0.29, 0.27), 0.0, 0.0)
	var bcyl := CylinderShape3D.new()
	bcyl.radius = 0.36
	bcyl.height = 1.0
	_add_shape(body, bcyl, Transform3D(Basis.IDENTITY, Vector3(bp2.x, by2 + 0.5, bp2.z)))
	prim.index()
	st.append_from(prim.commit(), 0, Transform3D.IDENTITY)
	_finish_group(g, 110.0)
	_build_fire(body, Vector3(0, fy + 0.2, 0), cfg)


func _build_fire(parent: Node3D, pos: Vector3, cfg: Config) -> void:
	var fire := GPUParticles3D.new()
	fire.name = "Fire"
	fire.position = pos
	fire.amount = 28
	fire.lifetime = 0.9
	fire.local_coords = false
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 4, 3))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, 0.6, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.1
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.75, 0.3))
	grad.set_color(1, Color(0.0, 0.0, 0.0))
	grad.add_point(0.45, Color(0.95, 0.32, 0.08))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	fire.process_material = pm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.6)
	quad.material = mat
	fire.draw_pass_1 = quad
	MU.set_visibility(fire, 0.0, 60.0)
	parent.add_child(fire)
	if cfg.campfire_light:
		_fire_light = OmniLight3D.new()
		_fire_light.name = "FireLight"
		_fire_light.position = pos + Vector3(0, 0.5, 0)
		_fire_light.light_color = Color(1.0, 0.62, 0.3)
		_fire_light.light_energy = 2.2
		_fire_light.omni_range = 7.5
		_fire_light.shadow_enabled = false
		_fire_light.distance_fade_enabled = true
		_fire_light.distance_fade_begin = 40.0
		_fire_light.distance_fade_length = 10.0
		parent.add_child(_fire_light)


func _process(delta: float) -> void:
	if _fire_light == null:
		return
	_flicker_t += delta
	_fire_light.light_energy = 2.0 + sin(_flicker_t * 11.0) * 0.25 + sin(_flicker_t * 23.0 + 1.3) * 0.15


func _build_signposts(cfg: Config) -> void:
	var g := _new_group("Signposts", Vector3.ZERO)
	var body: StaticBody3D = g[0]
	var st: SurfaceTool = g[1]
	MU.set_material(MU.MAT_WOOD)
	var post_shape := CylinderShape3D.new()
	post_shape.radius = 0.15
	post_shape.height = 2.4
	for s in plan_signposts():
		var p: Vector3 = s[0]
		var yaw: float = s[1]
		var texts: Array = s[2]
		var y := Layout.sample_height(p.x, p.z)
		MU.add_cylinder(st, Vector3(p.x, y - 0.2, p.z), Vector3(p.x, y + 2.25, p.z), 0.09, 0.08, 6, WOOD.darkened(0.2), WOOD, 0.0, 0.0, true)
		_add_shape(body, post_shape, Transform3D(Basis.IDENTITY, Vector3(p.x, y + 1.0, p.z)))
		for t in texts.size():
			# Boards point inwards (Arena) / outwards (exit): board X axis = radial.
			var dir := -1.0 if t == 0 else 1.0
			var radial := Vector3(cos(yaw), 0, sin(yaw)) * dir
			var b := Basis(Vector3.UP, -atan2(radial.z, radial.x))
			var h := 1.95 - t * 0.38
			var bc := Vector3(p.x, y + h, p.z) + radial * 0.5
			MU.add_box(st, bc, Vector3(1.15, 0.28, 0.05), b, WOOD.lightened(0.15), WOOD)
			for face in [1.0, -1.0]:
				var label := Label3D.new()
				label.text = texts[t]
				label.font_size = 34
				label.pixel_size = 0.0045
				label.modulate = Color(0.95, 0.88, 0.7)
				label.outline_modulate = Color(0.12, 0.08, 0.04)
				label.outline_size = 6
				label.double_sided = false
				label.shaded = false
				label.transform = Transform3D(b * Basis(Vector3.UP, 0.0 if face > 0.0 else PI), bc + b.z * 0.035 * face)
				label.visibility_range_end = cfg.label_distance
				_generated.add_child(label)
	_finish_group(g, 90.0)


func _build_stumps(cfg: Config) -> void:
	var g := _new_group("Stumps", Vector3.ZERO)
	var body: StaticBody3D = g[0]
	var st: SurfaceTool = g[1]
	var shape := CylinderShape3D.new()
	shape.radius = 0.42
	shape.height = 1.0
	var stumps: Array = cfg.get_meta(&"stumps") if cfg.has_meta(&"stumps") else plan_stumps(cfg)
	for s in stumps:
		var x: float = s[0]
		var z: float = s[1]
		var y := Layout.sample_height(x, z) - 0.05
		st.append_from(Factory.stump_mesh(s[2]), 0, Transform3D(Basis(Vector3.UP, s[3]), Vector3(x, y, z)))
		_add_shape(body, shape, Transform3D(Basis.IDENTITY, Vector3(x, y + 0.3, z)))
	_finish_group(g, 70.0)
