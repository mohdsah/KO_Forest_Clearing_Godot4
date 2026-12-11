class_name DialogueManager
extends CanvasLayer
## V6: NPC dialogue (logic + window). open(npc, player) builds pages from the
## NPC data and the player's quest state:
##   main page: talk-objective lines + greeting, then choices:
##     "?" Complete <quest>   (ready, handed in to this NPC)
##     "!" <quest>            (available from this NPC) -> offer: Accept / Decline
##     <quest> (in progress)  -> progress + objectives
##     <quest> (requires Lv X) (shown, disabled)
##     Trade                  (NPCs with a shop)
##     Goodbye
## A page has one or more lines (Prev / Next) and the choices appear on the
## last line. Keys: Space/Enter next, Left/Backspace previous, 1-9 choose,
## Esc close. Mouse and touch use the buttons (large, 60 px).

signal opened(npc: Node)
signal closed
signal choice_made(action: String, quest_id: String)

const Style = preload("res://ui/hud/medieval_style.gd")
const QDb = preload("res://characters/quests/quest_database.gd")
const ItemDb = preload("res://characters/equipment/item_database.gd")

var npc: Node = null
var player: Node = null
var quests: Node = null
## Current page: {"speaker": String, "lines": PackedStringArray, "choices": [{"text", "action", "quest", "disabled"}]}
var page: Dictionary = {}
var line_index := 0

var _panel: PanelContainer
var _name: Label
var _text: Label
var _counter: Label
var _prev: Button
var _next: Button
var _choices: VBoxContainer
var _touch_was_visible := false


func _ready() -> void:
	layer = 16
	add_to_group(&"dialogue_manager")
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_panel = Style.panel(Vector2(980, 0))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	_name = Style.label("", 26, Style.GOLD)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_name)
	_counter = Style.label("", 16, Color(0.75, 0.7, 0.6))
	head.add_child(_counter)
	var x := Style.button("X", 22)
	x.custom_minimum_size = Vector2(60, 52)
	x.pressed.connect(close)
	head.add_child(x)
	v.add_child(head)
	_text = Style.label("", 21)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(940, 84)
	v.add_child(_text)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override(&"separation", 10)
	_prev = Style.button("< Back", 18)
	_prev.custom_minimum_size = Vector2(140, 56)
	_prev.pressed.connect(prev_line)
	nav.add_child(_prev)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.add_child(sp)
	_next = Style.button("Next >", 18)
	_next.custom_minimum_size = Vector2(140, 56)
	_next.pressed.connect(next_line)
	nav.add_child(_next)
	v.add_child(nav)
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override(&"separation", 6)
	v.add_child(_choices)
	visible = false
	get_viewport().size_changed.connect(_layout)


func is_open() -> bool:
	return visible


# ------------------------------------------------------------------ flow
func open(p_npc: Node, p_player: Node) -> void:
	npc = p_npc
	player = p_player
	quests = player.get_node_or_null(^"Quests")
	var was_open := visible
	visible = true
	if not was_open:
		player.set(&"input_locked", true)
		var touch := get_tree().get_first_node_in_group(&"touch_controls")
		if touch != null:
			_touch_was_visible = touch.visible
			touch.visible = false
	show_main_page()
	opened.emit(npc)


func close() -> void:
	if not visible:
		return
	visible = false
	if player != null:
		player.set(&"input_locked", false)
	var touch := get_tree().get_first_node_in_group(&"touch_controls")
	if touch != null and _touch_was_visible:
		touch.visible = true
	npc = null
	closed.emit()


func _npc_data() -> Resource:
	return npc.get(&"data") if npc != null else null


func _npc_id() -> String:
	return String(npc.get(&"npc_id")) if npc != null else ""


func show_main_page() -> void:
	var lines := PackedStringArray()
	if quests != null and quests.has_meta(&"last_talk_lines"):
		lines.append_array(quests.get_meta(&"last_talk_lines"))
		quests.remove_meta(&"last_talk_lines")
	var d := _npc_data()
	if d != null:
		lines.append_array(d.greeting)
	if lines.is_empty():
		lines.append("...")
	var choices: Array = []
	var nid := _npc_id()
	if quests != null:
		for qid in QDb.ORDER:
			var q: Resource = QDb.get_quest(qid)
			var st: String = quests.call(&"get_state", qid)
			if st == "ready" and q.turn_in_npc() == nid:
				choices.append({"text": "? Complete: " + q.title, "action": "turn_in_offer", "quest": qid})
		for qid in quests.call(&"offered_by", nid):
			var q: Resource = QDb.get_quest(qid)
			if quests.call(&"can_accept", qid) == "level":
				choices.append({"text": "%s  (requires level %d)" % [q.title, q.required_level], "action": "", "quest": qid, "disabled": true})
			else:
				choices.append({"text": "! " + q.title, "action": "offer", "quest": qid})
		for qid in QDb.ORDER:
			var q: Resource = QDb.get_quest(qid)
			if quests.call(&"get_state", qid) == "active" and q.turn_in_npc() == nid:
				choices.append({"text": q.title + "  (in progress)", "action": "progress", "quest": qid})
	if npc != null and not (npc.get(&"stock") as PackedStringArray).is_empty():
		choices.append({"text": "Trade", "action": "trade", "quest": ""})
	choices.append({"text": "Goodbye", "action": "close", "quest": ""})
	_set_page(String(npc.call(&"display_name")) if npc != null else "", lines, choices)


func _set_page(speaker: String, lines: PackedStringArray, choices: Array) -> void:
	page = {"speaker": speaker, "lines": lines, "choices": choices}
	line_index = 0
	_refresh()


func next_line() -> void:
	if line_index < page["lines"].size() - 1:
		line_index += 1
		_refresh()


func prev_line() -> void:
	if line_index > 0:
		line_index -= 1
		_refresh()


func at_last_line() -> bool:
	return line_index >= page["lines"].size() - 1


## Choice buttons currently shown (only on the last line).
func current_choices() -> Array:
	return page.get("choices", []) if at_last_line() else []


func choose(index: int) -> void:
	var ch := current_choices()
	if index < 0 or index >= ch.size() or ch[index].get("disabled", false):
		return
	var c: Dictionary = ch[index]
	_do(str(c.get("action", "")), str(c.get("quest", "")))


## Choose by action name (tests / shortcuts). Returns false if not offered.
func choose_action(action: String, qid := "") -> bool:
	var ch := current_choices()
	for i in ch.size():
		if ch[i].get("action", "") == action and (qid == "" or ch[i].get("quest", "") == qid) and not ch[i].get("disabled", false):
			choose(i)
			return true
	return false


func _do(action: String, qid: String) -> void:
	choice_made.emit(action, qid)
	var speaker := String(npc.call(&"display_name")) if npc != null else ""
	var q: Resource = QDb.get_quest(qid) if qid != "" else null
	match action:
		"close":
			close()
		"back":
			show_main_page()
		"trade":
			var n := npc
			close()
			n.call(&"open_shop")
		"offer":
			var lines := PackedStringArray(q.offer_text)
			lines.append(_quest_summary(q))
			_set_page(speaker, lines, [
				{"text": "Accept", "action": "accept", "quest": qid},
				{"text": "Decline", "action": "decline", "quest": qid}])
		"accept":
			var r: String = quests.call(&"accept", qid)
			var msg := "Thank you. Come back to %s when it is done." % QDb.npc_name(q.turn_in_npc()) if r == "ok" else _why(r)
			_set_page(speaker, PackedStringArray([msg]), [{"text": "Back", "action": "back", "quest": ""}, {"text": "Goodbye", "action": "close", "quest": ""}])
		"decline":
			quests.call(&"decline", qid)
			_set_page(speaker, PackedStringArray(["Perhaps another time, then."]), [{"text": "Back", "action": "back", "quest": ""}, {"text": "Goodbye", "action": "close", "quest": ""}])
		"progress":
			var lines := PackedStringArray([q.progress_text])
			var obj := PackedStringArray()
			for i in q.objectives.size():
				obj.append("•  " + String(quests.call(&"objective_text", qid, i)))
			lines.append("\n".join(obj))
			_set_page(speaker, lines, [{"text": "Abandon quest", "action": "abandon", "quest": qid}, {"text": "Back", "action": "back", "quest": ""}])
		"abandon":
			quests.call(&"abandon", qid)
			show_main_page()
		"turn_in_offer":
			var lines := PackedStringArray(q.complete_text)
			lines.append("Rewards: " + _reward_text(q))
			_set_page(speaker, lines, [{"text": "Complete quest", "action": "turn_in", "quest": qid}, {"text": "Not yet", "action": "back", "quest": ""}])
		"turn_in":
			var res: Dictionary = quests.call(&"turn_in", qid, _npc_id())
			var text := "Quest complete! Rewards: " + _reward_text(q)
			if res.get("result") != "ok":
				text = _why(str(res.get("result")))
			elif int(res.get("pending", 0)) > 0:
				text += "\nYour bag is full - %d item(s) are kept as pending rewards. Claim them in the Quest window (L)." % int(res["pending"])
			_set_page(speaker, PackedStringArray([text]), [{"text": "Back", "action": "back", "quest": ""}, {"text": "Goodbye", "action": "close", "quest": ""}])


func _why(r: String) -> String:
	return {"level": "You are not experienced enough yet.", "prereq": "Help with my earlier request first.", "active": "You are already on that task.",
		"done": "You have already done this for us.", "not_ready": "You are not finished yet.", "missing_items": "You do not have everything I asked for.",
		"wrong_npc": "That is not for me.", "not_active": "You are not on that task."}.get(r, r)


func _quest_summary(q: Resource) -> String:
	var obj := PackedStringArray()
	for o in q.objectives:
		obj.append("•  " + str(o.get("text", "")))
	return "%s\n%s\nRewards: %s" % [q.description, "\n".join(obj), _reward_text(q)]


func _reward_text(q: Resource) -> String:
	var parts := PackedStringArray()
	if q.reward_exp > 0:
		parts.append("%d EXP" % q.reward_exp)
	if q.reward_gold > 0:
		parts.append("%d gold" % q.reward_gold)
	var cid := String(player.get_node(^"Attributes").call(&"get_class_id")) if player != null else ""
	for r in q.rewards_for(cid):
		var it: Resource = ItemDb.get_item(r["id"])
		if it != null:
			parts.append("%s%s" % [it.display_name, " x%d" % r["qty"] if int(r["qty"]) > 1 else ""])
	return ", ".join(parts) if not parts.is_empty() else "-"


# ------------------------------------------------------------------- view
func _refresh() -> void:
	var lines: PackedStringArray = page.get("lines", PackedStringArray())
	_name.text = page.get("speaker", "")
	_text.text = lines[line_index] if line_index < lines.size() else ""
	_counter.text = "%d / %d" % [line_index + 1, lines.size()] if lines.size() > 1 else ""
	_prev.disabled = line_index == 0
	_prev.visible = lines.size() > 1
	_next.visible = not at_last_line()
	for c in _choices.get_children():
		_choices.remove_child(c)
		c.queue_free()
	var ch := current_choices()
	for i in ch.size():
		var b := Style.button("%d.  %s" % [i + 1, ch[i]["text"]], 19)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 54)
		b.disabled = ch[i].get("disabled", false)
		var idx := i
		b.pressed.connect(func(): choose(idx))
		_choices.add_child(b)
	_layout()


func _layout() -> void:
	if _panel == null:
		return
	var vp := get_viewport().get_visible_rect().size
	_panel.reset_size()
	var sz := _panel.get_combined_minimum_size()
	var s := minf(1.0, minf((vp.x - 20.0) / sz.x, (vp.y * 0.62) / sz.y))
	_panel.scale = Vector2(s, s)
	_panel.position = Vector2((vp.x - sz.x * s) * 0.5, vp.y - sz.y * s - 24.0).floor()


## _input (not _unhandled_input) so number keys pick choices instead of
## firing skills while the dialogue is open.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_ESCAPE:
			close()
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT:
			next_line()
		KEY_LEFT, KEY_BACKSPACE:
			prev_line()
		_:
			if k.keycode >= KEY_1 and k.keycode <= KEY_9:
				choose(k.keycode - KEY_1)
			else:
				return
	get_viewport().set_input_as_handled()
