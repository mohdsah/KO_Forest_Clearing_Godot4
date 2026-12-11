class_name CharacterHUD
extends CanvasLayer
## MMORPG HUD: player frame (name, level, class, HP/MP), EXP bar, target frame,
## character status panel (attributes, stat points, derived stats, equipment
## slots), level-up toast and death overlay. Responsive through anchors and the
## project's canvas_items stretch mode (desktop + Android).

const Style = preload("res://ui/hud/medieval_style.gd")
const Item = preload("res://characters/equipment/equipment_item.gd")
const Db = preload("res://characters/equipment/item_database.gd")
const Slot = preload("res://ui/hud/skill_slot.gd")
const ItemSlot = preload("res://ui/inventory/item_slot.gd")
const Icons = preload("res://characters/items/item_icons.gd")

signal inventory_requested
signal quests_requested
## V6: quest tracker (left, under the player frame) + Quests button.
const QDb = preload("res://characters/quests/quest_database.gd")
var quests: Node
var tracker: VBoxContainer
var quest_button: Button
## V5: quick potion slots (keys 4 / 5) + bag button + gold on the hotbar.
var potion_slots: Array = []
var inventory: Node
var gold_label: Label
var bag_button: Button

signal change_class_requested

var player: Node
var attributes: Node
var equipment: Node
var combat: Node

var _name: Label
var _level: Label
var _hp: ProgressBar
var _mp: ProgressBar
var _exp: ProgressBar
var _target_panel: PanelContainer
var _target_name: Label
var _target_hp: ProgressBar
var status_panel: PanelContainer
var _status_box: VBoxContainer
var _death: Label
var _toast: Label
var _toast_t := 0.0
# V4
var skills: Node
var hotbar: HBoxContainer
var slots: Array = []
var _log: VBoxContainer
var _cast_bar: ProgressBar
var _buffs: Label
var _target_status: Label
var _notice: Label
var _notice_t := 0.0
const LOG_LINES := 5


func _ready() -> void:
	layer = 5
	add_to_group(&"character_hud")
	_build_player_frame()
	_build_exp_bar()
	_build_target_frame()
	_build_status_panel()
	_death = Style.label("You have fallen... respawning", 34, Style.GOLD)
	_death.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_death.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_death.grow_vertical = Control.GROW_DIRECTION_BOTH
	_death.visible = false
	add_child(_death)
	_toast = Style.label("", 30, Style.GOLD)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 130
	_toast.visible = false
	add_child(_toast)
	_build_v4()


func bind(p: Node) -> void:
	player = p
	attributes = p.get_node(^"Attributes")
	equipment = p.get_node(^"Equipment")
	combat = p.get_node(^"Combat")
	attributes.connect(&"stats_changed", _refresh_all)
	attributes.connect(&"hp_changed", func(_h: float, _m: float): _refresh_bars())
	attributes.connect(&"mp_changed", func(_v: float, _m: float): _refresh_bars())
	attributes.connect(&"exp_changed", func(_e: int, _n: int): _refresh_bars())
	attributes.connect(&"level_changed", _on_level_up)
	attributes.connect(&"died", func(): _death.visible = true)
	attributes.connect(&"respawned", func(): _death.visible = false)
	equipment.connect(&"equipment_changed", func(_s: int, _i: Resource): _refresh_status())
	skills = p.get_node_or_null(^"Skills")
	if skills != null:
		skills.connect(&"skills_changed", _refresh_hotbar)
		_refresh_hotbar()
	attributes.connect(&"class_changed", func(_c: String): _refresh_all())
	quests = p.get_node_or_null(^"Quests")
	if quests != null:
		quests.connect(&"changed", refresh_tracker)
		quests.connect(&"notice", func(t: String): add_log(t, Color(1.0, 0.86, 0.45)))
		quests.connect(&"quest_ready", func(qid: String): toast("QUEST COMPLETE\n%s - return to %s" % [QDb.get_quest(qid).title, QDb.npc_name(QDb.get_quest(qid).turn_in_npc())]))
		quests.connect(&"quest_accepted", func(qid: String): toast("Quest accepted: %s" % QDb.get_quest(qid).title))
		quests.connect(&"quest_turned_in", func(qid: String): toast("Quest turned in: %s" % QDb.get_quest(qid).title))
		refresh_tracker()
	inventory = p.get_node_or_null(^"Inventory")
	if inventory != null:
		inventory.connect(&"gold_changed", func(g: int): gold_label.text = str(g))
		inventory.connect(&"inventory_full", func(_id: String): notify("Inventory full"))
		gold_label.text = str(inventory.get(&"gold"))
	var fb := get_tree().get_first_node_in_group(&"combat_feedback")
	if fb != null:
		fb.connect(&"logged", add_log)
	_refresh_all()


func toggle_status() -> void:
	status_panel.visible = not status_panel.visible
	if status_panel.visible:
		_refresh_status()


# ----------------------------------------------------------------- build
func _build_player_frame() -> void:
	var p := Style.panel(Vector2(360, 0))
	p.name = "PlayerFrame"
	p.position = Vector2(14, 14)
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 5)
	p.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_name = Style.label("Knight", 20, Style.GOLD)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_name)
	_level = Style.label("Lv 1", 18)
	top.add_child(_level)
	_hp = Style.bar(Style.HP_COLOR, 22)
	v.add_child(_hp)
	_mp = Style.bar(Style.MP_COLOR, 18)
	v.add_child(_mp)


func _build_exp_bar() -> void:
	_exp = Style.bar(Style.EXP_COLOR, 16)
	_exp.name = "ExpBar"
	_exp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_exp.offset_left = 8
	_exp.offset_right = -8
	_exp.offset_top = -22
	_exp.offset_bottom = -4
	add_child(_exp)


func _build_target_frame() -> void:
	_target_panel = Style.panel(Vector2(320, 0))
	_target_panel.name = "TargetFrame"
	_target_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_target_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_target_panel.offset_top = 14
	add_child(_target_panel)
	var v := VBoxContainer.new()
	_target_panel.add_child(v)
	_target_name = Style.label("", 18, Color(1.0, 0.5, 0.42))
	_target_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_target_name)
	_target_hp = Style.bar(Style.HP_COLOR, 18)
	v.add_child(_target_hp)
	_target_panel.visible = false


func _build_status_panel() -> void:
	status_panel = Style.panel(Vector2(400, 0))
	status_panel.name = "StatusPanel"
	# Below the player frame, above the touch joystick (bottom-left).
	status_panel.position = Vector2(14, 128)
	status_panel.visible = false
	add_child(status_panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(380, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	status_panel.add_child(scroll)
	_status_box = VBoxContainer.new()
	_status_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_box.add_theme_constant_override(&"separation", 6)
	scroll.add_child(_status_box)


# --------------------------------------------------------------- refresh
func _refresh_all() -> void:
	_refresh_bars()
	if status_panel.visible:
		_refresh_status()


func _refresh_bars() -> void:
	if attributes == null:
		return
	var cd = attributes.get(&"class_data")
	_name.text = String(attributes.get(&"character_name"))
	_level.text = "Lv %d %s" % [attributes.get(&"level"), cd.display_name if cd else ""]
	var hp: float = attributes.call(&"get_hp")
	var mhp: float = attributes.get(&"max_hp")
	Style.set_bar(_hp, hp, mhp, "HP %d / %d" % [int(ceil(hp)), int(mhp)])
	var mp: float = attributes.get(&"mp")
	var mmp: float = attributes.get(&"max_mp")
	Style.set_bar(_mp, mp, mmp, "MP %d / %d" % [int(mp), int(mmp)])
	var e: int = attributes.get(&"experience")
	var n: int = attributes.call(&"exp_needed")
	Style.set_bar(_exp, e, n, "EXP %d / %d  (%.1f%%)" % [e, n, 100.0 * e / maxf(n, 1)])


# ------------------------------------------------------------------- V4 HUD
func _build_v4() -> void:
	# Hotbar (bottom centre, above the EXP bar)
	hotbar = HBoxContainer.new()
	hotbar.name = "Hotbar"
	hotbar.add_theme_constant_override(&"separation", 8)
	hotbar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hotbar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hotbar.offset_bottom = -30
	add_child(hotbar)
	for i in 3:
		var sl := Slot.new()
		sl.slot = i
		sl.hotkey = str(i + 1)
		sl.activated.connect(func(idx: int): if skills: skills.call(&"use_slot", idx))
		hotbar.add_child(sl)
		slots.append(sl)
	_build_v5()
	_build_v6()
	# Combat log (bottom centre, above the hotbar) - like a classic chat/combat box
	_log = VBoxContainer.new()
	_log.name = "CombatLog"
	_log.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_log.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_log.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_log.offset_bottom = -104
	_log.custom_minimum_size = Vector2(460, 0)
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_log)
	# Cast bar
	_cast_bar = Style.bar(Color(0.55, 0.75, 1.0), 18)
	_cast_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_cast_bar.custom_minimum_size = Vector2(300, 18)
	_cast_bar.offset_left = -150
	_cast_bar.offset_right = 150
	_cast_bar.offset_top = 120
	_cast_bar.offset_bottom = 138
	_cast_bar.visible = false
	add_child(_cast_bar)
	# Active buffs under the player frame
	_buffs = Style.label("", 14, Color(0.7, 0.9, 1.0))
	_buffs.position = Vector2(18, 112)
	add_child(_buffs)
	# Target status effects under the target frame
	_target_status = Style.label("", 14, Color(0.7, 0.85, 1.0))
	_target_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	(_target_panel.get_child(0) as VBoxContainer).add_child(_target_status)
	# Short notifications ("Not enough MP", "Target out of range")
	_notice = Style.label("", 20, Color(1.0, 0.82, 0.5))
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.offset_top = 80
	_notice.visible = false
	add_child(_notice)


func _build_v5() -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(14, 0)
	hotbar.add_child(gap)
	for i in 2:
		var ps := ItemSlot.new()
		ps.slot_size = 64.0
		ps.index = i
		ps.hotkey = str(i + 4)
		ps.placeholder = "HP" if i == 0 else "MP"
		var qi := i
		ps.clicked.connect(func(_v): if combat: combat.call(&"use_potion_quick", qi))
		hotbar.add_child(ps)
		potion_slots.append(ps)
	quest_button = Style.button("Quests (L)", 16)
	quest_button.custom_minimum_size = Vector2(108, 64)
	quest_button.pressed.connect(func(): quests_requested.emit())
	hotbar.add_child(quest_button)
	bag_button = Style.button("Bag (I)", 16)
	bag_button.custom_minimum_size = Vector2(92, 64)
	bag_button.pressed.connect(func(): inventory_requested.emit())
	hotbar.add_child(bag_button)
	var coin := TextureRect.new()
	coin.texture = Icons.coin_icon()
	coin.custom_minimum_size = Vector2(30, 30)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hotbar.add_child(coin)
	gold_label = Style.label("0", 18, Color(1.0, 0.84, 0.35))
	gold_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold_label.custom_minimum_size = Vector2(70, 0)
	hotbar.add_child(gold_label)


func _build_v6() -> void:
	tracker = VBoxContainer.new()
	tracker.name = "QuestTracker"
	tracker.position = Vector2(18, 140)
	tracker.custom_minimum_size = Vector2(360, 0)
	tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tracker.add_theme_constant_override(&"separation", 2)
	add_child(tracker)


## Big centred message (level up, quest complete...).
func toast(text: String, seconds := 2.8) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_t = seconds


func refresh_tracker() -> void:
	if tracker == null or quests == null:
		return
	for c in tracker.get_children():
		tracker.remove_child(c)
		c.queue_free()
	var ids: Array = quests.call(&"active_ids")
	var pend_n: int = quests.call(&"pending_count")
	if ids.is_empty() and pend_n == 0:
		return
	tracker.add_child(Style.label("Quests", 17, Style.GOLD))
	for qid in ids.slice(0, 4):
		var q: Resource = QDb.get_quest(qid)
		var ready: bool = quests.call(&"is_ready", qid)
		tracker.add_child(Style.label(q.title + ("  ✓" if ready else ""), 16, Color(0.55, 1.0, 0.55) if ready else Color(1.0, 0.92, 0.7)))
		if ready:
			tracker.add_child(Style.label("   Return to " + QDb.npc_name(q.turn_in_npc()), 14, Color(0.8, 0.95, 0.8)))
		else:
			for i in q.objectives.size():
				tracker.add_child(Style.label("   " + String(quests.call(&"objective_text", qid, i)), 14))
	var pend: int = quests.call(&"pending_count")
	if pend > 0:
		tracker.add_child(Style.label("%d reward item(s) waiting - Quests (L)" % pend, 14, Color(1.0, 0.7, 0.4)))


func tracker_text() -> String:
	var parts: Array[String] = []
	if tracker != null:
		for c in tracker.get_children():
			parts.append((c as Label).text)
	return "\n".join(parts)


func _update_v5() -> void:
	if inventory == null or not hotbar.visible:
		return
	for i in potion_slots.size():
		var idx: int = inventory.call(&"quick_index", i)
		var it: Resource = inventory.call(&"get_item_at", idx) if idx >= 0 else Db.get_item(inventory.get(&"quick_slots")[i])
		var n: int = inventory.call(&"quick_count", i)
		var ps = potion_slots[i]
		var shown: Resource = it if n > 0 else null
		if ps.item != shown or ps.qty != n:
			ps.set_item(shown, n)
		ps.set_cooldown(inventory.call(&"cooldown_ratio", it.item_type) if it != null else 0.0)


func _refresh_hotbar() -> void:
	for i in slots.size():
		slots[i].call(&"set_skill", skills.call(&"get_slot", i) if skills else null)


func set_hotbar_visible(on: bool) -> void:
	hotbar.visible = on


func notify(text: String) -> void:
	_notice.text = text
	_notice.visible = true
	_notice_t = 1.6


func add_log(text: String, color := Color(0.95, 0.9, 0.75)) -> void:
	var l := Style.label(text, 15, color)
	_log.add_child(l)
	while _log.get_child_count() > LOG_LINES:
		var old := _log.get_child(0)
		_log.remove_child(old)
		old.queue_free()


func log_text() -> String:
	var parts: Array[String] = []
	for c in _log.get_children():
		parts.append((c as Label).text)
	return "\n".join(parts)


func _update_v4(delta: float) -> void:
	if _notice_t > 0.0:
		_notice_t -= delta
		if _notice_t <= 0.0:
			_notice.visible = false
	if skills != null:
		for i in slots.size():
			var sk = skills.call(&"get_slot", i)
			if sk != null:
				slots[i].call(&"set_cooldown", skills.call(&"cooldown_ratio", sk.id), skills.call(&"cooldown_left", sk.id))
		var casting = skills.get(&"casting")
		_cast_bar.visible = casting != null
		if casting != null:
			Style.set_bar(_cast_bar, skills.call(&"cast_progress"), 1.0, "Casting %s" % casting.display_name)
	if attributes != null:
		var mods: Dictionary = attributes.get(&"modifiers")
		var parts: Array[String] = []
		for m in mods.values():
			parts.append("%s %ds" % [m["name"], int(ceil(m["time"]))])
		_buffs.text = "  ".join(parts)


func _refresh_status() -> void:
	for c in _status_box.get_children():
		_status_box.remove_child(c)
		c.queue_free()
	if attributes == null:
		return
	var a := attributes
	_status_box.add_child(Style.label("Character Status", 22, Style.GOLD))
	var cc := Style.button("Change class", 15)
	cc.pressed.connect(func(): change_class_requested.emit())
	_status_box.add_child(cc)
	_status_box.add_child(Style.label("%s   Lv %d %s" % [a.get(&"character_name"), a.get(&"level"), a.get(&"class_data").display_name], 17))
	_status_box.add_child(Style.label("Stat points: %d" % a.get(&"stat_points"), 16, Style.GOLD))
	for stat in ["strength", "dexterity", "intelligence", "health"]:
		var row := HBoxContainer.new()
		var l := Style.label("%s" % stat.capitalize(), 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(Style.label(str(a.call(&"get_stat", stat)), 16))
		var plus := Style.button("+", 16)
		plus.custom_minimum_size = Vector2(40, 34)
		plus.disabled = int(a.get(&"stat_points")) <= 0
		plus.pressed.connect(func(): a.call(&"spend_stat_point", stat); _refresh_status())
		row.add_child(plus)
		_status_box.add_child(row)
	_status_box.add_child(HSeparator.new())
	_status_box.add_child(Style.label("Attack %.0f   Defense %.0f" % [a.get(&"attack"), a.get(&"defense")], 16))
	_status_box.add_child(Style.label("Max HP %.0f   Max MP %.0f" % [a.get(&"max_hp"), a.get(&"max_mp")], 16))
	_status_box.add_child(Style.label("Regen HP %.1f/s   MP %.1f/s" % [a.get(&"hp_regen"), a.get(&"mp_regen")], 16))
	_status_box.add_child(HSeparator.new())
	_status_box.add_child(Style.label("Equipment (tap to change)", 18, Style.GOLD))
	for slot in Item.SLOT_NAMES.size():
		var it = equipment.call(&"get_item", slot)
		var btn := Style.button("%s: %s" % [Item.SLOT_NAMES[slot].capitalize(), it.display_name if it else "(empty)"], 15)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 38)
		btn.pressed.connect(cycle_slot.bind(slot))
		_status_box.add_child(btn)


## Cycle the slot through every catalogue item for it, then empty.
func cycle_slot(slot: int) -> void:
	var options: Array = Db.items_for_slot(slot)
	var current = equipment.call(&"get_item", slot)
	var idx := options.find(current)
	var lvl: int = attributes.get(&"level")
	for step in options.size() + 1:
		idx += 1
		if idx >= options.size():
			equipment.call(&"unequip", slot)
			break
		if equipment.call(&"equip", options[idx], lvl):
			break
	_refresh_status()


func _on_level_up(level: int) -> void:
	_toast.text = "LEVEL UP!  Lv %d" % level
	_toast.visible = true
	_toast_t = 2.5
	_refresh_all()


func _process(delta: float) -> void:
	_update_v4(delta)
	_update_v5()
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			_toast.visible = false
	if combat == null:
		return
	var t = combat.get(&"target")
	if t != null and is_instance_valid(t) and t.is_inside_tree():
		var th = t.get_node_or_null(^"Health")
		_target_panel.visible = true
		_target_name.text = t.call(&"get_display_name") if t.has_method(&"get_display_name") else String(t.name)
		_target_status.text = ", ".join(t.call(&"get_status_names")) if t.has_method(&"get_status_names") else ""
		if th != null:
			Style.set_bar(_target_hp, th.get(&"health"), th.get(&"max_health"), "%d / %d" % [int(ceil(th.get(&"health"))), int(th.get(&"max_health"))])
	else:
		_target_panel.visible = false
