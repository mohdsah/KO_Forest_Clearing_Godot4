@tool
class_name MeshUtils
extends RefCounted
## Low-level procedural mesh helpers.
##
## Foliage/prop primitives write POSITION + NORMAL + COLOR, with COLOR.a used as
## the wind weight (0 = rigid trunk/rock, 1 = leaves). Because colour lives in the
## vertices, every tree, bush, rock and log shares ONE material (no textures),
## which is what lets us merge a whole forest chunk into a single draw call.
##
## Triangles are passed in counter-clockwise (outward) order and emitted
## clockwise, which is Godot's front-face convention.

## Surface ids written to UV.x of foliage meshes; the foliage shader uses them
## to pick a triplanar detail texture (V2).
const MAT_LEAF := 0.0
const MAT_BARK := 1.0
const MAT_STONE := 2.0
const MAT_WOOD := 3.0

static var _ico_cache: Dictionary = {}
## Current UV / UV2 written by tri(). Builders set these before emitting geometry.
static var uv := Vector2.ZERO
static var uv2 := Vector2.ZERO
static var write_uv2 := false


static func set_material(id: float) -> void:
	uv = Vector2(id, 0.0)
	write_uv2 = false


static func _emit(st: SurfaceTool, p: Vector3, n: Vector3, c: Color) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.set_uv(uv)
	if write_uv2:
		st.set_uv2(uv2)
	st.add_vertex(p)


static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	_emit(st, a, na, ca)
	_emit(st, c, nc, cc)
	_emit(st, b, nb, cb)


## Vertex with UV (grass-shader meshes). UV.x = 1 marks petals, UV.y = height factor.
static func vtx_uv(st: SurfaceTool, p: Vector3, n: Vector3, c: Color, uv: Vector2) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.set_uv(uv)
	st.add_vertex(p)


# ------------------------------------------------------------------ icosphere
static func icosphere(subdiv: int) -> Array:
	if _ico_cache.has(subdiv):
		return _ico_cache[subdiv]
	var t := (1.0 + sqrt(5.0)) * 0.5
	var verts: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for i in verts.size():
		verts[i] = verts[i].normalized()
	var faces: Array[Vector3i] = [
		Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
		Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
		Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
		Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1)]
	for _s in subdiv:
		var mids: Dictionary = {}
		var next: Array[Vector3i] = []
		for f in faces:
			var a := _midpoint(verts, mids, f.x, f.y)
			var b := _midpoint(verts, mids, f.y, f.z)
			var c := _midpoint(verts, mids, f.z, f.x)
			next.append(Vector3i(f.x, a, c))
			next.append(Vector3i(f.y, b, a))
			next.append(Vector3i(f.z, c, b))
			next.append(Vector3i(a, b, c))
		faces = next
	var result := [verts, faces]
	_ico_cache[subdiv] = result
	return result


static func _midpoint(verts: Array[Vector3], mids: Dictionary, i: int, j: int) -> int:
	var key := Vector2i(mini(i, j), maxi(i, j))
	if mids.has(key):
		return mids[key]
	verts.append(((verts[i] + verts[j]) * 0.5).normalized())
	var idx := verts.size() - 1
	mids[key] = idx
	return idx


## Noise-displaced ellipsoid. Used for canopies, bushes, rocks, mushroom caps.
static func add_blob(st: SurfaceTool, center: Vector3, radii: Vector3, subdiv: int,
		noise: FastNoiseLite, noise_amp: float, col_top: Color, col_bottom: Color, wind: float,
		flat_shading := false, floor_y := -INF, moss := Color(0, 0, 0, 0)) -> void:
	var data := icosphere(subdiv)
	var dirs: Array[Vector3] = data[0]
	var faces: Array[Vector3i] = data[1]
	var pts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var cols := PackedColorArray()
	pts.resize(dirs.size())
	nrm.resize(dirs.size())
	cols.resize(dirs.size())
	var offset := center * 0.37
	for i in dirs.size():
		var d := dirs[i]
		var n := 0.0
		if noise != null:
			n = noise.get_noise_3dv(d * 1.7 + offset)
		var p := center + Vector3(d.x * radii.x, d.y * radii.y, d.z * radii.z) * (1.0 + n * noise_amp)
		if p.y < floor_y:
			p.y = floor_y
		pts[i] = p
		nrm[i] = Vector3(d.x / radii.x, d.y / radii.y, d.z / radii.z).normalized()
		var c := col_bottom.lerp(col_top, clampf(d.y * 0.5 + 0.5 + n * 0.15, 0.0, 1.0))
		if moss.a > 0.0:
			var m := clampf((d.y - 0.3) * 2.0, 0.0, 1.0) * moss.a
			c = c.lerp(Color(moss.r, moss.g, moss.b), m)
		c.a = wind
		cols[i] = c
	for f in faces:
		var a := pts[f.x]
		var b := pts[f.y]
		var c := pts[f.z]
		if flat_shading:
			var fn := (b - a).cross(c - a).normalized()
			tri(st, a, b, c, fn, fn, fn, cols[f.x], cols[f.y], cols[f.z])
		else:
			tri(st, a, b, c, nrm[f.x], nrm[f.y], nrm[f.z], cols[f.x], cols[f.y], cols[f.z])


## Tapered (optionally bent) cylinder from p0 to p1. Trunks, branches, logs, stems.
static func add_cylinder(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: float, r1: float, sides: int,
		c0: Color, c1: Color, w0: float, w1: float, cap_top := false, cap_bottom := false,
		moss := 0.0, moss_color := Color(0.24, 0.34, 0.11)) -> void:
	var axis := (p1 - p0).normalized()
	var ref := Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT
	var u := axis.cross(ref).normalized()
	var v := axis.cross(u)
	var dirs: Array[Vector3] = []
	var bottom: Array[Color] = []
	var top: Array[Color] = []
	for i in sides:
		var ang := TAU * float(i) / sides
		var d := u * cos(ang) + v * sin(ang)
		dirs.append(d)
		var m := clampf(d.y, 0.0, 1.0) * moss
		var cb := c0.lerp(moss_color, m)
		var ct := c1.lerp(moss_color, m)
		cb.a = w0
		ct.a = w1
		bottom.append(cb)
		top.append(ct)
	for i in sides:
		var j := (i + 1) % sides
		var a := p0 + dirs[i] * r0
		var b := p0 + dirs[j] * r0
		var c := p1 + dirs[j] * r1
		var e := p1 + dirs[i] * r1
		tri(st, a, b, c, dirs[i], dirs[j], dirs[j], bottom[i], bottom[j], top[j])
		tri(st, a, c, e, dirs[i], dirs[j], dirs[i], bottom[i], top[j], top[i])
		if cap_top:
			tri(st, p1, e, c, axis, axis, axis, top[i], top[i], top[j])
		if cap_bottom:
			tri(st, p0, b, a, -axis, -axis, -axis, bottom[i], bottom[j], bottom[i])


## Pine layer: jittered cone with a drooping rim and a closed underside.
static func add_cone(st: SurfaceTool, base: Vector3, height: float, radius: float, sides: int,
		c_base: Color, c_tip: Color, w_base: float, w_tip: float, rng: RandomNumberGenerator,
		droop := 0.3) -> void:
	var tip := base + Vector3(0, height, 0)
	var ring: Array[Vector3] = []
	var nrm: Array[Vector3] = []
	var phase := rng.randf() * TAU
	for i in sides:
		var ang := phase + TAU * float(i) / sides
		var d := Vector3(cos(ang), 0.0, sin(ang))
		ring.append(base + d * radius * rng.randf_range(0.82, 1.12) - Vector3(0, droop * rng.randf_range(0.5, 1.2), 0))
		nrm.append((d * height + Vector3.UP * radius * 1.4).normalized())
	var cb := c_base
	cb.a = w_base
	var ct := c_tip
	ct.a = w_tip
	var dark := c_base.darkened(0.45)
	dark.a = w_base
	for i in sides:
		var j := (i + 1) % sides
		# (cos, sin) winds clockwise seen from +Y, so swap to keep outward CCW order.
		tri(st, ring[j], ring[i], tip, nrm[j], nrm[i], Vector3.UP, cb, cb, ct)
		tri(st, base, ring[i], ring[j], Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, dark, dark, dark)


## Grass blade (double-sided via the grass shader). UV.y = height factor for wind/AO.
static func add_blade(st: SurfaceTool, base: Vector3, facing: float, width: float, height: float,
		lean: Vector3, c_base: Color, c_tip: Color, petal_flag := 0.0) -> void:
	var side := Vector3(cos(facing), 0.0, sin(facing)) * width * 0.5
	var mid := base + Vector3(0, height * 0.55, 0) + lean * 0.35
	var tip := base + Vector3(0, height, 0) + lean
	var n := side.cross(Vector3.UP).normalized()
	var bl := base - side
	var br := base + side
	var ml := mid - side * 0.65
	var mr := mid + side * 0.65
	for t in [[bl, br, mr], [bl, mr, ml], [ml, mr, tip]]:
		for p in t:
			var pv: Vector3 = p
			var h := clampf((pv.y - base.y) / height, 0.0, 1.0)
			vtx_uv(st, pv, n, c_base.lerp(c_tip, h), Vector2(petal_flag, h))


## Fern frond: curved strip arching outwards.
static func add_frond(st: SurfaceTool, angle: float, length: float, height: float, width: float,
		c_base: Color, c_tip: Color) -> void:
	var dir := Vector3(cos(angle), 0.0, sin(angle))
	var side := Vector3(-dir.z, 0.0, dir.x)
	var segs := 4
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for s in segs + 1:
		var t := float(s) / segs
		var center := dir * length * t + Vector3.UP * height * sin(t * PI * 0.75)
		var w := width * sin(minf(t * 1.3, 1.0) * PI * 0.9 + 0.15) * (1.0 - t * 0.6)
		var l := center - side * w
		var r := center + side * w
		if s > 0:
			var n := (r - l).cross(center - (prev_l + prev_r) * 0.5).normalized()
			if n.y < 0.0:
				n = -n
			var c0 := c_base.lerp(c_tip, t - 1.0 / segs)
			var c1 := c_base.lerp(c_tip, t)
			var h0 := t - 1.0 / segs
			for q in [[prev_l, prev_r, r, h0, h0, t], [prev_l, r, l, h0, t, t]]:
				for k in 3:
					var hh: float = q[3 + k]
					vtx_uv(st, q[k], n, c0 if hh < t else c1, Vector2(0.0, hh))
		prev_l = l
		prev_r = r


## Oriented box (ruins, planks, crates, sign boards). Top faces use col_top.
static func add_box(st: SurfaceTool, center: Vector3, size: Vector3, b: Basis,
		col_top: Color, col_side: Color, wind := 0.0) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3.RIGHT, Vector3.UP * h.y, Vector3.BACK * h.z, h.x],
		[Vector3.LEFT, Vector3.BACK * h.z, Vector3.UP * h.y, h.x],
		[Vector3.UP, Vector3.BACK * h.z, Vector3.RIGHT * h.x, h.y],
		[Vector3.DOWN, Vector3.RIGHT * h.x, Vector3.BACK * h.z, h.y],
		[Vector3.BACK, Vector3.RIGHT * h.x, Vector3.UP * h.y, h.z],
		[Vector3.FORWARD, Vector3.UP * h.y, Vector3.RIGHT * h.x, h.z]]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var d: float = f[3]
		var c := n * d
		var col := col_top if n.y > 0.5 else (col_side.darkened(0.35) if n.y < -0.5 else col_side)
		col.a = wind
		var wn := (b * n).normalized()
		var p0 := center + b * (c - u - v)
		var p1 := center + b * (c + u - v)
		var p2 := center + b * (c + u + v)
		var p3 := center + b * (c - u + v)
		tri(st, p0, p1, p2, wn, wn, wn, col, col, col)
		tri(st, p0, p2, p3, wn, wn, wn, col, col, col)


# ----------------------------------------------------------------- instancing
static func make_multimesh(mesh: Mesh, transforms: Array[Transform3D], customs := PackedColorArray()) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = customs.size() > 0
	# V3 fix: with custom data but no instance colours, the Compatibility
	# renderer multiplied the custom data into COLOR (black grass). Supplying
	# explicit white instance colours keeps COLOR = vertex colour everywhere.
	mm.use_colors = mm.use_custom_data
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_custom_data:
			mm.set_instance_custom_data(i, customs[i])
			mm.set_instance_color(i, Color.WHITE)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi


## Range-based LOD with hysteresis. Fade is disabled on purpose: fading switches
## the object to the transparent pipeline, which is expensive on mobile GPUs.
static func set_visibility(gi: GeometryInstance3D, begin: float, end: float, margin := 4.0) -> void:
	gi.visibility_range_begin = begin
	gi.visibility_range_begin_margin = margin if begin > 0.0 else 0.0
	gi.visibility_range_end = end
	gi.visibility_range_end_margin = margin
	gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


static func free_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
