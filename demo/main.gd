extends Node3D
## Demo bootstrap (V3): forest map + PlayerCharacter + CharacterHUD + touch
## controls + monsters + debug overlay.
## Keys: 1/2/3 skills, F attack, Tab target, C status panel,
## F7/F8/F9 quality LOW/MED/HIGH (moved from 1/2/3 in V4), F3 debug overlay,
## F4 spawn-zone debug, F6 show/hide touch controls on desktop.
## V4: class selection on first start (saved to user://), CombatFeedback.
## V5: inventory/equipment window (I/B), loot drops, potions (4/5), pickup (Z),
## test merchant, autosave (JSON, see SaveManager).

const MONSTER_SCENE := preload("res://gameplay/BaseMonster.tscn")
const CLASS_SELECT := preload("res://ui/class_select/ClassSelect.tscn")
const ClassManager = preload("res://characters/classes/character_class_manager.gd")
const Save = preload("res://characters/save/save_manager.gd")
const InventoryWindowScript = preload("res://ui/inventory/inventory_window.gd")
const VendorScript = preload("res://gameplay/npc/vendor_npc.gd")
# V6
const NPC_SCENE = preload("res://gameplay/npc/NPC.tscn")
const QDb = preload("res://characters/quests/quest_database.gd")
const VillageLayout = preload("res://maps/forest_clearing/Village/village_layout.gd")
const DialogueScript = preload("res://ui/dialogue/dialogue_manager.gd")
const QuestWindowScript = preload("res://ui/quests/quest_window.gd")
const HerbScript = preload("res://gameplay/quests/herb_node.gd")
const LocationScript = preload("res://gameplay/quests/quest_location.gd")

## Where new characters start and respawn (V6: Greenleaf Village).
@export var start_spawn := "village"
var npcs: Dictionary = {}           # npc id -> NPC node
var dialogue: CanvasLayer
var quest_window: CanvasLayer
var herbs: Array = []
var quest_locations: Dictionary = {}

var inventory_window: CanvasLayer
var vendor: Node3D
var loot_root: Node3D
var _save_dirty := false
var _save_timer := 0.0
## Seconds between autosaves after an inventory/equipment/gold change.
const AUTOSAVE_DELAY := 3.0

var class_select: Node

var _debug_zones := false

@onready var forest: ForestMap = $ForestMap
@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $CharacterHUD
@onready var touch: CanvasLayer = $TouchControls
@onready var debug_hud: CanvasLayer = $DebugHUD


func _ready() -> void:
	player.set(&"spawn_faction", start_spawn)
	var spawn := forest.get_player_spawn(start_spawn)
	player.global_position = spawn.origin + Vector3.UP * 0.5
	player.call(&"face_towards", -spawn.basis.z)
	player.call(&"set_view_distance", forest.get_view_distance())
	hud.call(&"bind", player)
	touch.call(&"bind", player, hud)
	# V5
	loot_root = Node3D.new()
	loot_root.name = "Loot"
	loot_root.add_to_group(&"loot_root")
	add_child(loot_root)
	inventory_window = InventoryWindowScript.new()
	inventory_window.name = "InventoryWindow"
	add_child(inventory_window)
	inventory_window.call(&"bind", player, hud)
	hud.connect(&"inventory_requested", func(): inventory_window.call(&"toggle"))
	_spawn_village()
	var inv := player.get_node(^"Inventory")
	inv.connect(&"changed", _mark_dirty)
	inv.connect(&"gold_changed", func(_g: int): _mark_dirty())
	player.get_node(^"Equipment").connect(&"equipment_changed", func(_s: int, _i: Resource): _mark_dirty())
	var qm := player.get_node(^"Quests")
	qm.connect(&"changed", _mark_dirty)
	qm.connect(&"changed", refresh_npc_markers)
	player.get_node(^"Attributes").connect(&"level_changed", func(_l: int): refresh_npc_markers())
	dialogue = DialogueScript.new()
	dialogue.name = "Dialogue"
	add_child(dialogue)
	quest_window = QuestWindowScript.new()
	quest_window.name = "QuestWindow"
	add_child(quest_window)
	quest_window.call(&"bind", player, hud)
	hud.connect(&"quests_requested", func(): quest_window.call(&"toggle"))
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
	if not ClassManager.apply_class(player, class_id):
		hud.call(&"notify", "Inventory full - make room for your equipment first")
	else:
		_give_starter_supplies()
		Save.save_player(player)
	_on_class_select_closed()


## V5: a few potions and some gold for a brand-new character.
func _give_starter_supplies() -> void:
	var inv := player.get_node(^"Inventory")
	if inv.get_meta(&"starter_given", false) or int(inv.call(&"count", "potion_hp_small")) > 0 or int(inv.get(&"gold")) > 0:
		return
	inv.set_meta(&"starter_given", true)
	inv.call(&"add_item", "potion_hp_small", 5)
	inv.call(&"add_item", "potion_mp_small", 5)
	inv.call(&"add_gold", 50)


## V6: NPCs, herb patches, quest location triggers and the gate sign of
## Greenleaf Village (the buildings are part of the map: forest_village.gd).
func _spawn_village() -> void:
	var root := Node3D.new()
	root.name = "Village"
	add_child(root)
	var spawns: Dictionary = VillageLayout.npc_spawns()
	for id in spawns:
		var n: Node3D
		if id == "merchant_aldric":
			n = VendorScript.new()          # V5 merchant class (shop on click)
		else:
			n = NPC_SCENE.instantiate()
			n.set(&"data", QDb.NPC_DATA[id])
		n.name = String(id).to_pascal_case()
		n.transform = spawns[id]
		root.add_child(n)
		npcs[id] = n
	vendor = npcs["merchant_aldric"]
	for p in VillageLayout.herb_spots():
		var h: Node3D = HerbScript.new()
		h.position = p
		root.add_child(h)
		herbs.append(h)
	var locs: Dictionary = VillageLayout.quest_locations()
	for id in locs:
		var a: Node3D = LocationScript.new()
		a.set(&"location_id", id)
		a.set(&"radius", locs[id][1])
		a.set(&"display_name", locs[id][2])
		a.position = locs[id][0]
		root.add_child(a)
		quest_locations[id] = a
	var sign := Label3D.new()
	sign.text = "Greenleaf Village"
	sign.font_size = 64
	sign.pixel_size = 0.006
	sign.modulate = Color(1.0, 0.9, 0.6)
	sign.outline_size = 12
	sign.outline_modulate = Color(0.2, 0.12, 0.05)
	sign.position = VillageLayout.gate_position() + Vector3(0, 2.95, 0) + VillageLayout.fwd() * 0.32
	sign.rotation.y = VillageLayout.yaw_facing(VillageLayout.fwd())
	root.add_child(sign)
	refresh_npc_markers.call_deferred()


func refresh_npc_markers() -> void:
	var qm := player.get_node_or_null(^"Quests")
	if qm == null:
		return
	for id in npcs:
		npcs[id].call(&"set_quest_marker", qm.call(&"marker_for", id))


func _mark_dirty() -> void:
	_save_dirty = true
	_save_timer = AUTOSAVE_DELAY


func _process(delta: float) -> void:
	if _save_dirty:
		_save_timer -= delta
		if _save_timer <= 0.0:
			_save_dirty = false
			Save.save_player(player)


func _on_class_select_closed() -> void:
	class_select = null
	player.set(&"input_locked", false)
	touch.call(&"set_shown", DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"))
	_apply_quality_to_player()


func _notification(what: int) -> void:
	# V5: also save when Android pauses / the window loses focus, so the
	# inventory is not lost when the app is closed from the task switcher.
	if player != null and what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_GO_BACK_REQUEST]:
		_save_dirty = false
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
