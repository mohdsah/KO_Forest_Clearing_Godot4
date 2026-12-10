extends Node3D
## Demo bootstrap: forest map + test knight + placeholder monsters + debug HUD.
## In your game, replace TestPlayer with your controller and DummyMonster with
## your monster scenes (or connect MonsterSpawnManager.spawn_requested).

## V2: real monster (stats + AI + health). DummyMonster.tscn is kept for reference.
const MONSTER_SCENE := preload("res://gameplay/BaseMonster.tscn")

var _debug_zones := false

@onready var forest: ForestMap = $ForestMap
@onready var player: CharacterBody3D = $TestPlayer
@onready var hud: CanvasLayer = $DebugHUD


func _ready() -> void:
	var spawn := forest.get_player_spawn("karus")
	player.global_position = spawn.origin + Vector3.UP * 0.5
	player.call(&"face_towards", -spawn.basis.z)
	player.call(&"set_view_distance", forest.get_view_distance())
	hud.call(&"bind", forest)
	hud.call(&"bind_player", player)
	forest.get_spawn_manager().call(&"set_debug_visible", _debug_zones)
	if forest.is_map_ready:
		_on_map_ready()
	else:
		forest.map_ready.connect(_on_map_ready, CONNECT_ONE_SHOT)


func _on_map_ready() -> void:
	forest.get_spawn_manager().call(&"start", MONSTER_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		match key.keycode:
			KEY_1:
				forest.set_quality(0)
			KEY_2:
				forest.set_quality(1)
			KEY_3:
				forest.set_quality(2)
			KEY_F3:
				hud.visible = not hud.visible
			KEY_F4:
				_debug_zones = not _debug_zones
				forest.get_spawn_manager().call(&"set_debug_visible", _debug_zones)
		player.call(&"set_view_distance", forest.get_view_distance())
