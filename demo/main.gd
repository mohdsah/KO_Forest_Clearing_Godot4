extends Node3D
## Demo bootstrap (V3): forest map + PlayerCharacter + CharacterHUD + touch
## controls + monsters + debug overlay.
## Keys: 1/2/3 skills, F attack, Tab target, C status panel,
## F7/F8/F9 quality LOW/MED/HIGH (moved from 1/2/3 in V4), F3 debug overlay,
## F4 spawn-zone debug, F6 show/hide touch controls on desktop.
## V4: class selection on first start (saved to user://), CombatFeedback.

const MONSTER_SCENE := preload("res://gameplay/BaseMonster.tscn")
const CLASS_SELECT := preload("res://ui/class_select/ClassSelect.tscn")
const ClassManager = preload("res://characters/classes/character_class_manager.gd")
const Save = preload("res://characters/save/save_manager.gd")

var class_select: Node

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
	hud.connect(&"change_class_requested", open_class_select.bind(true))
	player.get_node(^"Attributes").connect(&"level_changed", func(_l: int): Save.save_player(player))
	# V4: load the saved character, or ask for a class on first start.
	# Tests set root meta "skip_class_select" to start straight away.
	if get_tree().root.has_meta(&"skip_class_select"):
		pass
	elif Save.load_into(player) == "":
		open_class_select(false)
	if forest.is_map_ready:
		_on_map_ready()
	else:
		forest.map_ready.connect(_on_map_ready, CONNECT_ONE_SHOT)


func open_class_select(cancellable := false) -> void:
	if class_select != null and is_instance_valid(class_select):
		return
	class_select = CLASS_SELECT.instantiate()
	class_select.set(&"allow_cancel", cancellable)
	var current: String = player.get_node(^"Attributes").call(&"get_class_id")
	if current != "":
		class_select.set(&"selected", current)
	player.set(&"input_locked", true)
	touch.visible = false
	add_child(class_select)
	class_select.connect(&"class_chosen", _on_class_chosen)
	class_select.connect(&"closed", _on_class_select_closed)


func _on_class_chosen(class_id: String) -> void:
	ClassManager.apply_class(player, class_id)
	Save.save_player(player)
	_on_class_select_closed()


func _on_class_select_closed() -> void:
	class_select = null
	player.set(&"input_locked", false)
	touch.call(&"set_shown", DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"))
	_apply_quality_to_player()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and player != null:
		Save.save_player(player)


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
			KEY_F7:
				forest.set_quality(0)
			KEY_F8:
				forest.set_quality(1)
			KEY_F9:
				forest.set_quality(2)
			KEY_F3:
				debug_hud.visible = not debug_hud.visible
			KEY_F4:
				_debug_zones = not _debug_zones
				forest.get_spawn_manager().call(&"set_debug_visible", _debug_zones)
			KEY_F6:
				touch.call(&"set_shown", not touch.visible)
				debug_hud.set(&"compact", touch.visible)
		_apply_quality_to_player()
