class_name NPC
extends StaticBody3D
## V6: reusable NPC (scene gameplay/npc/NPC.tscn + NPCData resource).
## - Click / tap (physics layer 5 via CombatManager) or the interact key (E):
##   in range -> interact, otherwise the player walks over first.
## - Interaction prompt when the player is close, name + title label, quest
##   marker ("!" quest available, "?" ready to hand in, "…" in progress).
## - Idle animation (breathing bob, slight sway) and turning towards a nearby
##   player, then back to its home facing.
## - Interact: notifies the player's QuestManager (talk objectives) and opens
##   the dialogue (DialogueManager) - or the shop for V5-style merchants.
## Local +Z is the NPC's front.

signal interacted(npc: Node, player: Node)
signal shop_requested(vendor: Node)

const ModelScript = preload("res://gameplay/creature_model.gd")
const Meshes = preload("res://characters/equipment/equipment_meshes.gd")
const MATERIAL = preload("res://gameplay/creature_material.tres")

@export var data: Resource
## Kept for V5 compatibility (VendorNPC / shop window use these names).
@export var vendor_name := ""
@export var interact_range := 3.5
@export var stock: PackedStringArray = PackedStringArray()

var npc_id := ""
var model: Node3D
var _name_label: Label3D
var _marker: Label3D
var _prompt: Label3D
var _bubble: Label3D
var _pending: Node3D = null
var _pending_t := 0.0
var _home_yaw := 0.0
var _t := 0.0
var _check_t := 0.0
var _bubble_t := 0.0
var _idle_line_t := 8.0
var _player: Node3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(&"npc")
	collision_layer = 1 | 16
	collision_mask = 0
	_rng.seed = hash(name)
	_apply_data()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.85
	cs.shape = cap
	cs.position.y = 0.92
	add_child(cs)
	model = Node3D.new()
	model.set_script(ModelScript)
	model.name = "Model"
	add_child(model)
	_build_look()
	_build_labels()
	_home_yaw = rotation.y


func _apply_data() -> void:
	if data == null:
		npc_id = String(name).to_snake_case()
		if vendor_name == "":
			vendor_name = String(name)
		return
	npc_id = data.id
	vendor_name = data.display_name
	interact_range = data.interact_range
	if stock.is_empty():
		stock = data.stock


func display_name() -> String:
	return vendor_name


func _build_look() -> void:
	var skin := Color(0.86, 0.68, 0.55)
	var hair := Color(0.25, 0.17, 0.1)
	var tunic := Color(0.3, 0.33, 0.42)
	if data != null:
		skin = data.skin
		hair = data.hair
		tunic = data.tunic
	model.call(&"setup_knight_rig", skin, hair, tunic)
	if data == null:
		return
	for pair in [["Head", data.head_item], ["RightHand", data.right_hand_item], ["LeftHand", data.left_hand_item]]:
		if String(pair[1]) == "":
			continue
		var socket: Node3D = model.call(&"get_socket", pair[0])
		if socket == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = Meshes.build(pair[1])
		mi.material_override = MATERIAL
		mi.set_instance_shader_parameter(&"tint", data.item_tint if pair[0] != "Head" else Color.WHITE)
		socket.add_child(mi)


func _label(text: String, y: float, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.outline_size = 10
	l.font_size = size
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = y
	add_child(l)
	return l


func _build_labels() -> void:
	var title: String = data.title if data != null and data.title != "" else ""
	_name_label = _label(vendor_name + ("\n<%s>" % title if title != "" else ""), 2.35, 40, Color(0.55, 0.95, 0.55))
	_marker = _label("", 3.05, 96, Color(1.0, 0.85, 0.2))
	_marker.outline_size = 16
	_prompt = _label("", 1.1, 34, Color(1, 1, 1))
	_prompt.no_depth_test = true
	_prompt.visible = false
	_bubble = _label("", 2.75, 30, Color(0.95, 0.92, 0.85))
	_bubble.visible = false


## "!", "?", "…" or "" - set by the quest system.
func set_quest_marker(m: String) -> void:
	if _marker == null:
		return
	_marker.text = m
	_marker.modulate = Color(0.75, 0.75, 0.75) if m == "…" else Color(1.0, 0.85, 0.2)


func get_quest_marker() -> String:
	return _marker.text if _marker != null else ""


func say(text: String, seconds := 4.0) -> void:
	_bubble.text = text
	_bubble.visible = text != ""
	_bubble_t = seconds


# ------------------------------------------------------------------ idle
func _process(delta: float) -> void:
	_t += delta
	if model != null:
		# Breathing bob + a little sway (cheap idle animation).
		model.position.y = sin(_t * 1.9) * 0.015
		model.rotation.z = sin(_t * 0.8) * 0.015
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.2
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group(&"player") as Node3D
	var near := _player != null and _flat_dist(_player) < 6.0
	var target_yaw := _home_yaw
	if near:
		var d := _player.global_position - global_position
		target_yaw = atan2(d.x, d.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 3.0))
	if _prompt != null:
		var dm := get_tree().get_first_node_in_group(&"dialogue_manager")
		var talking: bool = dm != null and dm.call(&"is_open")
		var vis := _player != null and not talking and _flat_dist(_player) <= interact_range * 1.6
		_prompt.visible = vis
		if vis:
			var touch := DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
			_prompt.text = ("Tap to talk" if touch else "Click / E to talk") if not (data != null and data.opens_shop_directly) else ("Tap to trade" if touch else "Click / E to trade")
	if _bubble_t > 0.0:
		_bubble_t -= delta
		if _bubble_t <= 0.0:
			_bubble.visible = false
	elif data != null and not data.idle_lines.is_empty() and near:
		_idle_line_t -= delta
		if _idle_line_t <= 0.0:
			_idle_line_t = _rng.randf_range(12.0, 20.0)
			say(data.idle_lines[_rng.randi() % data.idle_lines.size()])
	if _pending != null:
		_pending_t -= delta
		if not is_instance_valid(_pending) or _pending_t <= 0.0 or _pending.call(&"is_dead"):
			_pending = null
		elif in_range(_pending):
			var p := _pending
			_pending = null
			p.call(&"stop_moving")
			open_for(p)


func _flat_dist(n: Node3D) -> float:
	return Vector2(n.global_position.x - global_position.x, n.global_position.z - global_position.z).length()


func in_range(player: Node3D) -> bool:
	return _flat_dist(player) <= interact_range


## Spot in front of the NPC where the player stands to talk.
func approach_point() -> Vector3:
	var b := Basis(Vector3.UP, _home_yaw)
	return global_position + b.z * 2.0


## Click / tap. "open" = interaction started, "walking" = player walks over.
func on_player_pick(player: Node3D) -> String:
	if player.call(&"is_dead"):
		return "dead"
	if in_range(player):
		open_for(player)
		return "open"
	_pending = player
	_pending_t = 20.0
	player.call(&"move_to", approach_point())
	return "walking"


func open_for(player: Node3D) -> void:
	player.call(&"face_towards", global_position - player.global_position)
	interacted.emit(self, player)
	var quests := player.get_node_or_null(^"Quests")
	if quests != null:
		quests.call(&"on_npc_talked", npc_id)
	if data != null and data.opens_shop_directly and not _has_quest_business(player):
		open_shop()
		return
	var dm := get_tree().get_first_node_in_group(&"dialogue_manager")
	if dm != null:
		dm.call(&"open", self, player)
	elif not stock.is_empty():
		open_shop()


## Quest things to discuss (offer / hand-in) take priority over the shop.
func _has_quest_business(player: Node) -> bool:
	var quests := player.get_node_or_null(^"Quests")
	return quests != null and String(quests.call(&"marker_for", npc_id)) in ["!", "?"]


func open_shop() -> void:
	shop_requested.emit(self)
	var ui := get_tree().get_first_node_in_group(&"inventory_ui")
	if ui != null:
		ui.call(&"open_shop", self)
