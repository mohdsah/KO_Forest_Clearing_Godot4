extends CanvasLayer
## FPS / draw calls / primitives / quality overlay for performance tuning.

var _forest   # ForestMap
var _label: Label
var _accum := 0.0


func _ready() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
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


func bind(forest: Node) -> void:
	_forest = forest


var _player: Node


func bind_player(p: Node) -> void:
	_player = p


func _combat_line() -> String:
	if _player == null:
		return ""
	var hp := _player.get_node_or_null(^"Health")
	var combat := _player.get_node_or_null(^"Combat")
	var line := ""
	if hp != null:
		line = "HP %d/%d" % [int(hp.get(&"health")), int(hp.get(&"max_health"))]
		if hp.get(&"is_dead"):
			line += " (dead - respawning)"
	if combat != null:
		line += "   EXP %d" % int(combat.get(&"experience"))
		var t = combat.get(&"target")
		if t != null and is_instance_valid(t):
			var th = t.get_node_or_null(^"Health")
			var ai = t.get_node_or_null(^"AI")
			line += "   |   Target: %s  %d/%d  [%s]" % [t.call(&"get_display_name"),
				int(th.get(&"health")) if th else 0, int(th.get(&"max_health")) if th else 0,
				ai.call(&"state_name") if ai else "?"]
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
	_label.text = "\n".join([
		"Forest Clearing  |  quality %s  |  map %s" % [q, ready_text],
		"FPS %d   draw calls %d   primitives %dk" % [
			Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)],
		_combat_line(),
		"WASD move · Shift run · Space jump · LMB click-move · RMB orbit · wheel zoom",
		"Click/tap monster = target + auto-attack · Tab nearest · Esc clear",
		"1/2/3 quality LOW/MED/HIGH · F4 spawn-zone debug · F3 hide HUD"])
