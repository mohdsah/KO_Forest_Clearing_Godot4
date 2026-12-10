@tool
class_name MonsterSpawnManager
extends Node3D
## Owns all MonsterSpawnZones of the map and (optionally) runs spawning.
##
## Integration options:
##  A) Give it PackedScenes (default_monster_scene / monster_scenes) and call
##     start(). Monsters are added to `spawn_parent` (put your
##     MultiplayerSpawner's spawn_path there). Only the server spawns when a
##     multiplayer peer is active.
##  B) Leave scenes empty and connect `spawn_requested(zone, transform, level)`
##     to your own server-side monster factory; then call
##     register_external_monster() so population/respawn still work.
##
## Monster contract (all optional): setup_spawn(zone, level, manager) and a
## `died` signal. Removing the monster from the tree also counts as a death.

signal spawn_requested(zone: Node3D, spawn_transform: Transform3D, level: int)
signal monster_spawned(monster: Node3D, zone: Node3D)
signal monster_removed(monster: Node3D, zone: Node3D)

const Zone = preload("res://maps/forest_clearing/MonsterSpawnPoints/monster_spawn_zone.gd")

@export var default_monster_scene: PackedScene
## monster_type (String) -> PackedScene
@export var monster_scenes: Dictionary = {}
@export var spawn_parent: NodePath
@export var auto_start := false
@export var server_authoritative := true
@export var initial_spawn_interval := 0.15

var running := false
var _rng := RandomNumberGenerator.new()
var _counter := 0


func _ready() -> void:
	_rng.randomize()
	if auto_start and not Engine.is_editor_hint():
		start.call_deferred()


func _exit_tree() -> void:
	running = false


func get_zones() -> Array[Zone]:
	var out: Array[Zone] = []
	for c in get_children():
		if c is Zone:
			out.append(c)
	return out


func get_zone(zone_id: String) -> Zone:
	for z in get_zones():
		if z.zone_id == zone_id:
			return z
	return null


## Tree-free circles (x, z, radius) for the forest generator.
func get_exclusions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for z in get_zones():
		var zp := z.global_position
		out.append(Vector3(zp.x, zp.z, z.tree_clear_radius))
		for p in z.get_spawn_points():
			out.append(Vector3(p.global_position.x, p.global_position.z, p.clear_radius))
	return out


func snap_all_to_ground() -> void:
	for z in get_zones():
		z.snap_to_ground()


func set_debug_visible(v: bool) -> void:
	for z in get_zones():
		z.show_debug = v


func can_spawn_here() -> bool:
	if not server_authoritative:
		return true
	if multiplayer.has_multiplayer_peer():
		return multiplayer.is_server()
	return true


func start(default_scene: PackedScene = null) -> void:
	if Engine.is_editor_hint():
		return
	if default_scene != null:
		default_monster_scene = default_scene
	if not can_spawn_here():
		return
	running = true
	for z in get_zones():
		for i in z.max_alive:
			if not running:
				return
			spawn_one(z)
			if initial_spawn_interval > 0.0:
				await get_tree().create_timer(initial_spawn_interval).timeout


func stop(despawn := true) -> void:
	running = false
	if despawn:
		for z in get_zones():
			for m in z.alive.duplicate():
				if is_instance_valid(m):
					m.queue_free()


func spawn_one(zone: Zone) -> Node3D:
	if not zone.can_spawn():
		return null
	var point := zone.pick_spawn_point(_rng)
	var xform: Transform3D = point.get_spawn_transform(0.6, _rng) if point != null else Transform3D(Basis.IDENTITY, zone.global_position)
	var level := zone.roll_level(_rng)
	var scene: PackedScene = monster_scenes.get(zone.monster_type, default_monster_scene)
	if scene == null:
		spawn_requested.emit(zone, xform, level)
		return null
	var m := scene.instantiate() as Node3D
	if m == null:
		push_warning("Monster scene for '%s' is not a Node3D" % zone.monster_type)
		return null
	_counter += 1
	m.name = "%s_%d" % [zone.zone_id, _counter]
	var parent: Node = get_node_or_null(spawn_parent) if not spawn_parent.is_empty() else self
	if parent == null:
		parent = self
	parent.add_child(m, true)
	m.global_transform = xform
	if m.has_method(&"setup_spawn"):
		m.call(&"setup_spawn", zone, level, self)
	register_external_monster(m, zone)
	return m


## Track a monster you spawned yourself (option B).
func register_external_monster(m: Node3D, zone: Zone) -> void:
	m.add_to_group(&"monster")
	zone.register_monster(m)
	if m.has_signal(&"died"):
		m.connect(&"died", func(_a = null, _b = null): _on_monster_gone(m, zone), CONNECT_ONE_SHOT)
	m.tree_exiting.connect(_on_monster_gone.bind(m, zone), CONNECT_ONE_SHOT)
	monster_spawned.emit(m, zone)


func _on_monster_gone(m: Node3D, zone: Zone) -> void:
	if not zone.alive.has(m):
		return
	zone.unregister_monster(m)
	monster_removed.emit(m, zone)
	if running and is_inside_tree() and not is_queued_for_deletion():
		get_tree().create_timer(zone.respawn_time).timeout.connect(_respawn.bind(zone))


func _respawn(zone: Zone) -> void:
	if running and is_instance_valid(zone) and zone.is_inside_tree():
		spawn_one(zone)
