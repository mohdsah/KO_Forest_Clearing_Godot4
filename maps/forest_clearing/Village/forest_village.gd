@tool
extends Node3D
## V6: Greenleaf Village - original procedural village in a levelled forest
## glade (see village_layout.gd): palisade with a gate arch, main square with
## a well, merchant house with a stall, open blacksmith forge, elder's house
## with a quest board, and props (crates, barrels, cart, hay, benches,
## lantern posts, flower beds). ONE merged mesh (shared vertex-colour foliage
## material) + ONE StaticBody3D with primitive colliders, in the navmesh
## source group. No lights or particles (Android friendly).
## NPCs are gameplay objects and are spawned by the game (demo/main.gd).

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const VL = preload("res://maps/forest_clearing/Village/village_layout.gd")
const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")
const FOLIAGE = preload("res://maps/forest_clearing/Shared/foliage_material.tres")

const WOOD := Color(0.45, 0.31, 0.18)
const WOOD_DARK := Color(0.3, 0.2, 0.12)
const PLASTER := Color(0.86, 0.8, 0.66)
const THATCH := Color(0.66, 0.53, 0.27)
const ROOF_RED := Color(0.55, 0.22, 0.16)
const STONE_TOP := Color(0.62, 0.6, 0.55)
const STONE_SIDE := Color(0.5, 0.48, 0.44)
const PAVING := Color(0.58, 0.55, 0.5)

var _generated: Node3D
var _body: StaticBody3D
var _st: SurfaceTool
var _center: Vector3
var collider_count := 0


func build(_cfg = null) -> void:
	if _generated != null:
		remove_child(_generated)
		_generated.queue_free()
	_generated = Node3D.new()
	_generated.name = "Generated"
	add_child(_generated)
	_center = VL.center()
	_body = StaticBody3D.new()
	_body.name = "GreenleafVillage"
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.position = _center
	_body.add_to_group(Layout.NAV_GROUP)
	_generated.add_child(_body)
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	collider_count = 0
	_build_square()
	_build_palisade()
	_build_gate()
	_build_house("merchant", PLASTER, ROOF_RED, true)
	_build_house("elder_house", PLASTER, THATCH, false)
	_build_forge()
	_build_quest_board()
	_build_props()
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = _st.commit()
	mi.material_override = FOLIAGE
	MU.set_visibility(mi, 0.0, 140.0)
	_body.add_child(mi)
	MU.set_material(MU.MAT_LEAF)


# ------------------------------------------------------------------ helpers
## Local village coords -> position relative to the body (ground + y).
func _l(s: float, f: float, y := 0.0) -> Vector3:
	var w := VL.world(s, f)
	return w - _center + Vector3(0, y, 0)


func _box(pos: Vector3, size: Vector3, b: Basis, top: Color, side_c: Color, collide := true) -> void:
	MU.add_box(_st, pos, size, b, top, side_c)
	if collide:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.transform = Transform3D(b, pos)
		_body.add_child(cs)
		collider_count += 1


func _cyl(p0: Vector3, p1: Vector3, r: float, sides: int, c0: Color, c1: Color, collide := false, cap := true) -> void:
	MU.add_cylinder(_st, p0, p1, r, r, sides, c0, c1, 0.0, 0.0, cap, false)
	if collide:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = p0.distance_to(p1)
		cs.shape = sh
		cs.position = (p0 + p1) * 0.5
		_body.add_child(cs)
		collider_count += 1


## Roofs: collision only above head height, so the camera spring arm does
## not end up inside a roof (players walk under them freely).
func _roof_collider(pos: Vector3, size: Vector3, b: Basis) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.transform = Transform3D(b, pos)
	_body.add_child(cs)
	collider_count += 1


func _yaw_basis(dir_world: Vector3) -> Basis:
	return Basis(Vector3.UP, VL.yaw_facing(dir_world))


# ------------------------------------------------------------------- square
func _build_square() -> void:
	MU.set_material(MU.MAT_STONE)
	# Paved plaza (flat discs, walkable - no collider).
	var y := _l(0, 0).y
	MU.add_cylinder(_st, Vector3(0, y - 0.05, 0), Vector3(0, y + 0.04, 0), VL.SQUARE_RADIUS, VL.SQUARE_RADIUS, 20, PAVING, PAVING, 0.0, 0.0, true)
	MU.add_cylinder(_st, Vector3(0, y - 0.06, 0), Vector3(0, y + 0.03, 0), VL.SQUARE_RADIUS + 0.5, VL.SQUARE_RADIUS + 0.5, 20, STONE_SIDE, STONE_SIDE.darkened(0.1), 0.0, 0.0, true)
	# Path from the square to the gate.
	var b := _yaw_basis(VL.fwd())
	for i in 4:
		var f := VL.SQUARE_RADIUS + 1.0 + i * 1.8
		var p := _l(0, f, 0.0)
		MU.add_box(_st, p, Vector3(2.4, 0.08, 1.6), b, PAVING.darkened(0.05), STONE_SIDE)
	# Well in the centre.
	_cyl(Vector3(0, y, 0), Vector3(0, y + 0.85, 0), 1.05, 12, STONE_SIDE, STONE_TOP, true)
	MU.add_cylinder(_st, Vector3(0, y + 0.8, 0), Vector3(0, y + 0.86, 0), 0.8, 0.8, 12, Color(0.1, 0.18, 0.25), Color(0.12, 0.25, 0.35), 0.0, 0.0, true)
	MU.set_material(MU.MAT_WOOD)
	for sx in [-0.9, 0.9]:
		var bp := Vector3(sx, 0, 0).rotated(Vector3.UP, b.get_euler().y)
		MU.add_box(_st, bp + Vector3(0, y + 1.5, 0), Vector3(0.14, 1.4, 0.14), b, WOOD, WOOD)
	MU.add_box(_st, Vector3(0, y + 2.25, 0), Vector3(2.3, 0.14, 1.6), b * Basis(Vector3.RIGHT, 0.35), ROOF_RED, ROOF_RED.darkened(0.2))
	MU.add_box(_st, Vector3(0, y + 2.25, 0), Vector3(2.3, 0.14, 1.6), b * Basis(Vector3.RIGHT, -0.35), ROOF_RED, ROOF_RED.darkened(0.2))
	_roof_collider(Vector3(0, y + 2.3, 0), Vector3(2.4, 0.6, 1.7), b)


# ----------------------------------------------------------------- palisade
func _build_palisade() -> void:
	MU.set_material(MU.MAT_WOOD)
	var n := 64
	var gate_dir := atan2(VL.fwd().z, VL.fwd().x)
	for i in n:
		var a := TAU * i / n
		if absf(wrapf(a - gate_dir, -PI, PI)) < VL.GATE_HALF_ANGLE:
			continue
		var p := Vector3(cos(a), 0, sin(a)) * VL.FENCE_RADIUS
		var y := Layout.sample_height(_center.x + p.x, _center.z + p.z) - _center.y
		var h := 2.1 + 0.25 * sin(i * 1.7)
		MU.add_cylinder(_st, Vector3(p.x, y - 0.2, p.z), Vector3(p.x, y + h, p.z), 0.17, 0.15, 6, WOOD_DARK, WOOD, 0.0, 0.0, true)
		_post_tip(Vector3(p.x, y + h, p.z))
		# Collider for each fence segment (between this post and the next).
		var a2 := TAU * (i + 0.5) / n
		if absf(wrapf(a2 - gate_dir, -PI, PI)) >= VL.GATE_HALF_ANGLE:
			var mid := Vector3(cos(a2), 0, sin(a2)) * VL.FENCE_RADIUS
			var my := Layout.sample_height(_center.x + mid.x, _center.z + mid.z) - _center.y
			var seg := TAU * VL.FENCE_RADIUS / n + 0.1
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(seg, 2.4, 0.45)
			cs.shape = sh
			cs.transform = Transform3D(Basis(Vector3.UP, -a2 + PI * 0.5), Vector3(mid.x, my + 1.0, mid.z))
			_body.add_child(cs)
			collider_count += 1
			# Horizontal rails.
			for ry in [0.6, 1.5]:
				MU.add_box(_st, Vector3(mid.x, my + ry, mid.z), Vector3(seg, 0.1, 0.12), Basis(Vector3.UP, -a2 + PI * 0.5), WOOD, WOOD_DARK)


func _post_tip(top: Vector3) -> void:
	MU.add_cylinder(_st, top, top + Vector3(0, 0.3, 0), 0.15, 0.02, 6, WOOD, WOOD_DARK, 0.0, 0.0, false)


func _build_gate() -> void:
	MU.set_material(MU.MAT_WOOD)
	var b := _yaw_basis(VL.fwd())
	for s in [-2.6, 2.6]:
		var p := _l(s, VL.FENCE_RADIUS)
		_cyl(p + Vector3(0, -0.2, 0), p + Vector3(0, 3.6, 0), 0.26, 8, WOOD_DARK, WOOD, true)
	var top := _l(0, VL.FENCE_RADIUS, 3.5)
	MU.add_box(_st, top, Vector3(6.2, 0.35, 0.45), b, WOOD, WOOD_DARK)
	MU.add_box(_st, top + Vector3(0, 0.3, 0), Vector3(6.6, 0.16, 0.6), b, THATCH.darkened(0.25), THATCH.darkened(0.4))
	# Sign board under the beam (text is a Label3D added by the game).
	MU.add_box(_st, top + Vector3(0, -0.55, 0) + VL.fwd() * 0.25, Vector3(2.6, 0.6, 0.08), b, Color(0.6, 0.45, 0.25), Color(0.5, 0.36, 0.2))


# ------------------------------------------------------------------ houses
func _build_house(id: String, wall: Color, roof: Color, stall: bool) -> void:
	var info: Array = VL.buildings()[id]
	var c := _l(info[0], info[1])
	var w: float = info[2]
	var d: float = info[3]
	var to_sq := VL.towards_square(VL.world(info[0], info[1]))
	var b := _yaw_basis(to_sq)                      # local +Z = front (towards square)
	var y := c.y
	MU.set_material(MU.MAT_STONE)
	_box(Vector3(c.x, y + 0.15, c.z), Vector3(w + 0.3, 0.3, d + 0.3), b, STONE_TOP, STONE_SIDE, false)
	MU.set_material(MU.MAT_WOOD)
	_box(Vector3(c.x, y + 1.55, c.z), Vector3(w, 2.5, d), b, wall, wall.darkened(0.06))
	# Timber frame corners + beam.
	for sx in [-0.5, 0.5]:
		for sz in [-0.5, 0.5]:
			var cp: Vector3 = c + b * Vector3(sx * w, 0, sz * d)
			MU.add_box(_st, Vector3(cp.x, y + 1.55, cp.z), Vector3(0.22, 2.6, 0.22), b, WOOD_DARK, WOOD_DARK)
	MU.add_box(_st, c + b * Vector3(0, 0, d * 0.5 + 0.02) + Vector3(0, y + 2.75 - c.y, 0), Vector3(w, 0.2, 0.06), b, WOOD_DARK, WOOD_DARK)
	# Door + windows on the front.
	var front := c + b * Vector3(0, 0, d * 0.5 + 0.03)
	MU.add_box(_st, front + b * Vector3(-w * 0.22, 0, 0) + Vector3(0, y + 1.05 - c.y, 0), Vector3(0.95, 1.8, 0.05), b, WOOD_DARK, WOOD_DARK)
	MU.add_box(_st, front + b * Vector3(w * 0.25, 0, 0) + Vector3(0, y + 1.7 - c.y, 0), Vector3(0.8, 0.6, 0.05), b, Color(0.95, 0.82, 0.45), Color(0.95, 0.82, 0.45))
	# Gable roof: two slanted slabs + ridge.
	var rise := 1.25
	for sgn in [-1.0, 1.0]:
		var rb := b * Basis(Vector3.FORWARD, sgn * 0.62)
		var rp: Vector3 = c + b * Vector3(sgn * w * 0.26, 0, 0) + Vector3(0, y + 2.8 + rise * 0.5 - c.y, 0)
		MU.add_box(_st, rp, Vector3(w * 0.62, 0.16, d + 0.8), rb, roof, roof.darkened(0.25))
	MU.add_box(_st, c + Vector3(0, y + 2.8 + rise - c.y + 0.02, 0), Vector3(0.25, 0.2, d + 0.9), b, roof.darkened(0.15), roof.darkened(0.3))
	_roof_collider(Vector3(c.x, y + 3.4, c.z), Vector3(w + 0.4, 1.3, d + 0.8), b)
	if stall:
		# Market stall in front of the merchant's door: counter + awning.
		var sp := c + b * Vector3(0, 0, d * 0.5 + 1.55)
		_box(Vector3(sp.x, y + 0.5, sp.z), Vector3(w * 0.75, 1.0, 0.6), b, WOOD, WOOD_DARK)
		for sx in [-0.5, 0.5]:
			var pp := sp + b * Vector3(sx * w * 0.75, 0, 0)
			MU.add_box(_st, Vector3(pp.x, y + 1.4, pp.z), Vector3(0.12, 2.6, 0.12), b, WOOD_DARK, WOOD_DARK)
		MU.add_box(_st, sp + b * Vector3(0, 0, -0.4) + Vector3(0, 2.6, 0), Vector3(w * 0.85, 0.08, 1.9), b * Basis(Vector3.RIGHT, -0.22), Color(0.8, 0.25, 0.18), Color(0.7, 0.2, 0.15))
		# Wares on the counter.
		for i in 5:
			var wp := sp + b * Vector3(-w * 0.3 + i * w * 0.15, 0, 0)
			var col: Color = [Color(0.85, 0.15, 0.15), Color(0.2, 0.35, 0.95), Color(0.85, 0.75, 0.2), Color(0.85, 0.15, 0.15), Color(0.2, 0.35, 0.95)][i]
			MU.add_cylinder(_st, Vector3(wp.x, y + 1.0, wp.z), Vector3(wp.x, y + 1.22, wp.z), 0.08, 0.08, 6, col, col.lightened(0.3), 0.0, 0.0, true)


func _build_forge() -> void:
	var info: Array = VL.buildings()["blacksmith"]
	var c := _l(info[0], info[1])
	var w: float = info[2]
	var d: float = info[3]
	var b := _yaw_basis(VL.towards_square(VL.world(info[0], info[1])))
	var y := c.y
	MU.set_material(MU.MAT_STONE)
	_box(Vector3(c.x, y + 0.08, c.z), Vector3(w + 0.4, 0.16, d + 0.4), b, STONE_TOP.darkened(0.15), STONE_SIDE, false)
	# Back wall (stone) + open front on posts.
	var back := c + b * Vector3(0, 0, -d * 0.5)
	_box(Vector3(back.x, y + 1.3, back.z), Vector3(w, 2.6, 0.4), b, STONE_TOP, STONE_SIDE)
	MU.set_material(MU.MAT_WOOD)
	for sx in [-0.5, 0.5]:
		var pp := c + b * Vector3(sx * w, 0, d * 0.45)
		_cyl(Vector3(pp.x, y, pp.z), Vector3(pp.x, y + 2.7, pp.z), 0.15, 6, WOOD_DARK, WOOD, true)
	var rb := b * Basis(Vector3.RIGHT, 0.25)
	MU.add_box(_st, c + Vector3(0, y + 2.9 - c.y, 0), Vector3(w + 0.6, 0.16, d + 0.8), rb, Color(0.35, 0.33, 0.32), Color(0.28, 0.26, 0.25))
	_roof_collider(Vector3(c.x, y + 2.95, c.z), Vector3(w + 0.6, 0.6, d + 0.8), b)
	# Forge (stone block with glowing coals) + chimney.
	MU.set_material(MU.MAT_STONE)
	var fp := c + b * Vector3(-w * 0.28, 0, -d * 0.2)
	_box(Vector3(fp.x, y + 0.55, fp.z), Vector3(1.4, 1.1, 1.2), b, STONE_TOP, STONE_SIDE)
	MU.add_box(_st, Vector3(fp.x, y + 1.12, fp.z), Vector3(1.0, 0.05, 0.8), b, Color(1.0, 0.45, 0.1), Color(0.9, 0.3, 0.05))
	MU.add_box(_st, Vector3(fp.x, y + 2.6, fp.z) + b * Vector3(0, 0, -0.35), Vector3(0.7, 3.2, 0.6), b, STONE_SIDE, STONE_SIDE.darkened(0.1))
	# Anvil on a stump + water trough + weapon rack.
	var ap := c + b * Vector3(w * 0.15, 0, d * 0.05)
	MU.set_material(MU.MAT_WOOD)
	_cyl(Vector3(ap.x, y, ap.z), Vector3(ap.x, y + 0.55, ap.z), 0.32, 8, WOOD_DARK, WOOD, true)
	MU.set_material(MU.MAT_STONE)
	MU.add_box(_st, Vector3(ap.x, y + 0.68, ap.z), Vector3(0.75, 0.25, 0.3), b, Color(0.25, 0.25, 0.27), Color(0.2, 0.2, 0.22))
	MU.add_box(_st, Vector3(ap.x, y + 0.85, ap.z) + b * Vector3(0.3, 0, 0), Vector3(0.35, 0.12, 0.22), b, Color(0.3, 0.3, 0.32), Color(0.22, 0.22, 0.24))
	var tp := c + b * Vector3(w * 0.38, 0, -d * 0.15)
	MU.set_material(MU.MAT_WOOD)
	_box(Vector3(tp.x, y + 0.3, tp.z), Vector3(0.6, 0.6, 1.3), b, Color(0.15, 0.3, 0.4), WOOD_DARK)
	var rp := c + b * Vector3(w * 0.05, 0, -d * 0.4)
	MU.add_box(_st, Vector3(rp.x, y + 1.0, rp.z), Vector3(1.6, 0.1, 0.1), b, WOOD, WOOD)
	for i in 4:
		var bp := rp + b * Vector3(-0.6 + i * 0.4, 0, 0.08)
		MU.add_box(_st, Vector3(bp.x, y + 1.0, bp.z), Vector3(0.06, 1.4, 0.03), b * Basis(Vector3.FORWARD, 0.08), Color(0.8, 0.82, 0.86), Color(0.7, 0.72, 0.76))


func _build_quest_board() -> void:
	var p := _l(2.4, -6.2)
	var b := _yaw_basis(VL.towards_square(VL.world(2.4, -6.2)))
	MU.set_material(MU.MAT_WOOD)
	for sx in [-0.75, 0.75]:
		var pp: Vector3 = p + b * Vector3(sx, 0, 0)
		_cyl(Vector3(pp.x, p.y - 0.1, pp.z), Vector3(pp.x, p.y + 2.1, pp.z), 0.08, 6, WOOD_DARK, WOOD, false)
	_box(p + Vector3(0, 1.4, 0), Vector3(1.8, 1.1, 0.12), b, WOOD, WOOD_DARK)
	MU.add_box(_st, p + Vector3(0, 2.05, 0), Vector3(2.1, 0.12, 0.45), b, THATCH, THATCH.darkened(0.2))
	for i in 4:
		var np: Vector3 = p + b * Vector3(-0.55 + (i % 2) * 0.9 + (i >> 1) * 0.15, 0, 0.07) + Vector3(0, 1.55 - (i >> 1) * 0.42, 0)
		MU.add_box(_st, np, Vector3(0.5, 0.36, 0.02), b * Basis(Vector3.FORWARD, 0.06 * (i - 1.5)), Color(0.95, 0.9, 0.75), Color(0.9, 0.85, 0.7))


# ------------------------------------------------------------------- props
func _build_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1906
	MU.set_material(MU.MAT_WOOD)
	# Crates + barrels by the merchant.
	for spot in [[9.8, 2.2], [10.4, 1.2], [5.2, -5.4]]:
		var p := _l(spot[0], spot[1])
		_box(p + Vector3(0, 0.36, 0), Vector3(0.72, 0.72, 0.72), Basis(Vector3.UP, rng.randf() * TAU), Color(0.6, 0.45, 0.27), Color(0.5, 0.37, 0.21))
	for spot in [[9.0, -4.6], [-9.6, 2.6], [-4.2, 8.6]]:
		var p := _l(spot[0], spot[1])
		_cyl(p + Vector3(0, -0.05, 0), p + Vector3(0, 0.95, 0), 0.34, 10, Color(0.45, 0.3, 0.17), Color(0.52, 0.36, 0.2), true)
		for hy in [0.2, 0.75]:
			MU.add_cylinder(_st, p + Vector3(0, hy, 0), p + Vector3(0, hy + 0.06, 0), 0.36, 0.36, 10, Color(0.25, 0.24, 0.22), Color(0.3, 0.29, 0.27), 0.0, 0.0)
	# Hay bales + cart near the gate.
	for spot in [[-6.0, 6.8], [-6.9, 5.6]]:
		var p := _l(spot[0], spot[1])
		_cyl(p + Vector3(0, 0.0, 0), p + Vector3(0, 0.75, 0), 0.6, 10, Color(0.8, 0.68, 0.32), Color(0.88, 0.76, 0.38), true)
	var cp := _l(6.4, 6.6)
	var cb := _yaw_basis(VL.fwd()) * Basis(Vector3.UP, 0.4)
	_box(cp + Vector3(0, 0.75, 0), Vector3(1.3, 0.5, 2.0), cb, Color(0.55, 0.4, 0.22), WOOD)
	for sx in [-0.75, 0.75]:
		var wp: Vector3 = cp + cb * Vector3(sx, 0, 0.2)
		var axis: Vector3 = cb * Vector3.RIGHT
		MU.add_cylinder(_st, wp + Vector3(0, 0.45, 0) - axis * 0.06, wp + Vector3(0, 0.45, 0) + axis * 0.06, 0.45, 0.45, 12, WOOD_DARK, WOOD_DARK, 0.0, 0.0, true, true)
	# Benches around the square.
	for a in [0.9, 2.3, 3.9, 5.4]:
		var r := VL.SQUARE_RADIUS + 0.9
		var p := _l(sin(a) * r, cos(a) * r)
		var bb := _yaw_basis(VL.towards_square(VL.world(sin(a) * r, cos(a) * r)))
		_box(p + Vector3(0, 0.42, 0), Vector3(1.6, 0.1, 0.45), bb, WOOD, WOOD_DARK)
		for sx in [-0.65, 0.65]:
			MU.add_box(_st, p + bb * Vector3(sx, 0, 0) + Vector3(0, 0.2, 0), Vector3(0.1, 0.4, 0.4), bb, WOOD_DARK, WOOD_DARK)
	# Lantern posts (bright "lit" glass, no real lights).
	for spot in [[2.2, 11.0], [-2.2, 11.0], [4.0, -3.8], [-4.0, -3.8], [3.6, 4.0], [-3.6, 4.0]]:
		var p := _l(spot[0], spot[1])
		MU.add_cylinder(_st, p + Vector3(0, -0.1, 0), p + Vector3(0, 2.3, 0), 0.07, 0.06, 6, WOOD_DARK, WOOD, 0.0, 0.0, true)
		MU.add_box(_st, p + Vector3(0, 2.45, 0), Vector3(0.3, 0.36, 0.3), Basis.IDENTITY, Color(1.0, 0.85, 0.45), Color(1.0, 0.78, 0.35))
		MU.add_box(_st, p + Vector3(0, 2.68, 0), Vector3(0.4, 0.08, 0.4), Basis.IDENTITY, WOOD_DARK, WOOD_DARK)
	# Flower beds along the houses.
	MU.set_material(MU.MAT_LEAF)
	for spot in [[5.4, 1.6], [5.4, -4.6], [-5.4, 1.6], [-2.6, -6.0]]:
		var p := _l(spot[0], spot[1])
		MU.add_box(_st, p + Vector3(0, 0.12, 0), Vector3(1.4, 0.24, 0.6), _yaw_basis(VL.side()), Color(0.3, 0.42, 0.16), WOOD_DARK)
		for i in 7:
			var fpos := p + Vector3(rng.randf_range(-0.6, 0.6), 0.28, rng.randf_range(-0.25, 0.25))
			var fc: Color = [Color(0.95, 0.3, 0.35), Color(0.98, 0.85, 0.3), Color(0.7, 0.45, 0.95), Color(1, 1, 1)][i % 4]
			MU.add_box(_st, fpos, Vector3(0.12, 0.1, 0.12), Basis.IDENTITY, fc, fc)
