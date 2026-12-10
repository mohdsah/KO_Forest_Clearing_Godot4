extends Node3D
## Demo bootstrap (V3): forest map + PlayerCharacter + CharacterHUD + touch
## controls + monsters + debug overlay.
## Keys: 1/2/3 quality, C status panel, F3 debug overlay, F4 spawn-zone debug,
## F6 show/hide touch controls on desktop.

const MONSTER_SCENE := preload("res://gameplay/BaseMonster.tscn")

var _debug_zones := false

@onready var forest: ForestMap = $ForestMap
@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $CharacterHUD
@onready var touch: CanvasLayer = $TouchControls
@onready var debug_hud: CanvasLayer = $DebugHUD


func _ready() -> void:
	var spawn := forest.get_player_spawn("karus")
	player.global_position = spawn.origin + Vector3.UP * 0.5
	player.call(&"face_towards", -spawn.basis.z)
	player.call(&"set_view_distance", forest.get_view_distance())
	hud.call(&"bind", player)
	touch.call(&"bind", player, hud)
	debug_hud.call(&"bind", forest)
	debug_hud.call(&"bind_player", player)
	forest.get_spawn_manager().call(&"set_debug_visible", _debug_zones)
	_apply_quality_to_player()
	if forest.is_map_ready:
		_on_map_ready()
	else:
		forest.map_ready.connect(_on_map_ready, CONNECT_ONE_SHOT)


func _on_map_ready() -> void:
	forest.get_spawn_manager().call(&"start", MONSTER_SCENE)


## Character shadows / view distance follow the map quality preset.
func _apply_quality_to_player() -> void:
	var cfg = forest.config
	if cfg == null:
		return
	var low: bool = cfg.quality == 0
	player.get_node(^"Model").set(&"cast_shadows", true)
	player.get_node(^"Equipment").call(&"set_cast_shadows", not low)
	player.call(&"set_view_distance", forest.get_view_distance())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"status_panel"):
		hud.call(&"toggle_status")
		return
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
				debug_hud.visible = not debug_hud.visible
			KEY_F4:
				_debug_zones = not _debug_zones
				forest.get_spawn_manager().call(&"set_debug_visible", _debug_zones)
			KEY_F6:
				touch.call(&"set_shown", not touch.visible)
		_apply_quality_to_player()
