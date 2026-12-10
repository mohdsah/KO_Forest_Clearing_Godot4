class_name EquipmentMeshes
extends RefCounted
## PLACEHOLDER equipment meshes (procedural, socket-local, facing -Z).
## Built with the creature shader conventions (UV.x group, UV.y metallic) so
## they share creature_material.tres. Replace with real art via
## EquipmentItem.mesh / EquipmentItem.scene.

const Builder = preload("res://gameplay/creature_mesh_builder.gd")
const MU = preload("res://maps/forest_clearing/Shared/mesh_utils.gd")


const STEEL := Color(0.7, 0.72, 0.76)
const STEEL_DARK := Color(0.38, 0.4, 0.45)
const GOLD := Color(0.86, 0.68, 0.26)
const LEATHER := Color(0.36, 0.24, 0.14)
const WOOD := Color(0.42, 0.29, 0.16)
const CLOTH := Color(0.62, 0.1, 0.1)
const DARK := Color(0.06, 0.06, 0.07)

static var _cache: Dictionary = {}

const KINDS := ["helmet_knight", "helmet_cap", "armor_plate", "armor_leather", "sword_long", "greatsword",
	"axe_battle", "mace", "staff", "shield_kite", "shield_round", "cape"]


static func build(kind: String) -> ArrayMesh:
	if _cache.has(kind):
		return _cache[kind]
	var st := Builder._begin()
	match kind:
		"helmet_knight": _helmet(st, true)
		"helmet_cap": _helmet(st, false)
		"armor_plate": _armor(st, true)
		"armor_leather": _armor(st, false)
		"sword_long": _sword(st, 0.95, 0.07)
		"greatsword": _sword(st, 1.35, 0.1)
		"axe_battle": _axe(st)
		"mace": _mace(st)
		"staff": _staff(st)
		"shield_kite": _shield_kite(st)
		"shield_round": _shield_round(st)
		"cape": _cape(st)
		_:
			push_warning("Unknown equipment placeholder kind: %s" % kind)
			Builder._part(Builder.Group.RIGID, Vector2.ZERO, 1.0)
			MU.add_box(st, Vector3.ZERO, Vector3.ONE * 0.15, Basis.IDENTITY, Color.MAGENTA, Color.MAGENTA)
	var m := Builder._finish("equip_" + kind, st)
	_cache[kind] = m
	return m


static func _helmet(st: SurfaceTool, closed: bool) -> void:
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 1.0)
	Builder._blob(st, Vector3(0, 0.0, 0), Vector3(0.17, 0.2, 0.18), STEEL, STEEL_DARK)
	if closed:
		MU.add_box(st, Vector3(0, 0.17, 0), Vector3(0.04, 0.06, 0.34), Basis.IDENTITY, GOLD, GOLD.darkened(0.3))
		Builder._part(Builder.Group.RIGID, Vector2.ZERO, 0.0)
		MU.add_box(st, Vector3(0, -0.01, -0.165), Vector3(0.22, 0.035, 0.03), Basis.IDENTITY, DARK, DARK)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		Builder._part(Builder.Group.SWAY)
		MU.add_cone(st, Vector3(0, 0.18, 0.05), 0.3, 0.06, 6, CLOTH, CLOTH.lightened(0.2), 0.0, 0.0, rng, 0.0)
	else:
		MU.add_box(st, Vector3(0, -0.06, -0.1), Vector3(0.36, 0.03, 0.2), Basis.IDENTITY, STEEL, STEEL_DARK)


static func _armor(st: SurfaceTool, plate: bool) -> void:
	var main := STEEL if plate else LEATHER
	var dark := STEEL_DARK if plate else LEATHER.darkened(0.35)
	var metal := 1.0 if plate else 0.1
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, metal)
	Builder._blob(st, Vector3(0, 0.03, 0), Vector3(0.3, 0.36, 0.21), main, dark)
	Builder._blob(st, Vector3(0, 0.11, -0.08), Vector3(0.24, 0.2, 0.16), main.lightened(0.1), main)
	for sx in [-1.0, 1.0]:
		Builder._blob(st, Vector3(0.34 * sx, 0.27, 0), Vector3(0.16, 0.12, 0.17), main, dark)
		if plate:
			Builder._blob(st, Vector3(0.36 * sx, 0.22, 0), Vector3(0.17, 0.05, 0.18), GOLD, GOLD.darkened(0.3), null, 0.0, 0)
	MU.add_box(st, Vector3(0, -0.28, 0), Vector3(0.5, 0.09, 0.32), Basis.IDENTITY, GOLD if plate else LEATHER.darkened(0.2), GOLD.darkened(0.3))
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 0.0)
	MU.add_box(st, Vector3(0, -0.5, -0.16), Vector3(0.34, 0.42, 0.03), Basis.IDENTITY, CLOTH, CLOTH.darkened(0.2))
	MU.add_box(st, Vector3(0, 0.0, -0.215), Vector3(0.1, 0.22, 0.02), Basis.IDENTITY, GOLD, GOLD)


## Grip at the socket origin, blade pointing up (forward slash when the arm swings).
static func _sword(st: SurfaceTool, length: float, width: float) -> void:
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 0.3)
	Builder._beam(st, Vector3(0, -0.06, 0), Vector3(0, 0.07, -0.01), 0.05, 0.05, LEATHER, LEATHER)
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 1.0)
	Builder._beam(st, Vector3(0, 0.07, -0.01), Vector3(0, 0.09, -0.01), width * 3.6, 0.06, GOLD, GOLD)
	Builder._beam(st, Vector3(0, 0.09, -0.01), Vector3(0, 0.09 + length, -0.01 - length * 0.13), width, 0.015, Color(0.86, 0.88, 0.92), STEEL)


static func _axe(st: SurfaceTool) -> void:
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 0.0)
	Builder._beam(st, Vector3(0, -0.1, 0), Vector3(0, 0.85, -0.1), 0.045, 0.045, WOOD, WOOD.darkened(0.3))
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 1.0)
	MU.add_box(st, Vector3(0, 0.72, -0.24), Vector3(0.03, 0.26, 0.24), Basis(Vector3.RIGHT, -0.1), STEEL, STEEL_DARK)


static func _mace(st: SurfaceTool) -> void:
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 0.2)
	Builder._beam(st, Vector3(0, -0.08, 0), Vector3(0, 0.6, -0.07), 0.04, 0.04, LEATHER, LEATHER)
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 1.0)
	Builder._blob(st, Vector3(0, 0.68, -0.08), Vector3.ONE * 0.11, STEEL, STEEL_DARK, null, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	MU.add_cone(st, Vector3(0, 0.76, -0.08), 0.1, 0.03, 4, STEEL, STEEL, 0.0, 0.0, rng, 0.0)


static func _staff(st: SurfaceTool) -> void:
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 0.0)
	Builder._beam(st, Vector3(0, -0.55, 0.04), Vector3(0, 1.05, -0.12), 0.045, 0.045, WOOD, WOOD.darkened(0.3))
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 0.6)
	Builder._blob(st, Vector3(0, 1.12, -0.13), Vector3.ONE * 0.09, Color(0.55, 0.75, 1.0), Color(0.25, 0.35, 0.8), null, 0.0)


static func _shield_kite(st: SurfaceTool) -> void:
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 0.2)
	MU.add_box(st, Vector3(-0.09, 0.12, -0.02), Vector3(0.05, 0.64, 0.48), Basis.IDENTITY, CLOTH, CLOTH.darkened(0.25))
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 1.0)
	MU.add_box(st, Vector3(-0.115, 0.12, -0.02), Vector3(0.04, 0.7, 0.54), Basis.IDENTITY, GOLD, GOLD.darkened(0.3))
	MU.add_box(st, Vector3(-0.06, 0.16, -0.02), Vector3(0.03, 0.38, 0.06), Basis.IDENTITY, GOLD, GOLD)
	MU.add_box(st, Vector3(-0.06, 0.24, -0.02), Vector3(0.03, 0.06, 0.26), Basis.IDENTITY, GOLD, GOLD)


static func _shield_round(st: SurfaceTool) -> void:
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 0.0)
	MU.add_cylinder(st, Vector3(-0.07, 0.12, -0.02), Vector3(-0.12, 0.12, -0.02), 0.3, 0.3, 12, WOOD, WOOD.lightened(0.1), 0.0, 0.0, true, true)
	Builder._part(Builder.Group.RIGID, Vector2.ZERO, 1.0)
	Builder._blob(st, Vector3(-0.125, 0.12, -0.02), Vector3(0.04, 0.08, 0.08), STEEL, STEEL_DARK, null, 0.0, 0)


static func _cape(st: SurfaceTool) -> void:
	Builder._part(Builder.Group.SWAY)
	var white := Color(0.85, 0.85, 0.85)   # tinted per item (EquipmentItem.tint)
	MU.add_box(st, Vector3(0, -0.42, 0.04), Vector3(0.56, 0.95, 0.03), Basis(Vector3.RIGHT, 0.12), white, white.darkened(0.3))
