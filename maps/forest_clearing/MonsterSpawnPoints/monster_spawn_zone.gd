@tool
class_name MonsterSpawnZone
extends Node3D
## A monster camp: centre = patrol home, children MonsterSpawnPoint = where
## monsters appear (behind cover). Holds the gameplay data your monster AI and
## server need: type, level range, population, respawn, patrol and leash radius.

signal population_changed(zone: Node3D, alive_count: int)

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const CombatZoneScript = preload("res://maps/forest_clearing/MonsterSpawnPoints/combat_zone.gd")
const SpawnPoint = preload("res://maps/forest_clearing/MonsterSpawnPoints/monster_spawn_point.gd")

enum Cover { TREES, BUSHES, ROCKS }

@export var zone_id := "zone"
@export var monster_type := "wolf"
@export_range(1, 99) var level_min := 1
@export_range(1, 99) var level_max := 5
@export_range(0, 30) var max_alive := 4
@export var respawn_time := 15.0
## Radius monsters wander in (also kept tree-free).
@export var patrol_radius := 8.0:
	set(v):
		patrol_radius = v
		_update_debug()
## Beyond this distance from home a monster should give up and return.
@export var leash_radius := 20.0:
	set(v):
		leash_radius = v
		_update_debug()
## Tree-free core so monsters have room to move.
@export var tree_clear_radius := 5.0
@export var cover: Cover = Cover.TREES
@export var party_zone := false
@export var show_debug := true:
	set(v):
		show_debug = v
		_update_debug()

var alive: Array[Node3D] = []
var hunting_area: CombatZoneScript
var _debug: MeshInstance3D


func _ready() -> void:
	add_to_group(&"monster_spawn_zone")
	_update_debug()
	if not Engine.is_editor_hint():
		hunting_area = CombatZoneScript.new()
		hunting_area.name = "HuntingArea"
		hunting_area.zone_name = zone_id
		hunting_area.radius = leash_radius
		hunting_area.recommended_level = level_min
		add_child(hunting_area)


func get_spawn_points() -> Array[SpawnPoint]:
	var out: Array[SpawnPoint] = []
	for c in get_children():
		if c is SpawnPoint:
			out.append(c)
	return out


func pick_spawn_point(rng: RandomNumberGenerator) -> SpawnPoint:
	var points := get_spawn_points()
	if points.is_empty():
		return null
	var total := 0.0
	for p in points:
		total += p.weight
	var roll := rng.randf() * total
	for p in points:
		roll -= p.weight
		if roll <= 0.0:
			return p
	return points[-1]


func get_home_position() -> Vector3:
	return global_position


func roll_level(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(level_min, maxi(level_min, level_max))


## Random patrol targets inside patrol_radius, snapped to the navmesh.
func get_patrol_points(count: int, rng: RandomNumberGenerator) -> PackedVector3Array:
	var out := PackedVector3Array()
	var map_rid := get_world_3d().navigation_map
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * patrol_radius
		var p := global_position + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = Layout.sample_height(p.x, p.z)
		var np := NavigationServer3D.map_get_closest_point(map_rid, p)
		out.append(np if np != Vector3.ZERO else p)
	return out


func is_within_leash(pos: Vector3) -> bool:
	var d := pos - global_position
	return Vector2(d.x, d.z).length() <= leash_radius


func can_spawn() -> bool:
	return alive.size() < max_alive


func register_monster(m: Node3D) -> void:
	alive.append(m)
	population_changed.emit(self, alive.size())


func unregister_monster(m: Node3D) -> void:
	alive.erase(m)
	population_changed.emit(self, alive.size())


func snap_to_ground() -> void:
	global_position.y = Layout.sample_height(global_position.x, global_position.z)
	for p in get_spawn_points():
		p.snap_to_ground()
	_update_debug()


# -------------------------------------------------------------------- debug
func _update_debug() -> void:
	if not is_inside_tree():
		return
	if _debug == null:
		_debug = MeshInstance3D.new()
		_debug.name = "_Debug"
		_debug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.no_depth_test = true
		_debug.material_override = mat
		add_child(_debug)
	_debug.visible = show_debug
	if not show_debug:
		return
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	_ring(im, patrol_radius, Color(1.0, 0.85, 0.2))
	_ring(im, leash_radius, Color(1.0, 0.25, 0.2))
	_ring(im, tree_clear_radius, Color(0.3, 1.0, 0.4))
	for p in get_spawn_points():
		var lp := to_local(p.global_position)
		im.surface_set_color(Color(0.9, 0.3, 1.0))
		im.surface_add_vertex(lp)
		im.surface_add_vertex(lp + Vector3(0, 2.5, 0))
		im.surface_add_vertex(lp + Vector3(0, 0.2, 0))
		im.surface_add_vertex(Vector3(0, 0.2, 0))
	im.surface_end()
	_debug.mesh = im


func _ring(im: ImmediateMesh, r: float, c: Color) -> void:
	var seg := 48
	im.surface_set_color(c)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := Vector3(cos(a0) * r, 0.0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0.0, sin(a1) * r)
		p0.y = Layout.sample_height(global_position.x + p0.x, global_position.z + p0.z) - global_position.y + 0.15
		p1.y = Layout.sample_height(global_position.x + p1.x, global_position.z + p1.z) - global_position.y + 0.15
		im.surface_add_vertex(p0)
		im.surface_add_vertex(p1)
