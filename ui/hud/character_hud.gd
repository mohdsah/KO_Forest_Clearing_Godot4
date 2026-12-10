class_name CharacterHUD
extends CanvasLayer
## MMORPG HUD: player frame (name, level, class, HP/MP), EXP bar, target frame,
## character status panel (attributes, stat points, derived stats, equipment
## slots), level-up toast and death overlay. Responsive through anchors and the
## project's canvas_items stretch mode (desktop + Android).

const Style = preload("res://ui/hud/medieval_style.gd")
const Item = preload("res://characters/equipment/equipment_item.gd")
const Db = preload("res://characters/equipment/item_database.gd")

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


func _ready() -> void:
	layer = 5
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


func _refresh_status() -> void:
	for c in _status_box.get_children():
		_status_box.remove_child(c)
		c.queue_free()
	if attributes == null:
		return
	var a := attributes
	_status_box.add_child(Style.label("Character Status", 22, Style.GOLD))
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
		if th != null:
			Style.set_bar(_target_hp, th.get(&"health"), th.get(&"max_health"), "%d / %d" % [int(ceil(th.get(&"health"))), int(th.get(&"max_health"))])
	else:
		_target_panel.visible = false
