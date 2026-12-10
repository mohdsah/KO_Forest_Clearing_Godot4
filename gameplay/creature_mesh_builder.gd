class_name CreatureMeshBuilder
extends RefCounted
## Builds low-poly creature / knight meshes as ONE mesh each, with limb data in
## UV/UV2 for GPU animation (see creature.gdshader). Origin = feet, facing -Z.

const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")

enum Group { RIGID = 0, SWING_A = 1, SWING_B = 2, WEAPON = 3, WING_L = 4, WING_R = 5, SWAY = 6 }

## V3 knight rig: pivots and sockets (model space, feet at origin, facing -Z).
## creature_model.gd rotates the shoulder sockets with the SAME maths as the
## shader so equipment held in the hands follows the GPU-animated arms.
const LIMB_SWING := 0.65
const SHOULDER_Y := 1.48
const SOCKET_HEAD := Vector3(0, 1.8, 0)
const SOCKET_BODY := Vector3(0, 1.25, 0)
const SOCKET_BACK := Vector3(0, 1.45, 0.2)
const SHOULDER_R := Vector3(0.37, SHOULDER_Y, 0.0)
const SHOULDER_L := Vector3(-0.37, SHOULDER_Y, 0.0)
const HAND_R := Vector3(0.42, 0.95, -0.09)
const HAND_L := Vector3(-0.42, 0.97, -0.06)

static var _cache: Dictionary = {}


static func _part(group: int, pivot := Vector2.ZERO, metal := 0.0) -> void:
	MU.uv = Vector2(group, metal)
	MU.uv2 = pivot
	MU.write_uv2 = true


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_part(Group.RIGID)
	return st


static func _finish(key: String, st: SurfaceTool) -> ArrayMesh:
	st.index()
	var m := st.commit()
	MU.set_material(MU.MAT_LEAF)
	_cache[key] = m
	return m


static func _noise(seed_value: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 1.4
	return n


static func _blob(st: SurfaceTool, c: Vector3, r: Vector3, top: Color, bottom: Color, noise: FastNoiseLite = null, amp := 0.12, subdiv := 1) -> void:
	MU.add_blob(st, c, r, subdiv, noise, amp, top, bottom, 0.0)


static func _limb(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, c0: Color, c1: Color, sides := 6) -> void:
	MU.add_cylinder(st, a, b, r0, r1, sides, c0, c1, 0.0, 0.0, false, true)


## Box whose local Y runs from a to b (blades, boards).
static func _beam(st: SurfaceTool, a: Vector3, b: Vector3, width: float, thick: float, top: Color, side: Color) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK).normalized()
	if x.length() < 0.1:
		x = Vector3.RIGHT
	var z := x.cross(y).normalized()
	MU.add_box(st, (a + b) * 0.5, Vector3(width, a.distance_to(b), thick), Basis(x, y, z), top, side)


# ----------------------------------------------------------------- monsters
## kind: quadruped | biped | blob | flyer ; variant tweaks per monster type.
static func creature(kind: String, variant: String, size: float, body: Color, accent: Color) -> ArrayMesh:
	var key := "%s_%s_%.2f_%s_%s" % [kind, variant, size, body.to_html(), accent.to_html()]
	if _cache.has(key):
		return _cache[key]
	var st := _begin()
	match kind:
		"biped":
			_biped(st, variant, size, body, accent)
		"blob":
			_worm(st, size, body, accent)
		"flyer":
			_flyer(st, size, body, accent)
		_:
			_quadruped(st, variant, size, body, accent)
	return _finish(key, st)


static func _eyes(st: SurfaceTool, y: float, z: float, spread: float, r: float) -> void:
	_part(Group.RIGID)
	var glow := Color(1.0, 0.82, 0.2)
	for sx in [-1.0, 1.0]:
		_blob(st, Vector3(spread * sx, y, z), Vector3.ONE * r, glow, glow, null, 0.0, 0)


static func _quadruped(st: SurfaceTool, variant: String, s: float, body: Color, accent: Color) -> void:
	var n := _noise(hash(variant))
	var top := body.lightened(0.12)
	var bottom := body.darkened(0.4)
	var leg_h := 0.62 * s
	if variant == "gavolt":
		leg_h = 0.5 * s
	_part(Group.RIGID)
	_blob(st, Vector3(0, leg_h + 0.1 * s, 0.1 * s), Vector3(0.36, 0.33, 0.66) * s, top, bottom, n)
	_blob(st, Vector3(0, leg_h + 0.15 * s, -0.38 * s), Vector3(0.4, 0.38, 0.42) * s * (1.25 if variant == "gavolt" else 1.0), top, bottom, n)
	var head := Vector3(0, leg_h + 0.36 * s, -0.82 * s)
	_blob(st, head, Vector3(0.24, 0.22, 0.28) * s, top, bottom, n)
	_blob(st, head + Vector3(0, -0.07, -0.27) * s, Vector3(0.12, 0.1, 0.18) * s, accent.lightened(0.1), accent.darkened(0.3), null, 0.0)
	_blob(st, head + Vector3(0, -0.04, -0.44) * s, Vector3.ONE * 0.045 * s, Color(0.08, 0.06, 0.05), Color(0.05, 0.04, 0.03), null, 0.0, 0)
	_eyes(st, head.y + 0.06 * s, head.z - 0.2 * s, 0.1 * s, 0.035 * s)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(variant)
	_part(Group.RIGID)
	var ear_h := 0.2 if variant == "wolf" else 0.12
	for sx in [-1.0, 1.0]:
		MU.add_cone(st, head + Vector3(0.12 * sx, 0.14, 0.05) * s, ear_h * s, 0.07 * s, 5, body.darkened(0.2), accent, 0.0, 0.0, rng, 0.0)
	if variant == "gavolt":
		var tusk := Color(0.95, 0.92, 0.82)
		for sx in [-1.0, 1.0]:
			MU.add_cone(st, head + Vector3(0.1 * sx, -0.12, -0.32) * s, 0.18 * s, 0.035 * s, 5, tusk, tusk, 0.0, 0.0, rng, 0.0)
	if variant == "silan" or variant == "gavolt":
		for i in 5:   # back spikes / bristles
			MU.add_cone(st, Vector3(0, leg_h + 0.4 * s, (-0.45 + i * 0.22) * s), 0.22 * s, 0.07 * s, 5, accent, accent.lightened(0.3), 0.0, 0.0, rng, 0.0)
	# Tail
	_part(Group.SWAY)
	var tail_len := 0.75 if variant == "bandicoot" else 0.55
	_limb(st, Vector3(0, leg_h + 0.22 * s, 0.7 * s), Vector3(0, leg_h + 0.35 * s, (0.7 + tail_len) * s), 0.09 * s, 0.03 * s, body, accent)
	# Legs: diagonal pairs share a swing group (trot).
	var legs := [[-1.0, -1.0, Group.SWING_A], [1.0, 1.0, Group.SWING_A], [1.0, -1.0, Group.SWING_B], [-1.0, 1.0, Group.SWING_B]]
	for l in legs:
		var hip := Vector3(0.2 * l[0], leg_h, (0.45 if l[1] > 0.0 else -0.42)) * Vector3(s, 1.0, s)
		_part(l[2], Vector2(hip.y, hip.z))
		_limb(st, hip, Vector3(hip.x * 1.05, 0.05 * s, hip.z), 0.1 * s, 0.065 * s, body.darkened(0.15), body.darkened(0.35))
		_blob(st, Vector3(hip.x * 1.05, 0.05 * s, hip.z - 0.04 * s), Vector3(0.08, 0.05, 0.1) * s, accent.darkened(0.4), accent.darkened(0.6), null, 0.0, 0)


static func _biped(st: SurfaceTool, variant: String, s: float, body: Color, accent: Color) -> void:
	var n := _noise(hash(variant) + 5)
	var top := body.lightened(0.1)
	var bottom := body.darkened(0.4)
	_part(Group.RIGID)
	_blob(st, Vector3(0, 1.3, 0.05) * s, Vector3(0.42, 0.5, 0.3) * s, top, bottom, n)
	_blob(st, Vector3(0, 1.0, 0.08) * s, Vector3(0.33, 0.3, 0.25) * s, top.darkened(0.1), bottom, n)
	var head := Vector3(0, 1.88, -0.22) * s
	_blob(st, head, Vector3(0.24, 0.22, 0.26) * s, top, bottom, n)
	_blob(st, head + Vector3(0, -0.06, -0.26) * s, Vector3(0.12, 0.1, 0.18) * s, accent, accent.darkened(0.3), null, 0.0)
	_eyes(st, head.y + 0.06 * s, head.z - 0.2 * s, 0.1 * s, 0.035 * s)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(variant)
	_part(Group.RIGID)
	for sx in [-1.0, 1.0]:
		MU.add_cone(st, head + Vector3(0.13 * sx, 0.15, 0.05) * s, 0.22 * s, 0.07 * s, 5, body.darkened(0.2), accent, 0.0, 0.0, rng, 0.0)
	_part(Group.SWAY)
	_limb(st, Vector3(0, 0.95, 0.3) * s, Vector3(0, 0.75, 0.85) * s, 0.1 * s, 0.03 * s, body, accent)
	# Arms: left swings with the right leg (contralateral). Right arm attacks.
	var shoulder_y := 1.58 * s
	_part(Group.SWING_A, Vector2(shoulder_y, -0.02 * s))
	_limb(st, Vector3(-0.46, 1.58, -0.02) * s, Vector3(-0.58, 0.85, -0.2) * s, 0.12 * s, 0.09 * s, body, body.darkened(0.2))
	_blob(st, Vector3(-0.6, 0.8, -0.24) * s, Vector3(0.1, 0.12, 0.1) * s, accent.darkened(0.3), accent.darkened(0.5), null, 0.0, 0)
	_part(Group.WEAPON, Vector2(shoulder_y, -0.02 * s))
	_limb(st, Vector3(0.46, 1.58, -0.02) * s, Vector3(0.58, 0.85, -0.2) * s, 0.12 * s, 0.09 * s, body, body.darkened(0.2))
	_blob(st, Vector3(0.6, 0.8, -0.24) * s, Vector3(0.1, 0.12, 0.1) * s, accent.darkened(0.3), accent.darkened(0.5), null, 0.0, 0)
	for side in [[-1.0, Group.SWING_B], [1.0, Group.SWING_A]]:
		var hip := Vector3(0.2 * side[0], 0.95, 0.06) * s
		_part(side[1], Vector2(hip.y, hip.z))
		_limb(st, hip, Vector3(hip.x * 1.1, 0.06 * s, -0.02 * s), 0.14 * s, 0.09 * s, body.darkened(0.1), body.darkened(0.35))
		_blob(st, Vector3(hip.x * 1.1, 0.05 * s, -0.1 * s), Vector3(0.1, 0.06, 0.15) * s, accent.darkened(0.4), accent.darkened(0.6), null, 0.0, 0)


static func _worm(st: SurfaceTool, s: float, body: Color, accent: Color) -> void:
	var n := _noise(77)
	_part(Group.SWAY)
	var segs := [[-0.35, 0.36], [0.1, 0.33], [0.5, 0.28], [0.85, 0.22], [1.12, 0.15]]
	for i in segs.size():
		var z: float = segs[i][0]
		var r: float = segs[i][1]
		var c := body if i % 2 == 0 else body.lerp(accent, 0.35)
		_blob(st, Vector3(0, r, z) * s, Vector3(r * 1.05, r, r * 0.9) * s, c.lightened(0.15), c.darkened(0.35), n, 0.1)
	_part(Group.RIGID)
	_eyes(st, 0.45 * s, -0.62 * s, 0.13 * s, 0.05 * s)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for sx in [-1.0, 1.0]:
		MU.add_cone(st, Vector3(0.12 * sx, 0.62, -0.42) * s, 0.25 * s, 0.03 * s, 4, accent, accent.lightened(0.3), 0.0, 0.0, rng, 0.0)


static func _flyer(st: SurfaceTool, s: float, body: Color, accent: Color) -> void:
	var n := _noise(99)
	var y := 1.25 * s
	_part(Group.RIGID)
	_blob(st, Vector3(0, y, 0.05 * s), Vector3(0.3, 0.27, 0.52) * s, body.lightened(0.1), body.darkened(0.4), n)
	_blob(st, Vector3(0, y + 0.12 * s, -0.3 * s), Vector3(0.24, 0.2, 0.2) * s, Color(0.85, 0.8, 0.72), Color(0.55, 0.5, 0.45), n)
	var head := Vector3(0, y + 0.22 * s, -0.5 * s)
	_blob(st, head, Vector3(0.15, 0.15, 0.17) * s, Color(0.75, 0.45, 0.4), Color(0.5, 0.3, 0.28), null, 0.0)
	_blob(st, head + Vector3(0, -0.04, -0.18) * s, Vector3(0.05, 0.05, 0.13) * s, accent, accent.darkened(0.4), null, 0.0, 0)
	_eyes(st, head.y + 0.04 * s, head.z - 0.1 * s, 0.08 * s, 0.03 * s)
	MU.add_box(st, Vector3(0, y, 0.6 * s), Vector3(0.36, 0.05, 0.4) * s, Basis.IDENTITY, body.darkened(0.2), body.darkened(0.4))
	for side in [[-1.0, Group.WING_L], [1.0, Group.WING_R]]:
		var sx: float = side[0]
		_part(side[1], Vector2(y + 0.05 * s, 0.25 * sx * s))
		MU.add_box(st, Vector3(0.85 * sx, y + 0.05 * s, 0.05) * Vector3(s, 1.0, s), Vector3(1.2, 0.06, 0.55) * s, Basis.IDENTITY, body.lightened(0.05), body.darkened(0.35))
		MU.add_box(st, Vector3(1.55 * sx, y + 0.05 * s, 0.15) * Vector3(s, 1.0, s), Vector3(0.4, 0.04, 0.4) * s, Basis.IDENTITY, accent.darkened(0.2), body.darkened(0.5))
	_part(Group.RIGID)
	for sx in [-0.1, 0.1]:
		_limb(st, Vector3(sx * s, y - 0.2 * s, 0.1 * s), Vector3(sx * s, y - 0.45 * s, 0.15 * s), 0.03 * s, 0.025 * s, accent, accent, 4)


# -------------------------------------------------------------------- knight
static func knight() -> ArrayMesh:
	if _cache.has("knight"):
		return _cache["knight"]
	var st := _begin()
	var steel := Color(0.68, 0.7, 0.74)
	var steel_dark := Color(0.38, 0.4, 0.45)
	var gold := Color(0.86, 0.68, 0.26)
	var cloth := Color(0.62, 0.1, 0.1)
	var leather := Color(0.32, 0.21, 0.12)
	var dark := Color(0.06, 0.06, 0.07)
	# Legs (greaves + boots)
	for side in [[-1.0, Group.SWING_B], [1.0, Group.SWING_A]]:
		var sx: float = side[0]
		var hip := Vector3(0.14 * sx, 0.95, 0.0)
		_part(side[1], Vector2(hip.y, hip.z), 0.9)
		_limb(st, hip, Vector3(0.15 * sx, 0.14, 0.0), 0.12, 0.09, steel, steel_dark, 7)
		_blob(st, Vector3(0.15 * sx, 0.5, -0.06), Vector3(0.08, 0.07, 0.06), steel, steel_dark, null, 0.0, 0)
		_part(side[1], Vector2(hip.y, hip.z), 0.0)
		MU.add_box(st, Vector3(0.15 * sx, 0.07, -0.04), Vector3(0.16, 0.14, 0.3), Basis.IDENTITY, leather, leather.darkened(0.3))
	# Torso: breastplate, tabard, belt, pauldrons
	_part(Group.RIGID, Vector2.ZERO, 1.0)
	_blob(st, Vector3(0, 1.28, 0), Vector3(0.3, 0.36, 0.21), steel, steel_dark)
	_blob(st, Vector3(0, 1.36, -0.08), Vector3(0.24, 0.2, 0.16), steel.lightened(0.1), steel)
	for sx in [-1.0, 1.0]:
		_blob(st, Vector3(0.34 * sx, 1.52, 0), Vector3(0.16, 0.12, 0.17), steel, steel_dark)
		_blob(st, Vector3(0.36 * sx, 1.47, 0), Vector3(0.17, 0.05, 0.18), gold, gold.darkened(0.3), null, 0.0, 0)
	MU.add_box(st, Vector3(0, 0.97, 0), Vector3(0.5, 0.09, 0.32), Basis.IDENTITY, gold, gold.darkened(0.3))
	_part(Group.RIGID, Vector2.ZERO, 0.0)
	MU.add_box(st, Vector3(0, 0.75, -0.16), Vector3(0.34, 0.42, 0.03), Basis.IDENTITY, cloth, cloth.darkened(0.2))
	MU.add_box(st, Vector3(0, 1.25, -0.215), Vector3(0.1, 0.22, 0.02), Basis.IDENTITY, gold, gold)
	# Helmet with visor and plume
	_part(Group.RIGID, Vector2.ZERO, 1.0)
	_blob(st, Vector3(0, 1.8, 0), Vector3(0.17, 0.2, 0.18), steel, steel_dark)
	MU.add_box(st, Vector3(0, 1.97, 0.0), Vector3(0.04, 0.06, 0.34), Basis.IDENTITY, gold, gold.darkened(0.3))
	_part(Group.RIGID, Vector2.ZERO, 0.0)
	MU.add_box(st, Vector3(0, 1.79, -0.165), Vector3(0.22, 0.035, 0.03), Basis.IDENTITY, dark, dark)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	_part(Group.SWAY)
	MU.add_cone(st, Vector3(0, 1.98, 0.05), 0.3, 0.06, 6, cloth, cloth.lightened(0.2), 0.0, 0.0, rng, 0.0)
	# Cape
	MU.add_box(st, Vector3(0, 1.05, 0.24), Vector3(0.56, 0.95, 0.03), Basis(Vector3.RIGHT, 0.12), cloth, cloth.darkened(0.3))
	# Shield arm (left) swings with the right leg.
	var shoulder := 1.48
	_part(Group.SWING_A, Vector2(shoulder, 0.0), 0.9)
	_limb(st, Vector3(-0.37, 1.48, 0.0), Vector3(-0.41, 0.98, -0.06), 0.075, 0.065, steel, steel_dark)
	_part(Group.SWING_A, Vector2(shoulder, 0.0), 0.2)
	MU.add_box(st, Vector3(-0.5, 1.08, -0.08), Vector3(0.05, 0.64, 0.48), Basis.IDENTITY, cloth, cloth.darkened(0.25))
	_part(Group.SWING_A, Vector2(shoulder, 0.0), 1.0)
	MU.add_box(st, Vector3(-0.53, 1.08, -0.08), Vector3(0.04, 0.7, 0.54), Basis.IDENTITY, gold, gold.darkened(0.3))
	MU.add_box(st, Vector3(-0.475, 1.12, -0.08), Vector3(0.03, 0.38, 0.06), Basis.IDENTITY, gold, gold)
	MU.add_box(st, Vector3(-0.475, 1.2, -0.08), Vector3(0.03, 0.06, 0.26), Basis.IDENTITY, gold, gold)
	# Sword arm (right): walk swing + attack slash.
	_part(Group.WEAPON, Vector2(shoulder, 0.0), 0.9)
	_limb(st, Vector3(0.37, 1.48, 0.0), Vector3(0.41, 0.98, -0.08), 0.075, 0.065, steel, steel_dark)
	_part(Group.WEAPON, Vector2(shoulder, 0.0), 0.3)
	_beam(st, Vector3(0.42, 0.9, -0.08), Vector3(0.42, 1.02, -0.1), 0.05, 0.05, leather, leather)
	_part(Group.WEAPON, Vector2(shoulder, 0.0), 1.0)
	_beam(st, Vector3(0.42, 1.02, -0.1), Vector3(0.42, 1.04, -0.1), 0.26, 0.06, gold, gold)
	_beam(st, Vector3(0.42, 1.04, -0.1), Vector3(0.42, 1.95, -0.22), 0.07, 0.015, Color(0.85, 0.88, 0.92), steel)
	return _finish("knight", st)


## V3: knight body WITHOUT equipment (helmet, armour, weapons, cape are
## separate meshes on sockets - see characters/equipment/equipment_meshes.gd).
## Placeholder art: procedural, clearly not a final character model.
static func knight_base(skin: Color = Color(0.86, 0.68, 0.55), hair: Color = Color(0.25, 0.17, 0.1), tunic: Color = Color(0.3, 0.33, 0.42)) -> ArrayMesh:
	var key := "knight_base_%s_%s_%s" % [skin.to_html(), hair.to_html(), tunic.to_html()]
	if _cache.has(key):
		return _cache[key]
	var st := _begin()
	var trousers := Color(0.24, 0.2, 0.17)
	var leather := Color(0.32, 0.21, 0.12)
	# Legs
	for side in [[-1.0, Group.SWING_B], [1.0, Group.SWING_A]]:
		var sx: float = side[0]
		var hip := Vector3(0.14 * sx, 0.95, 0.0)
		_part(side[1], Vector2(hip.y, hip.z), 0.0)
		_limb(st, hip, Vector3(0.15 * sx, 0.14, 0.0), 0.11, 0.085, trousers, trousers.darkened(0.25), 7)
		MU.add_box(st, Vector3(0.15 * sx, 0.07, -0.04), Vector3(0.15, 0.14, 0.29), Basis.IDENTITY, leather, leather.darkened(0.3))
	# Torso (tunic), belt, neck, head + hair
	_part(Group.RIGID)
	_blob(st, Vector3(0, 1.25, 0), Vector3(0.27, 0.34, 0.19), tunic.lightened(0.08), tunic.darkened(0.3))
	_blob(st, Vector3(0, 0.98, 0), Vector3(0.24, 0.14, 0.18), tunic, tunic.darkened(0.35))
	MU.add_box(st, Vector3(0, 0.97, 0), Vector3(0.46, 0.07, 0.3), Basis.IDENTITY, leather, leather.darkened(0.3))
	_limb(st, Vector3(0, 1.55, 0), Vector3(0, 1.66, 0), 0.07, 0.065, skin.darkened(0.1), skin)
	_blob(st, Vector3(0, 1.78, -0.01), Vector3(0.14, 0.17, 0.15), skin, skin.darkened(0.25))
	_blob(st, Vector3(0, 1.86, 0.03), Vector3(0.15, 0.11, 0.15), hair.lightened(0.1), hair.darkened(0.2), null, 0.0)
	_eyes(st, 1.8, -0.14, 0.05, 0.018)
	# Arms: left swings with the right leg; right arm = weapon arm.
	_part(Group.SWING_A, Vector2(SHOULDER_Y, 0.0))
	_limb(st, SHOULDER_L, HAND_L + Vector3(0, 0.03, 0), 0.07, 0.06, tunic, tunic.darkened(0.2))
	_blob(st, HAND_L, Vector3(0.05, 0.06, 0.05), skin, skin.darkened(0.2), null, 0.0, 0)
	_part(Group.WEAPON, Vector2(SHOULDER_Y, 0.0))
	_limb(st, SHOULDER_R, HAND_R + Vector3(0, 0.03, 0), 0.07, 0.06, tunic, tunic.darkened(0.2))
	_blob(st, HAND_R, Vector3(0.05, 0.06, 0.05), skin, skin.darkened(0.2), null, 0.0, 0)
	return _finish(key, st)

