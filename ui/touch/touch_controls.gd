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
var _root: Control


func _ready() -> void:
	layer = 6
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
	run_button.position = attack_button.position + Vector2(-run_button.size.x - 24.0, 30.0)
	target_button.position = attack_button.position + Vector2(10.0, -target_button.size.y - 24.0)
	status_button.position = Vector2(vp.x - status_button.size.x - m, 250.0)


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
	if visible:
		player.set(&"legacy_touch_stick", false)


func set_shown(on: bool) -> void:
	visible = on
	if player != null:
		player.set(&"legacy_touch_stick", not on)
		if not on:
			player.call(&"set_virtual_move", Vector2.ZERO)
