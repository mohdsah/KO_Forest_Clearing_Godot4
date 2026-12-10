class_name ItemSlotView
extends Control
## V5: one square item slot (inventory, equipment, shop, quick potion).
## Draws the procedural icon, rarity border, quantity, selection and an
## optional cooldown sweep. Works with mouse and touch (emulated clicks).

signal clicked(view: ItemSlotView)
signal double_clicked(view: ItemSlotView)
signal hovered(view: ItemSlotView)

const Icons = preload("res://characters/items/item_icons.gd")
const Style = preload("res://ui/hud/medieval_style.gd")

var index := -1
var item: Resource
var qty := 0
var selected := false
var placeholder := ""          # e.g. "Ring 1" on empty equipment slots
var hotkey := ""
var cooldown_ratio := 0.0
var dimmed := false            # e.g. not usable by this class
var slot_size := 84.0


func _ready() -> void:
	custom_minimum_size = Vector2(slot_size, slot_size)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(func(): hovered.emit(self))


func set_item(it: Resource, q := 1) -> void:
	item = it
	qty = q
	queue_redraw()


func set_selected(on: bool) -> void:
	if on != selected:
		selected = on
		queue_redraw()


func set_cooldown(r: float) -> void:
	if not is_equal_approx(r, cooldown_ratio):
		cooldown_ratio = r
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		if mb.double_click:
			double_clicked.emit(self)
		else:
			clicked.emit(self)
		accept_event()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.06, 0.045, 0.03, 0.95))
	var font := get_theme_default_font()
	if item != null:
		var tex: Texture2D = Icons.get_icon(item)
		if tex != null:
			draw_texture_rect(tex, r.grow(-4), false, Color(1, 1, 1, 0.45) if dimmed else Color.WHITE)
		if qty > 1:
			var t := str(qty)
			var fs := int(size.y * 0.24)
			var ts := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			var pos := Vector2(size.x - ts.x - 5, size.y - 6)
			draw_string_outline(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color.BLACK)
			draw_string(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	elif placeholder != "":
		var fs2 := int(size.y * 0.15)
		var ts2 := font.get_string_size(placeholder, HORIZONTAL_ALIGNMENT_CENTER, size.x - 6, fs2)
		draw_string(font, Vector2(3, (size.y + ts2.y * 0.6) * 0.5), placeholder, HORIZONTAL_ALIGNMENT_CENTER, size.x - 6, fs2, Color(0.75, 0.68, 0.52, 0.6))
	if cooldown_ratio > 0.0:
		draw_rect(Rect2(0, size.y * (1.0 - cooldown_ratio), size.x, size.y * cooldown_ratio), Color(0, 0, 0, 0.6))
	var border: Color = item.rarity_color() if item != null else Style.GOLD_DARK
	draw_rect(r, border, false, 2.0 if item == null or item.rarity == 0 else 3.0)
	if selected:
		draw_rect(r.grow(-1), Color(1.0, 0.95, 0.5), false, 4.0)
	if hotkey != "":
		draw_string_outline(font, Vector2(5, 16), hotkey, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color.BLACK)
		draw_string(font, Vector2(5, 16), hotkey, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Style.PARCHMENT)
