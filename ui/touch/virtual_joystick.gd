class_name TouchJoystick
extends Control
## On-screen movement stick (multi-touch safe). Tracks its own finger index and
## consumes those events, so camera drags with another finger keep working.
## Also works with the mouse (desktop testing when touch UI is forced on).

signal moved(vector: Vector2)

@export var radius := 110.0
@export var knob_radius := 46.0
@export var dead_zone := 0.12

var vector := Vector2.ZERO
var _index := -2           # -2 = idle, -1 = mouse, >=0 = touch index
var _center := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(radius, radius) * 2.0
	size = custom_minimum_size


func _base_center() -> Vector2:
	return size * 0.5


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var t := event as InputEventScreenTouch
	if t != null:
		if t.pressed and _index == -2 and _hit(t.position):
			_index = t.index
			_update(t.position)
			get_viewport().set_input_as_handled()
		elif not t.pressed and t.index == _index:
			_release()
			get_viewport().set_input_as_handled()
		return
	var d := event as InputEventScreenDrag
	if d != null and d.index == _index:
		_update(d.position)
		get_viewport().set_input_as_handled()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed and _index == -2 and _hit(mb.position):
			_index = -1
			_update(mb.position)
			get_viewport().set_input_as_handled()
		elif not mb.pressed and _index == -1:
			_release()
			get_viewport().set_input_as_handled()
		return
	var mm := event as InputEventMouseMotion
	if mm != null and _index == -1:
		_update(mm.position)
		get_viewport().set_input_as_handled()


func _hit(screen_pos: Vector2) -> bool:
	var local := get_global_transform_with_canvas().affine_inverse() * screen_pos
	return local.distance_to(_base_center()) <= radius * 1.25


func _update(screen_pos: Vector2) -> void:
	var local := get_global_transform_with_canvas().affine_inverse() * screen_pos
	var v := (local - _base_center()) / radius
	v = v.limit_length(1.0)
	if v.length() < dead_zone:
		v = Vector2.ZERO
	vector = v
	moved.emit(vector)
	queue_redraw()


func _release() -> void:
	_index = -2
	vector = Vector2.ZERO
	moved.emit(vector)
	queue_redraw()


func is_active() -> bool:
	return _index != -2


func _draw() -> void:
	var c := _base_center()
	draw_circle(c, radius, Color(0.1, 0.07, 0.04, 0.45))
	draw_arc(c, radius, 0, TAU, 48, Color(0.86, 0.69, 0.32, 0.8), 3.0, true)
	draw_circle(c + vector * radius, knob_radius, Color(0.86, 0.69, 0.32, 0.55 if is_active() else 0.35))
	draw_arc(c + vector * radius, knob_radius, 0, TAU, 32, Color(0.95, 0.89, 0.74, 0.9), 2.0, true)
