extends CanvasLayer
## FPS / draw calls / primitives / quality overlay for performance tuning.

var _forest   # ForestMap
var _label: Label
var _accum := 0.0
## Compact = FPS/quality only (default on touch devices; follows the touch UI).
var compact := false


func _ready() -> void:
	var panel := PanelContainer.new()
	# V3: top-right, the character HUD owns the top-left corner.
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_top = 12
	panel.offset_right = -12
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.04, 0.6)
	style.set_content_margin_all(10)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override(&"panel", style)
	_label = Label.new()
	_label.add_theme_font_size_override(&"font_size", 14)
	_label.add_theme_color_override(&"font_color", Color(0.96, 0.9, 0.75))
	panel.add_child(_label)
	add_child(panel)
	compact = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")


func bind(forest: Node) -> void:
	_forest = forest


var _player: Node


func bind_player(p: Node) -> void:
	_player = p


func _combat_line() -> String:
	if _player == null:
		return ""
	var combat := _player.get_node_or_null(^"Combat")
	var anim := _player.get_node_or_null(^"Animator")
	var line := "Anim: %s" % (anim.call(&"state_name") if anim else "?")
	if combat != null:
		var t = combat.get(&"target")
		if t != null and is_instance_valid(t):
			var ai = t.get_node_or_null(^"AI")
			line += "   |   Target AI: %s" % (ai.call(&"state_name") if ai else "?")
	return line


func _process(delta: float) -> void:
	_accum += delta
	if _accum < 0.25:
		return
	_accum = 0.0
	var q := "?"
	var ready_text := "baking navmesh..."
	if _forest != null and _forest.config != null:
		q = ForestConfig.quality_name(_forest.config.quality)
		if _forest.is_map_ready:
			ready_text = "ready"
	var lines := [
		"Forest Clearing  |  quality %s  |  map %s" % [q, ready_text],
		"FPS %d   draw calls %d   primitives %dk" % [
			Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)]]
	# On touch screens the keyboard help is useless and would cover the STAT
	# button, so only the quality/FPS lines are shown there.
	if not compact:
		lines.append_array([_combat_line(),
			"WASD move · Shift run · Space jump",
			"LMB click-move · RMB orbit · wheel zoom",
			"Click monster = target (again = attack)",
			"Tab cycle · F attack · 1/2/3 skills",
			"R walk/run · C status · F6 touch UI",
			"F7/F8/F9 quality · F4 zones · F3 hide"])
	_label.text = "\n".join(lines)
