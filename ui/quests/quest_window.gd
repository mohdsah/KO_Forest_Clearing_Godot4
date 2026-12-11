class_name QuestWindow
extends CanvasLayer
## V6: quest log - tabs Available / Active / Completed, quest list, details
## (giver, description, objective progress, reward preview with item icons),
## Abandon, and Claim for rewards that did not fit into a full bag.
## L or J toggles, Esc / X closes. Touch friendly (56-60 px buttons).

const Style = preload("res://ui/hud/medieval_style.gd")
const QDb = preload("res://characters/quests/quest_database.gd")
const ItemDb = preload("res://characters/equipment/item_database.gd")
const SlotView = preload("res://ui/inventory/item_slot.gd")

var player: Node
var quests: Node
var hud: Node
var tab := "active"
var selected := ""

var _frame: PanelContainer
var _tabs := {}
var _list: VBoxContainer
var _title: Label
var _meta: Label
var _desc: Label
var _objectives: Label
var _rewards: HBoxContainer
var _reward_text: Label
var _abandon: Button
var _claim: Button


func _ready() -> void:
	layer = 15
	add_to_group(&"quest_ui")
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_frame = Style.panel(Vector2(1280, 720))
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	_frame.add_child(v)
	var head := HBoxContainer.new()
	var t := Style.label("Quests", 28, Style.GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_claim = Style.button("Claim rewards", 18)
	_claim.custom_minimum_size = Vector2(220, 52)
	_claim.pressed.connect(func(): if quests: quests.call(&"claim_pending"))
	head.add_child(_claim)
	var x := Style.button("X", 22)
	x.custom_minimum_size = Vector2(60, 52)
	x.pressed.connect(close)
	head.add_child(x)
	v.add_child(head)
	var body := HBoxContainer.new()
	body.add_theme_constant_override(&"separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(420, 0)
	left.add_theme_constant_override(&"separation", 8)
	body.add_child(left)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override(&"separation", 6)
	for id in ["available", "active", "completed"]:
		var b := Style.button(id.capitalize(), 18)
		b.custom_minimum_size = Vector2(134, 56)
		b.toggle_mode = true
		var tid: String = id
		b.pressed.connect(func(): set_tab(tid))
		tabs.add_child(b)
		_tabs[id] = b
	left.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 6)
	scroll.add_child(_list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override(&"separation", 8)
	body.add_child(right)
	_title = Style.label("", 26, Style.GOLD)
	right.add_child(_title)
	_meta = Style.label("", 16, Color(0.75, 0.85, 1.0))
	right.add_child(_meta)
	_desc = Style.label("", 18)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(780, 0)
	right.add_child(_desc)
	right.add_child(Style.label("Objectives", 20, Style.GOLD))
	_objectives = Style.label("", 18)
	_objectives.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objectives.custom_minimum_size = Vector2(780, 0)
	right.add_child(_objectives)
	right.add_child(Style.label("Rewards", 20, Style.GOLD))
	_reward_text = Style.label("", 18, Color(1.0, 0.84, 0.35))
	right.add_child(_reward_text)
	_rewards = HBoxContainer.new()
	_rewards.add_theme_constant_override(&"separation", 8)
	right.add_child(_rewards)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(sp)
	_abandon = Style.button("Abandon quest", 18)
	_abandon.custom_minimum_size = Vector2(220, 56)
	_abandon.pressed.connect(func(): if quests and selected != "": quests.call(&"abandon", selected))
	right.add_child(_abandon)
	visible = false
	get_viewport().size_changed.connect(_layout)


func bind(p: Node, h: Node = null) -> void:
	player = p
	hud = h
	quests = p.get_node(^"Quests")
	quests.connect(&"changed", _refresh)


func open() -> void:
	if not visible:
		var touch := get_tree().get_first_node_in_group(&"touch_controls")
		if touch != null:
			set_meta(&"touch_was_visible", touch.visible)
			touch.visible = false
	visible = true
	if selected == "" and not quests.call(&"active_ids").is_empty():
		tab = "active"
	_refresh()
	_layout()


func close() -> void:
	if visible and get_meta(&"touch_was_visible", false):
		var touch := get_tree().get_first_node_in_group(&"touch_controls")
		if touch != null:
			touch.visible = true
	set_meta(&"touch_was_visible", false)
	visible = false


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func set_tab(t: String) -> void:
	tab = t
	selected = ""
	_refresh()


func select(qid: String) -> void:
	selected = qid
	_refresh()


func list_ids() -> Array:
	if quests == null:
		return []
	match tab:
		"available":
			return quests.call(&"available_ids")
		"completed":
			return quests.call(&"completed_ids")
	return quests.call(&"active_ids")


func _refresh() -> void:
	if quests == null or not visible:
		return
	for id in _tabs:
		_tabs[id].button_pressed = id == tab
	var ids := list_ids()
	if selected != "" and not ids.has(selected):
		selected = ""
	if selected == "" and not ids.is_empty():
		selected = ids[0]
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for qid in ids:
		var q: Resource = QDb.get_quest(qid)
		var st: String = quests.call(&"get_state", qid)
		var label: String = q.title + ("   ✓ ready" if st == "ready" else "")
		if tab == "completed" and q.repeatable:
			label += "   x%d" % int(quests.get(&"completed")[qid])
		var b := Style.button(label, 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 56)
		b.toggle_mode = true
		b.button_pressed = qid == selected
		var id: String = qid
		b.pressed.connect(func(): select(id))
		_list.add_child(b)
	if ids.is_empty():
		_list.add_child(Style.label({"available": "No quests available right now.\nTalk to the villagers (\"!\" above their heads).", "active": "No active quests.", "completed": "Nothing completed yet."}[tab], 16))
	_show_details()
	var pend: int = quests.call(&"pending_count")
	_claim.visible = pend > 0
	_claim.text = "Claim rewards (%d)" % pend


func _show_details() -> void:
	for c in _rewards.get_children():
		_rewards.remove_child(c)
		c.queue_free()
	if selected == "":
		_title.text = ""
		_meta.text = ""
		_desc.text = ""
		_objectives.text = ""
		_reward_text.text = ""
		_abandon.visible = false
		return
	var q: Resource = QDb.get_quest(selected)
	var st: String = quests.call(&"get_state", selected)
	_title.text = q.title
	var meta := "Given by %s" % QDb.npc_name(q.giver_npc_id)
	if q.turn_in_npc() != q.giver_npc_id:
		meta += "  ·  hand in to %s" % QDb.npc_name(q.turn_in_npc())
	meta += "  ·  Level %d" % q.required_level
	if q.repeatable:
		meta += "  ·  Repeatable"
	meta += "  ·  " + {"available": "Available", "active": "In progress", "ready": "Complete - return to " + QDb.npc_name(q.turn_in_npc()), "done": "Completed", "locked": "Locked"}.get(st, st)
	_meta.text = meta
	_desc.text = q.description
	var obj := PackedStringArray()
	for i in q.objectives.size():
		if st in ["active", "ready"] or st == "done":
			obj.append("•  " + String(quests.call(&"objective_text", selected, i)))
		else:
			obj.append("•  " + str(q.objectives[i].get("text", "")))
	_objectives.text = "\n".join(obj)
	var parts := PackedStringArray()
	if q.reward_exp > 0:
		parts.append("%d EXP" % q.reward_exp)
	if q.reward_gold > 0:
		parts.append("%d gold" % q.reward_gold)
	_reward_text.text = "   ".join(parts)
	var cid := String(player.get_node(^"Attributes").call(&"get_class_id"))
	for r in q.rewards_for(cid):
		var sv := SlotView.new()
		sv.slot_size = 72.0
		sv.set_item(ItemDb.get_item(r["id"]), int(r["qty"]))
		var it: Resource = ItemDb.get_item(r["id"])
		sv.tooltip_text = it.display_name if it else ""
		_rewards.add_child(sv)
	_abandon.visible = st in ["active", "ready"]


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var sz := _frame.get_combined_minimum_size()
	var s := minf(1.0, minf((vp.x - 24.0) / sz.x, (vp.y - 24.0) / sz.y))
	_frame.scale = Vector2(s, s)
	_frame.position = ((vp - sz * s) * 0.5).floor()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"quest_log"):
		toggle()
		get_viewport().set_input_as_handled()
	elif visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
