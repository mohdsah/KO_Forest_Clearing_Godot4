class_name SkillSlot
extends Control
## Desktop hotbar slot: skill colour, short label, hotkey, cooldown sweep.
## Click = use. (Touch uses TouchActionButton around ATK instead.)

signal activated(slot: int)

var slot := 0
var skill: Resource
var cooldown_ratio := 0.0
var cooldown_left := 0.0
var hotkey := "1"


func _ready() -> void:
	custom_minimum_size = Vector2(64, 64)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = ""


func set_skill(s: Resource) -> void:
	skill = s
	tooltip_text = "%s\n%s\n%s" % [s.display_name, s.description, s.summary()] if s else ""
	queue_redraw()


func set_cooldown(ratio: float, left: float) -> void:
	if not is_equal_approx(ratio, cooldown_ratio):
		cooldown_ratio = ratio
		cooldown_left = left
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		activated.emit(slot)
		accept_event()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.08, 0.06, 0.04, 0.9))
	var font := get_theme_default_font()
	if skill != null:
		draw_rect(r.grow(-5), Color(skill.color, 0.35))
	if skill != null and cooldown_ratio <= 0.0:
		var t: String = skill.short_label
		var ts := font.get_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, 22)
		draw_string(font, Vector2((size.x - ts.x) * 0.5, size.y * 0.62), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.98, 0.94, 0.82))
	if cooldown_ratio > 0.0:
		var c := size * 0.5
		var pts := PackedVector2Array([c])
		var a0 := -PI * 0.5
		for i in 25:
			var a := a0 + TAU * cooldown_ratio * float(i) / 24.0
			pts.append(c + Vector2(cos(a), sin(a)) * size.length())
		draw_colored_polygon(_clip(pts), Color(0, 0, 0, 0.6))
		var txt := "%.0f" % ceil(cooldown_left)
		var ts2 := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 20)
		draw_string(font, Vector2((size.x - ts2.x) * 0.5, size.y * 0.62), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	draw_rect(r, Color(0.86, 0.69, 0.32), false, 2.0)
	draw_string(font, Vector2(5, 15), hotkey, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.89, 0.74))


func _clip(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(clampf(p.x, 0.0, size.x), clampf(p.y, 0.0, size.y)))
	return out
