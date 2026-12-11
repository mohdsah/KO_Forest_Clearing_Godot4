class_name VillageLayout
extends RefCounted
## V6: Greenleaf Village blueprint (pure data, deterministic). The village is
## the "village" point of interest in map_layout.gd; its floor is levelled
## there. Local frame: `fwd` points from the village centre to its gate (the
## spur trail from the ring trail arrives there), `side` is to the right.
## Building geometry (forest_village.gd), NPC spawns and the player spawn all
## come from here.

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")

const FENCE_RADIUS := 12.6
const GATE_HALF_ANGLE := 0.32         # opening of the palisade at the gate (rad)
const SQUARE_RADIUS := 4.6


static func center() -> Vector3:
	return Layout.poi_position(Layout.poi_index("village"))


static func fwd() -> Vector3:
	var c := center()
	return Vector3(-c.x, 0, -c.z).normalized()     # towards the map centre = gate


static func side() -> Vector3:
	var f := fwd()
	return Vector3(-f.z, 0, f.x)


## Local (side, fwd) metres -> world position on the ground.
static func world(local_side: float, local_fwd: float, y_offset := 0.0) -> Vector3:
	var p := center() + side() * local_side + fwd() * local_fwd
	p.y = Layout.sample_height(p.x, p.z) + y_offset
	return p


## Yaw that makes local +Z face `dir` (Godot: basis.z = facing for our NPCs).
static func yaw_facing(dir: Vector3) -> float:
	return atan2(dir.x, dir.z)


static func gate_position() -> Vector3:
	return world(0.0, FENCE_RADIUS)


## Buildings: id -> [local_side, local_fwd, width, depth, yaw towards square].
static func buildings() -> Dictionary:
	return {
		"merchant": [7.6, -1.5, 5.2, 4.2],
		"blacksmith": [-7.6, -1.5, 5.0, 4.4],
		"elder_house": [0.0, -8.4, 5.6, 4.0],
	}


static func building_center(id: String) -> Vector3:
	var b: Array = buildings()[id]
	return world(b[0], b[1])


## Direction from a building (or any point) to the square centre.
static func towards_square(p: Vector3) -> Vector3:
	var d := center() - p
	d.y = 0.0
	return d.normalized()


## NPC spawn transforms (NPC +Z = facing).
static func npc_spawns() -> Dictionary:
	var out := {}
	var spots := {
		"merchant_aldric": world(5.0, -0.9),
		"blacksmith_brom": world(-5.0, -0.9),
		"elder_maren": world(0.0, -5.6),
		"guard_tomas": world(2.6, 10.4),
		"villager_lina": world(2.4, 2.6),
	}
	for id in spots:
		var p: Vector3 = spots[id]
		var face := towards_square(p)
		if id == "guard_tomas":
			face = fwd()                               # watches the gate road
		elif id == "villager_lina":
			face = (fwd() * 0.6 - side() * 0.8).normalized()
		out[id] = Transform3D(Basis(Vector3.UP, yaw_facing(face)), p)
	return out


## Player spawn: just inside the gate, looking into the village (a clear lane
## past the left side of the well).
static func player_spawn() -> Transform3D:
	var p := world(-2.0, 8.0)
	var look := -fwd()
	return Transform3D(Basis.looking_at(look, Vector3.UP), p)


## Moonleaf herb patches just outside the palisade, left and right of the gate.
static func herb_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for a in [0.62, 0.85, 1.1, -0.62, -0.85, -1.1]:
		var r := 14.2 if absf(a) < 1.0 else 14.6
		out.append(world(sin(a) * r, cos(a) * r))
	return out


## Quest "reach location" triggers: id -> [position, radius, label].
static func quest_locations() -> Dictionary:
	var ruins := Layout.poi_position(Layout.poi_index("ruins"))
	var camp := Layout.poi_position(Layout.poi_index("camp"))
	return {
		"old_shrine": [ruins, 6.0, "Old Shrine"],
		"hunter_camp": [camp, 5.5, "Hunter Camp"],
		"village_gate": [gate_position(), 3.0, "Greenleaf Village"],
	}


## True if a point is inside the village fence.
static func is_inside(p: Vector3) -> bool:
	var c := center()
	return Vector2(p.x - c.x, p.z - c.z).length() < FENCE_RADIUS
