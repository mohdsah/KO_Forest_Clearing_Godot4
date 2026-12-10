class_name MedievalStyle
extends RefCounted
## Shared medieval-fantasy UI styling (dark wood panels, gold trim). No textures.

const GOLD := Color(0.86, 0.69, 0.32)
const GOLD_DARK := Color(0.55, 0.42, 0.18)
const PARCHMENT := Color(0.95, 0.89, 0.74)
const PANEL_BG := Color(0.1, 0.075, 0.05, 0.88)
const HP_COLOR := Color(0.78, 0.13, 0.12)
const MP_COLOR := Color(0.16, 0.36, 0.82)
const EXP_COLOR := Color(0.88, 0.72, 0.2)


static func panel_style(bg := PANEL_BG, border := GOLD_DARK, radius := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(10)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 4
	return s


static func panel(min_size := Vector2.ZERO) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", panel_style())
	p.custom_minimum_size = min_size
	return p


static func label(text := "", size := 16, color := PARCHMENT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override(&"outline_size", 4)
	return l


## Bar = ProgressBar with gold frame + centred value text.
static func bar(fill: Color, height := 20.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, height)
	b.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.03, 0.02, 0.9)
	bg.border_color = GOLD_DARK
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(3)
	fg.border_color = fill.lightened(0.3)
	fg.border_width_top = 1
	b.add_theme_stylebox_override(&"background", bg)
	b.add_theme_stylebox_override(&"fill", fg)
	var t := label("", int(height * 0.68))
	t.name = "Text"
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(t)
	return b


static func set_bar(b: ProgressBar, value: float, maximum: float, text: String) -> void:
	b.max_value = maxf(maximum, 0.001)
	b.value = value
	(b.get_node(^"Text") as Label).text = text


static func button(text: String, size := 16) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.add_theme_font_size_override(&"font_size", size)
	btn.add_theme_color_override(&"font_color", PARCHMENT)
	var n := panel_style(Color(0.22, 0.15, 0.08, 0.95), GOLD_DARK, 4)
	n.set_content_margin_all(6)
	var h := panel_style(Color(0.32, 0.22, 0.1, 0.95), GOLD, 4)
	h.set_content_margin_all(6)
	btn.add_theme_stylebox_override(&"normal", n)
	btn.add_theme_stylebox_override(&"hover", h)
	btn.add_theme_stylebox_override(&"pressed", h)
	btn.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	# V5: visible (dimmed) frame for disabled buttons.
	var d := panel_style(Color(0.12, 0.09, 0.06, 0.85), Color(0.35, 0.28, 0.16), 4)
	d.set_content_margin_all(6)
	btn.add_theme_stylebox_override(&"disabled", d)
	btn.add_theme_color_override(&"font_disabled_color", Color(0.6, 0.55, 0.45))
	return btn
