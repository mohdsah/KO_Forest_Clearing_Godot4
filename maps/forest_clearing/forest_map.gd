@tool
class_name ForestMap
extends Node3D
## Knight Online-style forest clearing map (root of ForestMap.tscn).
##
## Build order (V2): snap authored markers -> collect tree-free zones (spawn
## camps, rocks, logs, POIs, signposts, stumps) -> trees (+ bakes ground AO) ->
## terrain -> rocks -> vegetation -> grass -> props -> lighting -> (runtime)
## navmesh bake -> `map_ready`. Everything is deterministic from `map_seed`, so the server
## and all clients generate the same collision world locally.
##
## Integration:
##   forest.map_ready.connect(...)            # navmesh baked, safe to spawn AI
##   forest.get_player_spawn("karus")         # Transform3D
##   forest.get_spawn_manager().start(scene)  # monsters (server side)
##   forest.get_ground_height(x, z)
##   forest.is_in_arena(pos) / forest.get_arena().pvp_enabled

signal map_ready

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const Config = preload("res://maps/forest_clearing/Shared/forest_config.gd")
const RockScatter = preload("res://maps/forest_clearing/Rocks/rock_scatter.gd")
const VegetationScatter = preload("res://maps/forest_clearing/Vegetation/vegetation_scatter.gd")
const PropsScript = preload("res://maps/forest_clearing/Props/forest_props.gd")
const VillageScript = preload("res://maps/forest_clearing/Village/forest_village.gd")
const VillageLayout = preload("res://maps/forest_clearing/Village/village_layout.gd")

enum QualityOption { AUTO = -1, LOW = 0, MEDIUM = 1, HIGH = 2 }

@export var map_seed := 20261211
@export var quality: QualityOption = QualityOption.AUTO
## Multiplies grass, flowers, ferns, bushes and pebbles (visual only).
@export_range(0.1, 2.0, 0.05) var vegetation_density := 1.0
@export var bake_navigation := true

@export_group("Editor")
@export var editor_preview := true
@export var editor_quality: QualityOption = QualityOption.MEDIUM
## Tick to regenerate in the editor after moving zones / hero props.
@export var rebuild_now := false:
	set(v):
		if v and Engine.is_editor_hint() and is_inside_tree():
			build_map()

var config: Config
var is_map_ready := false
var build_time_ms := 0

@onready var environment_node: Node3D = $Environment
@onready var terrain: StaticBody3D = $Terrain
@onready var trees: Node3D = $Trees
@onready var rocks: Node3D = $Rocks
@onready var vegetation: Node3D = $Vegetation
@onready var grass: Node3D = $Grass
@onready var props: Node3D = $Props
@onready var spawns: Node3D = $MonsterSpawnPoints
@onready var navigation: NavigationRegion3D = $Navigation
@onready var arena: Area3D = $CombatZones/Arena


func _ready() -> void:
	add_to_group(&"forest_map")
	if Engine.is_editor_hint() and not editor_preview:
		return
	build_map()
	if Engine.is_editor_hint():
		return
	if bake_navigation:
		navigation.connect(&"navigation_ready", _on_navigation_ready, CONNECT_ONE_SHOT)
		navigation.call(&"bake_runtime")
	else:
		_on_navigation_ready.call_deferred()


func build_map() -> void:
	var t0 := Time.get_ticks_msec()
	var q: int = editor_quality if Engine.is_editor_hint() else quality
	config = Config.create(q, vegetation_density, map_seed)
	_snap_authored_nodes()
	_collect_exclusions(config)
	trees.call(&"build", config)          # first: bakes the canopy AO grid
	terrain.call(&"build", config)
	rocks.call(&"build", config)
	vegetation.call(&"build", config, spawns.call(&"get_zones"))
	grass.call(&"build", config)
	props.call(&"build", config)
	_village().call(&"build", config)     # V6: Greenleaf Village
	environment_node.call(&"apply_quality", config)
	build_time_ms = Time.get_ticks_msec() - t0
	print("[ForestMap] built in %d ms | quality %s | %d trees (%d colliders) | %d grass clumps" % [
		build_time_ms, Config.quality_name(config.quality), trees.get(&"tree_count"),
		trees.get(&"collider_count"), grass.get(&"clump_count")])


## V6: the village node is created in code (no scene change needed).
func _village() -> Node3D:
	var v := get_node_or_null(^"Village") as Node3D
	if v == null:
		v = Node3D.new()
		v.name = "Village"
		v.set_script(VillageScript)
		add_child(v)
	return v


## Rebuild visuals for a new quality at runtime (collision layout is unchanged).
func set_quality(q: int) -> void:
	@warning_ignore("int_as_enum_without_cast")
	quality = q
	var keep_ready := is_map_ready
	build_map()
	is_map_ready = keep_ready


func _on_navigation_ready() -> void:
	is_map_ready = true
	map_ready.emit()


func _snap_authored_nodes() -> void:
	spawns.call(&"snap_all_to_ground")
	for n in get_tree().get_nodes_in_group(&"forest_hero_tree") + get_tree().get_nodes_in_group(&"forest_hero_rock"):
		if is_ancestor_of(n):
			n.call(&"snap_to_ground")
	for group_path in [^"PlayerSpawns", ^"ZoneExits"]:
		var parent := get_node_or_null(group_path)
		if parent == null:
			continue
		for m in parent.get_children():
			var n3 := m as Node3D
			if n3 != null:
				var p := n3.global_position
				n3.global_position = Vector3(p.x, Layout.sample_height(p.x, p.z) + 0.1, p.z)


func _collect_exclusions(cfg: Config) -> void:
	cfg.exclusions.clear()
	cfg.exclusions.append_array(spawns.call(&"get_exclusions"))
	cfg.exclusions.append_array(RockScatter.formation_exclusions())
	for n in get_tree().get_nodes_in_group(&"forest_hero_tree") + get_tree().get_nodes_in_group(&"forest_hero_rock"):
		if is_ancestor_of(n) and n is Node3D:
			var p := (n as Node3D).global_position
			cfg.add_exclusion(p.x, p.z, float(n.get(&"clear_radius")))
	var zone_positions: Array = []
	for z in spawns.call(&"get_zones"):
		zone_positions.append(z.global_position)
	for pl in VegetationScatter.log_placements(zone_positions):
		cfg.add_exclusion(pl[0], pl[1], 2.8)
	for m in get_node(^"PlayerSpawns").get_children():
		var mp := (m as Node3D).global_position
		cfg.add_exclusion(mp.x, mp.z, 2.0)
	# V2: points of interest, signposts and stumps (must be last: stumps avoid
	# everything collected above).
	cfg.exclusions.append_array(PropsScript.plan_exclusions(cfg))


# ------------------------------------------------------------------ queries
func get_ground_height(x: float, z: float) -> float:
	return Layout.sample_height(x, z)


func get_spawn_manager() -> Node3D:
	return spawns


func get_arena() -> Area3D:
	return arena


func is_in_arena(pos: Vector3) -> bool:
	return Layout.is_in_arena(pos)


func get_navigation_map() -> RID:
	return get_world_3d().navigation_map


func get_view_distance() -> float:
	return config.view_distance if config != null else 150.0


## faction: "karus", "elmorad" or "" (neutral, random-ish by index).
func get_player_spawn(faction := "", index := 0) -> Transform3D:
	var spawns_root := get_node(^"PlayerSpawns")
	var marker: Node3D
	match faction.to_lower():
		"village":
			return VillageLayout.player_spawn()
		"karus":
			marker = spawns_root.get_node(^"Spawn_Karus")
		"elmorad", "el_morad":
			marker = spawns_root.get_node(^"Spawn_ElMorad")
		_:
			var neutral: Array[Node3D] = []
			for c in spawns_root.get_children():
				if String(c.name).begins_with("Spawn_Neutral"):
					neutral.append(c as Node3D)
			marker = neutral[index % neutral.size()]
	var p := marker.global_position
	var to_center := Vector3(-p.x, 0, -p.z)
	var b := Basis.looking_at(to_center.normalized(), Vector3.UP) if to_center.length() > 0.5 else Basis.IDENTITY
	return Transform3D(b, p)


func get_zone_exits() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for c in get_node(^"ZoneExits").get_children():
		out.append(c as Node3D)
	return out
