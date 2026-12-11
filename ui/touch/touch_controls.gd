class_name TouchControls
extends CanvasLayer
## Android controls: movement joystick (bottom-left), ATTACK, RUN (toggle),
## TARGET and STATUS buttons (bottom-right). Camera control = drag anywhere
## else with another finger (handled by the player camera), pinch = zoom.
## Shown automatically on touch screens; force_visible shows them on desktop.

const Joystick = preload("res://ui/touch/virtual_joystick.gd")
const TButton = preload("res://ui/touch/touch_button.gd")

@export var force_visible := false

var player: Node
var hud: Node
var joystick: Joystick
var attack_button: TButton
var run_button: TButton
var target_button: TButton
var status_button: TButton
var skill_buttons: Array = []
## V5: quick potions, bag and loot pickup.
var hp_button: TButton
var mp_button: TButton
var bag_button: TButton
var pick_button: TButton
var quest_button: TButton                 # V6
var inventory: Node
var skills: Node
var _root: Control


func _ready() -> void:
	layer = 6
	add_to_group(&"touch_controls")
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	joystick = Joystick.new()
	joystick.name = "Joystick"
	_root.add_child(joystick)
	attack_button = _button("ATK", 70.0, false)
	run_button = _button("RUN", 44.0, true)
	target_button = _button("TGT", 40.0, false)
	status_button = _button("STAT", 36.0, false)
	for i in 3:
		skill_buttons.append(_button("S%d" % (i + 1), 46.0, false))
	hp_button = _button("HP", 34.0, false)
	hp_button.tint = Color(0.9, 0.25, 0.22)
	mp_button = _button("MP", 34.0, false)
	mp_button.tint = Color(0.3, 0.45, 1.0)
	bag_button = _button("BAG", 36.0, false)
	pick_button = _button("PICK", 34.0, false)
	quest_button = _button("QUEST", 36.0, false)
	get_viewport().size_changed.connect(_layout)
	_layout()
	visible = force_visible or DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")


func _button(label: String, r: float, is_toggle: bool) -> TButton:
	var b := TButton.new()
	b.name = label.capitalize() + "Button"
	b.text = label
	b.radius = r
	b.toggle = is_toggle
	b.font_size = int(r * 0.42)
	_root.add_child(b)
	return b


## Positions relative to the visible rect (responsive; canvas_items stretch).
func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var m := 36.0
	joystick.position = Vector2(m, vp.y - joystick.size.y - m - 20.0)
	attack_button.position = Vector2(vp.x - attack_button.size.x - m, vp.y - attack_button.size.y - m - 20.0)
	# V4: skills in an arc around ATK (left, up-left, up), classic mobile MMO.
	var c := attack_button.position + attack_button.size * 0.5
	var angles := [PI, PI * 1.25, PI * 1.5]
	for i in skill_buttons.size():
		var b: Control = skill_buttons[i]
		var p: Vector2 = c + Vector2(cos(angles[i]), sin(angles[i])) * 150.0
		b.position = p - b.size * 0.5
	run_button.position = c + Vector2(-300.0, 10.0) - run_button.size * 0.5
	target_button.position = c + Vector2(0.0, -270.0) - target_button.size * 0.5
	status_button.position = Vector2(vp.x - status_button.size.x - m, 200.0)
	# V5: potions above the joystick-side of the skill arc, bag under STAT.
	hp_button.position = c + Vector2(-300.0, -120.0) - hp_button.size * 0.5
	mp_button.position = c + Vector2(-220.0, -200.0) - mp_button.size * 0.5
	pick_button.position = c + Vector2(-400.0, -60.0) - pick_button.size * 0.5
	bag_button.position = Vector2(vp.x - bag_button.size.x - m, 290.0)
	quest_button.position = Vector2(vp.x - quest_button.size.x - m - 90.0, 290.0)


func bind(p: Node, h: Node = null) -> void:
	player = p
	hud = h
	joystick.moved.connect(func(v: Vector2): player.call(&"set_virtual_move", v))
	run_button.toggled.connect(func(on: bool): player.call(&"set_run", on))
	var combat := p.get_node(^"Combat")
	attack_button.pressed.connect(func(): combat.call(&"attack_pressed"))
	target_button.pressed.connect(func(): combat.call(&"target_nearest"))
	if hud != null:
		status_button.pressed.connect(func(): hud.call(&"toggle_status"))
	hp_button.pressed.connect(func(): combat.call(&"use_potion_quick", 0))
	mp_button.pressed.connect(func(): combat.call(&"use_potion_quick", 1))
	pick_button.pressed.connect(func(): combat.call(&"pickup_nearest"))
	bag_button.pressed.connect(func():
		var ui := get_tree().get_first_node_in_group(&"inventory_ui")
		if ui: ui.call(&"toggle"))
	quest_button.pressed.connect(func():
		var qui := get_tree().get_first_node_in_group(&"quest_ui")
		if qui: qui.call(&"toggle"))
	inventory = p.get_node_or_null(^"Inventory")
	skills = p.get_node_or_null(^"Skills")
	for i in skill_buttons.size():
		var idx := i
		skill_buttons[i].pressed.connect(func(): if skills: skills.call(&"use_slot", idx))
	if skills != null:
		skills.connect(&"skills_changed", _refresh_skill_labels)
		_refresh_skill_labels()
	if visible:
		player.set(&"legacy_touch_stick", false)
		if hud != null:
			hud.call(&"set_hotbar_visible", false)


func _refresh_skill_labels() -> void:
	for i in skill_buttons.size():
		var sk = skills.call(&"get_slot", i)
		var b = skill_buttons[i]
		b.text = sk.short_label if sk else "-"
		b.tint = sk.color if sk else Color(0.86, 0.69, 0.32)
		b.queue_redraw()


func _process(_delta: float) -> void:
	if not visible or skills == null:
		return
	if inventory != null:
		for i in 2:
			var b: TButton = hp_button if i == 0 else mp_button
			var n: int = inventory.call(&"quick_count", i)
			var t := ("HP %d" if i == 0 else "MP %d") % n
			if b.text != t:
				b.text = t
				b.queue_redraw()
			var idx: int = inventory.call(&"quick_index", i)
			var it: Resource = inventory.call(&"get_item_at", idx) if idx >= 0 else null
			b.call(&"set_cooldown", inventory.call(&"cooldown_ratio", it.item_type) if it else 0.0, inventory.call(&"cooldown_left", it.item_type) if it else 0.0)
	for i in skill_buttons.size():
		var sk = skills.call(&"get_slot", i)
		if sk != null:
			skill_buttons[i].call(&"set_cooldown", skills.call(&"cooldown_ratio", sk.id), skills.call(&"cooldown_left", sk.id))


func set_shown(on: bool) -> void:
	visible = on
	if hud != null:
		hud.call(&"set_hotbar_visible", not on)
	if player != null:
		player.set(&"legacy_touch_stick", not on)
		if not on:
			player.call(&"set_virtual_move", Vector2.ZERO)
