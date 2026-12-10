class_name VendorNPC
extends StaticBody3D
## V5: basic test merchant in the clearing. Click/tap him (physics layer 5)
## to open the shop; too far -> the player walks over first.
## Visual: the V3 procedural knight rig in merchant colours + a market stall.

signal shop_requested(vendor: Node)

const ModelScript = preload("res://gameplay/creature_model.gd")
const Meshes = preload("res://characters/equipment/equipment_meshes.gd")
const MATERIAL = preload("res://gameplay/creature_material.tres")

@export var vendor_name := "Merchant Aldric"
@export var interact_range := 4.0
@export var stock: PackedStringArray = PackedStringArray([
	"potion_hp_small", "potion_mp_small", "potion_hp_large", "potion_mp_large",
	"gloves_leather", "boots_leather", "belt_leather", "helmet_cap",
	"dagger_steel", "ring_power", "ring_wisdom", "shield_round"])

var _pending: Node3D = null
var _pending_t := 0.0


func _ready() -> void:
	add_to_group(&"vendor")
	collision_layer = 1 | 16
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 2.0, 1.4)
	cs.shape = box
	cs.position = Vector3(0, 1.0, 0.55)
	add_child(cs)
	var model := Node3D.new()
	model.set_script(ModelScript)
	model.name = "Model"
	add_child(model)
	model.call(&"setup_knight_rig", Color(0.82, 0.62, 0.48), Color(0.55, 0.5, 0.45), Color(0.5, 0.32, 0.12))
	var hat_socket: Node3D = model.call(&"get_socket", "Head")
	if hat_socket != null:
		var hat := MeshInstance3D.new()
		hat.mesh = Meshes.build("helmet_cap")
		hat.material_override = MATERIAL
		hat.set_instance_shader_parameter(&"tint", Color(0.35, 0.2, 0.1))
		hat_socket.add_child(hat)
	_build_stall()
	var label := Label3D.new()
	label.text = "%s\n[Shop]" % vendor_name
	label.modulate = Color(1.0, 0.85, 0.4)
	label.outline_modulate = Color(0, 0, 0, 0.9)
	label.outline_size = 10
	label.font_size = 44
	label.pixel_size = 0.006
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.95
	add_child(label)


func _build_stall() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.3, 0.16)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.7, 0.2, 0.15)
	var parts := [
		[Vector3(2.4, 0.12, 0.9), Vector3(0, 0.95, 0.75), wood],     # counter top
		[Vector3(2.3, 0.85, 0.08), Vector3(0, 0.45, 1.15), wood],    # front board
		[Vector3(0.1, 2.3, 0.1), Vector3(-1.15, 1.15, 1.15), wood],
		[Vector3(0.1, 2.3, 0.1), Vector3(1.15, 1.15, 1.15), wood],
		[Vector3(0.1, 2.3, 0.1), Vector3(-1.15, 1.15, -0.3), wood],
		[Vector3(0.1, 2.3, 0.1), Vector3(1.15, 1.15, -0.3), wood],
		[Vector3(2.6, 0.08, 1.8), Vector3(0, 2.3, 0.45), cloth],     # awning
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[0]
		bm.material = p[2]
		mi.mesh = bm
		mi.position = p[1]
		add_child(mi)
	# Potions on the counter.
	for i in 4:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.09
		sm.height = 0.18
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.85, 0.15, 0.15) if i % 2 == 0 else Color(0.2, 0.35, 0.95)
		m.roughness = 0.2
		sm.material = m
		mi.mesh = sm
		mi.position = Vector3(-0.7 + i * 0.45, 1.1, 0.85)
		add_child(mi)


func _process(delta: float) -> void:
	if _pending == null:
		return
	_pending_t -= delta
	if not is_instance_valid(_pending) or _pending_t <= 0.0:
		_pending = null
	elif in_range(_pending):
		var p := _pending
		_pending = null
		if p.has_method(&"stop_moving"):
			p.call(&"stop_moving")
		open_for(p)


func in_range(player: Node3D) -> bool:
	return Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() <= interact_range


## Click/tap on the merchant.
func on_player_pick(player: Node3D) -> String:
	if in_range(player):
		open_for(player)
		return "open"
	_pending = player
	_pending_t = 15.0
	player.call(&"move_to", global_position + global_transform.basis.z * 2.2)
	return "walking"


func open_for(player: Node3D) -> void:
	player.call(&"face_towards", global_position - player.global_position)
	shop_requested.emit(self)
	var ui := get_tree().get_first_node_in_group(&"inventory_ui")
	if ui != null:
		ui.call(&"open_shop", self)
