@tool
class_name ForestNavigation
extends NavigationRegion3D
## Navmesh for monsters/NPCs, baked from STATIC COLLIDERS only (terrain
## heightmap + tree trunks + rocks + logs), never from render meshes.
## Bushes/grass have no collision, so monsters path straight through cover.
##
## Runtime bake runs on a worker thread. For instant loading (Android), bake
## once in the editor with "Bake And Save" and the saved navmesh is reused.

signal navigation_ready

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const SAVE_PATH := "res://maps/forest_clearing/Navigation/forest_navmesh.res"

@export var saved_navmesh: NavigationMesh
@export var agent_radius := 0.5
@export var agent_height := 1.8
@export var agent_max_climb := 0.45
@export var agent_max_slope := 40.0
## Editor button: build the map first (ForestMap editor preview), then tick.
@export var bake_and_save := false:
	set(v):
		if v and Engine.is_editor_hint() and is_inside_tree():
			_bake_and_save()

var is_ready := false


func create_navmesh() -> NavigationMesh:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = Layout.NAV_GROUP
	# Must match the navigation map defaults (navigation/3d/default_cell_*).
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = agent_radius
	nm.agent_height = agent_height
	nm.agent_max_climb = agent_max_climb
	nm.agent_max_slope = agent_max_slope
	nm.region_min_size = 4.0
	nm.edge_max_error = 1.3
	var r := Layout.PLAYABLE_RADIUS + 1.0
	if "filter_baking_aabb" in nm:          # Godot 4.3+
		nm.set("filter_baking_aabb", AABB(Vector3(-r, -10, -r), Vector3(r * 2.0, 40, r * 2.0)))
	return nm


func bake_runtime() -> void:
	is_ready = false
	if saved_navmesh != null:
		navigation_mesh = saved_navmesh
		_finish.call_deferred()
		return
	navigation_mesh = create_navmesh()
	if not bake_finished.is_connected(_finish):
		bake_finished.connect(_finish, CONNECT_ONE_SHOT)
	bake_navigation_mesh(true)


func _finish() -> void:
	# Let the NavigationServer sync the new region before anyone queries it.
	await get_tree().physics_frame
	await get_tree().physics_frame
	is_ready = true
	navigation_ready.emit()


func _bake_and_save() -> void:
	navigation_mesh = create_navmesh()
	bake_navigation_mesh(false)
	var err := ResourceSaver.save(navigation_mesh, SAVE_PATH)
	if err == OK:
		saved_navmesh = load(SAVE_PATH)
		print("Forest navmesh saved to ", SAVE_PATH, " (", navigation_mesh.get_polygon_count(), " polygons)")
	else:
		push_error("Could not save navmesh: %s" % err)
