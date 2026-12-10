class_name TouchActionButton
extends Control
## Round on-screen button (multi-touch safe). `toggle` mode keeps state.

signal pressed
signal toggled(on: bool)

@export var text := "ATK"
@export var radius := 56.0
@export var toggle := false
@export var font_size := 22

var is_on := false
## V4: 0..1 dark cooldown sweep + seconds text.
var cooldown_ratio := 0.0
var cooldown_left := 0.0
var tint := Color(0.86, 0.69, 0.32)
var _index := -2


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(radius, radius) * 2.0
	size = custom_minimum_size


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var t := event as InputEventScreenTouch
	if t != null:
		if t.pressed and _index == -2 and _hit(t.position):
			_index = t.index
			_fire()
			get_viewport().set_input_as_handled()
		elif not t.pressed and t.index == _index:
			_index = -2
			queue_redraw()
			get_viewport().set_input_as_handled()
		return
	var d := event as InputEventScreenDrag
	if d != null and d.index == _index:
		get_viewport().set_input_as_handled()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed and _hit(mb.position):
			_index = -1
			_fire()
			get_viewport().set_input_as_handled()
		elif not mb.pressed and _index == -1:
			_index = -2
			queue_redraw()


func _hit(screen_pos: Vector2) -> bool:
	var local := get_global_transform_with_canvas().affine_inverse() * screen_pos
	return local.distance_to(size * 0.5) <= radius


func _fire() -> void:
	if toggle:
		is_on = not is_on
		toggled.emit(is_on)
	pressed.emit()
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var active := _index != -2 or (toggle and is_on)
	draw_circle(c, radius, Color(0.32, 0.2, 0.08, 0.75) if active else Color(0.1, 0.07, 0.04, 0.6))
	if cooldown_ratio > 0.0:
		var pts := PackedVector2Array([c])
		for i in 33:
			var a := -PI * 0.5 + TAU * cooldown_ratio * float(i) / 32.0
			pts.append(c + Vector2(cos(a), sin(a)) * radius)
		draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
	draw_arc(c, radius, 0, TAU, 40, Color(tint, 0.95), 3.0, true)
	var font := get_theme_default_font()
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var label := text if cooldown_ratio <= 0.0 else "%.0f" % ceil(cooldown_left)
	ts = font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	draw_string(font, c - Vector2(ts.x * 0.5, -ts.y * 0.3), label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, Color(0.95, 0.89, 0.74))


func set_cooldown(ratio: float, left: float) -> void:
	if not is_equal_approx(ratio, cooldown_ratio):
		cooldown_ratio = ratio
		cooldown_left = left
		queue_redraw()
