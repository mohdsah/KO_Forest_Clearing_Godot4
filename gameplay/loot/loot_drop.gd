class_name LootDrop
extends Area3D
## V5: an item stack or a gold pile lying on the ground after a monster dies.
## Picked by click/tap (CombatManager ray, layer 5) or the pickup key (Z).
## Too far away -> the player walks over and picks it up on arrival.
## Each drop can be taken exactly once and disappears after `lifetime`.

signal picked_up(player: Node)

const Db = preload("res://characters/equipment/item_database.gd")
const LAYER := 16                 # physics layer 5 = pickables (loot, NPCs)

var item_id := ""
var qty := 0
var gold := 0
@export var lifetime := 90.0
@export var pickup_range := 2.5
var taken := false
var _age := 0.0
var _pending: Node = null
var _pending_t := 0.0
var _visual: Node3D
var _label: Label3D


static func spawn(parent: Node, pos: Vector3, p_item_id: String, p_qty: int, p_gold: int) -> LootDrop:
	var d := LootDrop.new()
	d.item_id = p_item_id
	d.qty = p_qty
	d.gold = p_gold
	parent.add_child(d)
	d.global_position = pos
	return d


func _ready() -> void:
	add_to_group(&"loot")
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.7
	cs.shape = sh
	cs.position.y = 0.45
	add_child(cs)
	_build_visual()


func is_gold() -> bool:
	return item_id == "" and gold > 0


func display_text() -> String:
	if is_gold():
		return "%d Gold" % gold
	var it: Resource = Db.get_item(item_id)
	var n: String = it.display_name if it else item_id
	return n + (" x%d" % qty if qty > 1 else "")


func rarity_color() -> Color:
	if is_gold():
		return Color(1.0, 0.82, 0.3)
	var it: Resource = Db.get_item(item_id)
	return it.rarity_color() if it else Color.WHITE


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = rarity_color()
	mat.roughness = 0.6
	if is_gold():
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.16
		cyl.bottom_radius = 0.16
		cyl.height = 0.05
		mat.albedo_color = Color(1.0, 0.78, 0.2)
		mat.metallic = 0.8
		mat.roughness = 0.3
		cyl.material = mat
		for i in 3:
			var c := MeshInstance3D.new()
			c.mesh = cyl
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c.position = Vector3(0.08 * (i - 1), 0.05 + i * 0.05, 0.04 * i)
			_visual.add_child(c)
	else:
		var box := BoxMesh.new()
		box.size = Vector3(0.34, 0.26, 0.24)
		var leather := StandardMaterial3D.new()
		leather.albedo_color = Color(0.42, 0.27, 0.14)
		box.material = leather
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.mesh = box
		mi.position.y = 0.15
		_visual.add_child(mi)
		var band := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.36, 0.06, 0.26)
		bm.material = mat
		band.mesh = bm
		band.position.y = 0.2
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual.add_child(band)
		var it: Resource = Db.get_item(item_id)
		if it != null and it.rarity >= 2:
			# Rare+ : a faint light pillar so it can be spotted from afar.
			var pillar := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.05
			pm.bottom_radius = 0.12
			pm.height = 2.2
			var pmat := StandardMaterial3D.new()
			pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			pmat.albedo_color = Color(rarity_color(), 0.35)
			pm.material = pmat
			pillar.mesh = pm
			pillar.position.y = 1.1
			pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(pillar)
	_label = Label3D.new()
	_label.text = display_text()
	_label.modulate = rarity_color()
	_label.outline_modulate = Color(0, 0, 0, 0.9)
	_label.outline_size = 8
	_label.font_size = 40
	_label.pixel_size = 0.006
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = 0.75
	add_child(_label)


func _process(delta: float) -> void:
	_age += delta
	if _visual != null:
		_visual.rotation.y += delta * 1.2
		_visual.position.y = 0.04 + sin(_age * 2.5) * 0.03
	var left := lifetime - _age
	if left <= 0.0 and not taken:
		taken = true
		queue_free()
		return
	if left < 8.0:
		visible = fmod(left, 0.5) > 0.2       # blink before despawning
	if _pending != null:
		_pending_t -= delta
		if not is_instance_valid(_pending) or _pending_t <= 0.0 or _pending.call(&"is_dead"):
			_pending = null
		elif _flat_dist(_pending) <= pickup_range:
			var p := _pending
			_pending = null
			if p.has_method(&"stop_moving"):
				p.call(&"stop_moving")
			try_pickup(p)


func _flat_dist(n: Node3D) -> float:
	return Vector2(n.global_position.x - global_position.x, n.global_position.z - global_position.z).length()


## Click/tap on the drop.
func on_player_pick(player: Node3D) -> String:
	if taken:
		return "taken"
	if _flat_dist(player) <= pickup_range:
		return try_pickup(player)
	_pending = player
	_pending_t = 12.0
	if player.has_method(&"move_to"):
		player.call(&"move_to", global_position)
	return "walking"


## Gives the drop to the player. "ok", "too_far", "taken", "inventory_full".
func try_pickup(player: Node3D) -> String:
	if taken:
		return "taken"
	if player == null or not is_instance_valid(player) or _flat_dist(player) > pickup_range + 0.01:
		_notify(player, "Too far away")
		return "too_far"
	var inv := player.get_node_or_null(^"Inventory")
	if inv == null:
		return "taken"
	if is_gold():
		taken = true
		inv.call(&"add_gold", gold)
	else:
		if not inv.call(&"can_add", item_id, qty):
			_notify(player, "Inventory full")
			inv.emit_signal(&"inventory_full", item_id)
			return "inventory_full"
		taken = true
		inv.call(&"add_item", item_id, qty)
	var fb := get_tree().get_first_node_in_group(&"combat_feedback")
	if fb != null:
		fb.call(&"log_line", "Picked up %s" % display_text(), rarity_color())
		fb.call(&"show_text", global_position + Vector3.UP * 1.2, display_text(), rarity_color())
	picked_up.emit(player)
	queue_free()
	return "ok"


func _notify(_player: Node, text: String) -> void:
	var hud := get_tree().get_first_node_in_group(&"character_hud")
	if hud != null:
		hud.call(&"notify", text)
