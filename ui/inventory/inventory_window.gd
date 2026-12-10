class_name InventoryWindow
extends CanvasLayer
## V5: classic MMORPG character window - Equipment (left) + Inventory 6 x 5
## (right) with an item detail/tooltip box, gold and action buttons. When a
## merchant is opened the left side becomes the Shop (buy list; Sell button).
##
## Touch/mouse: tap an item to select it (details shown), tap another slot to
## move / merge / swap, double-tap (or Use) to drink / equip. Tap an equipment
## slot to inspect it; with a bag item selected it equips into that slot.
## Keys: I or B toggles, Esc closes.

signal opened
signal closed

const Style = preload("res://ui/hud/medieval_style.gd")
const SlotView = preload("res://ui/inventory/item_slot.gd")
const Db = preload("res://characters/equipment/item_database.gd")
const Item = preload("res://characters/equipment/equipment_item.gd")
const ShopLogic = preload("res://gameplay/npc/shop.gd")
const Icons = preload("res://characters/items/item_icons.gd")

const BASE_SIZE := Vector2(1420, 800)
## Equipment slot layout: left column, right column.
const LEFT_COL := [Item.Slot.HEAD, Item.Slot.BODY, Item.Slot.GLOVES, Item.Slot.BOOTS, Item.Slot.BELT, Item.Slot.BACK]
const RIGHT_COL := [Item.Slot.RIGHT_HAND, Item.Slot.LEFT_HAND, Item.Slot.EARRING, Item.Slot.NECKLACE, Item.Slot.RING_1, Item.Slot.RING_2]

var player: Node
var inv: Node
var equipment: Node
var attrs: Node
var hud: Node
var vendor: Node = null

var _root: Control
var _frame: HBoxContainer
var _equip_panel: PanelContainer
var _shop_panel: PanelContainer
var _shop_list: VBoxContainer
var _shop_title: Label
var _bag_slots: Array = []
var _equip_slots := {}             # slot -> SlotView
var _stats_label: Label
var _gold_label: Label
var _detail_name: Label
var _detail_body: Label
var _detail_icon: TextureRect
var _use_btn: Button
var _split_btn: Button
var _sell_btn: Button
var _unequip_btn: Button
var _sel_equip := -1               # selected equipment slot (-1 none)
var _shop_sel := ""                # selected shop item id


func _ready() -> void:
	layer = 15
	add_to_group(&"inventory_ui")
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_frame = HBoxContainer.new()
	_frame.name = "Frame"
	_frame.add_theme_constant_override(&"separation", 14)
	_root.add_child(_frame)
	_build_equipment()
	_build_shop()
	_build_inventory()
	visible = false
	get_viewport().size_changed.connect(_layout)


func bind(p: Node, h: Node = null) -> void:
	player = p
	hud = h
	inv = p.get_node(^"Inventory")
	equipment = p.get_node(^"Equipment")
	attrs = p.get_node(^"Attributes")
	inv.connect(&"changed", _refresh)
	inv.connect(&"gold_changed", func(_g: int): _refresh_gold())
	inv.connect(&"selection_changed", func(_i: int): _refresh_selection())
	equipment.connect(&"equipment_changed", func(_s: int, _i: Resource): _refresh())
	attrs.connect(&"stats_changed", _refresh_stats)
	attrs.connect(&"class_changed", func(_c: String): _refresh())
	_refresh()


# ---------------------------------------------------------------- build
func _build_equipment() -> void:
	_equip_panel = Style.panel(Vector2(560, 0))
	_equip_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_frame.add_child(_equip_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	_equip_panel.add_child(v)
	v.add_child(Style.label("Equipment", 26, Style.GOLD))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	v.add_child(row)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for col in [[left, LEFT_COL], [right, RIGHT_COL]]:
		col[0].add_theme_constant_override(&"separation", 8)
		for s in col[1]:
			var sv := _make_slot(-1, 88.0)
			sv.placeholder = Item.SLOT_LABELS[s]
			sv.set_meta(&"equip_slot", s)
			sv.clicked.connect(_on_equip_clicked)
			sv.hovered.connect(_on_hover)
			col[0].add_child(sv)
			_equip_slots[s] = sv
	row.add_child(left)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_label = Style.label("", 17)
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_label.custom_minimum_size = Vector2(260, 0)
	mid.add_child(_stats_label)
	row.add_child(mid)
	row.add_child(right)


func _build_shop() -> void:
	_shop_panel = Style.panel(Vector2(560, 0))
	_shop_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_shop_panel.visible = false
	_frame.add_child(_shop_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	_shop_panel.add_child(v)
	var head := HBoxContainer.new()
	_shop_title = Style.label("Merchant", 26, Style.GOLD)
	_shop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_shop_title)
	var close := Style.button("Close shop", 18)
	close.custom_minimum_size = Vector2(150, 52)
	close.pressed.connect(close_shop)
	head.add_child(close)
	v.add_child(head)
	v.add_child(Style.label("Tap an item to see it, BUY to purchase. Select a bag item and press SELL.", 15))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 640)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_shop_list = VBoxContainer.new()
	_shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_list.add_theme_constant_override(&"separation", 6)
	scroll.add_child(_shop_list)


func _build_inventory() -> void:
	var panel := Style.panel(Vector2(0, 0))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_frame.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	panel.add_child(v)
	var head := HBoxContainer.new()
	var title := Style.label("Inventory", 26, Style.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var coin := TextureRect.new()
	coin.texture = Icons.coin_icon()
	coin.custom_minimum_size = Vector2(34, 34)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(coin)
	_gold_label = Style.label("0", 22, Color(1.0, 0.84, 0.35))
	_gold_label.custom_minimum_size = Vector2(120, 0)
	head.add_child(_gold_label)
	var x := Style.button("X", 22)
	x.custom_minimum_size = Vector2(56, 52)
	x.pressed.connect(close)
	head.add_child(x)
	v.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 6)
	v.add_child(grid)
	for i in 30:
		var sv := _make_slot(i, 92.0)
		sv.clicked.connect(_on_bag_clicked)
		sv.double_clicked.connect(_on_bag_double)
		sv.hovered.connect(_on_hover)
		grid.add_child(sv)
		_bag_slots.append(sv)
	# Detail / tooltip box
	var detail := Style.panel(Vector2(0, 150))
	v.add_child(detail)
	var dh := HBoxContainer.new()
	dh.add_theme_constant_override(&"separation", 10)
	detail.add_child(dh)
	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(72, 72)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	dh.add_child(_detail_icon)
	var dv := VBoxContainer.new()
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh.add_child(dv)
	_detail_name = Style.label("", 20)
	dv.add_child(_detail_name)
	_detail_body = Style.label("Tap an item to see its details.", 15)
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body.custom_minimum_size = Vector2(440, 0)
	dv.add_child(_detail_body)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 8)
	v.add_child(actions)
	_use_btn = _action("Use", _on_use)
	_split_btn = _action("Split", _on_split)
	_unequip_btn = _action("Unequip", _on_unequip)
	_sell_btn = _action("Sell", _on_sell)
	for b in [_use_btn, _split_btn, _unequip_btn, _sell_btn]:
		actions.add_child(b)


func _action(text: String, cb: Callable) -> Button:
	var b := Style.button(text, 18)
	b.custom_minimum_size = Vector2(130, 56)
	b.pressed.connect(cb)
	return b


func _make_slot(i: int, sz: float) -> SlotView:
	var sv := SlotView.new()
	sv.index = i
	sv.slot_size = sz
	return sv


# --------------------------------------------------------------- open/close
func open() -> void:
	if visible:
		return
	visible = true
	_layout()
	_refresh()
	_set_touch_hidden(true)
	opened.emit()


func close() -> void:
	if not visible:
		return
	close_shop(false)
	visible = false
	if inv != null:
		inv.call(&"select", -1)
	_sel_equip = -1
	_set_touch_hidden(false)
	closed.emit()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open_shop(v: Node) -> void:
	vendor = v
	_shop_title.text = String(v.get(&"vendor_name"))
	_equip_panel.visible = false
	_shop_panel.visible = true
	_build_shop_rows()
	open()
	_refresh()


func close_shop(keep_open := true) -> void:
	if vendor == null:
		return
	vendor = null
	_shop_sel = ""
	_shop_panel.visible = false
	_equip_panel.visible = true
	if keep_open:
		_refresh()


func is_shop_open() -> bool:
	return vendor != null and visible


func _set_touch_hidden(on: bool) -> void:
	var touch := get_tree().get_first_node_in_group(&"touch_controls")
	if touch == null:
		return
	if on:
		set_meta(&"touch_was_visible", touch.visible)
		touch.visible = false
	elif get_meta(&"touch_was_visible", false):
		touch.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"inventory"):
		toggle()
		get_viewport().set_input_as_handled()
	elif visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


## Centred, scaled down on small screens (canvas_items stretch, 1600x900 base).
func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	_frame.reset_size()
	var sz: Vector2 = _frame.get_combined_minimum_size()
	if sz.x < 10.0:
		sz = BASE_SIZE
	var s := minf(1.0, minf((vp.x - 24.0) / sz.x, (vp.y - 24.0) / sz.y))
	_frame.scale = Vector2(s, s)
	_frame.position = ((vp - sz * s) * 0.5).floor()


# ---------------------------------------------------------------- refresh
func _refresh() -> void:
	if inv == null:
		return
	var cid: String = attrs.call(&"get_class_id")
	var lvl: int = attrs.get(&"level")
	for i in _bag_slots.size():
		var e: Dictionary = inv.call(&"get_slot", i)
		var sv: SlotView = _bag_slots[i]
		var it: Resource = Db.get_item(e["id"]) if not e.is_empty() else null
		sv.set_item(it, int(e.get("qty", 0)))
		sv.dimmed = it != null and it.is_equipment() and (not it.class_allowed(cid) or it.required_level > lvl)
	for s in _equip_slots:
		_equip_slots[s].set_item(equipment.call(&"get_item", s), 1)
	_refresh_gold()
	_refresh_stats()
	_refresh_selection()


func _refresh_gold() -> void:
	if inv != null:
		_gold_label.text = _fmt_gold(int(inv.get(&"gold")))


static func _fmt_gold(g: int) -> String:
	var s := str(g)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func _refresh_stats() -> void:
	if attrs == null:
		return
	var a := attrs
	_stats_label.text = "%s\nLevel %d %s\n\nAttack  %d\nMagic  %d\nDefence  %d\nCrit  %d%%\nEvasion  %d%%\n\nHP  %d\nMP  %d\n\nSTR %d  DEX %d\nINT %d  HEA %d" % [
		a.get(&"character_name"), a.get(&"level"), String(a.call(&"get_class_id")).capitalize(),
		a.get(&"attack"), a.get(&"magic_power"), a.get(&"defense"), roundf(float(a.get(&"crit_chance")) * 100.0), roundf(float(a.get(&"evasion")) * 100.0),
		a.get(&"max_hp"), a.get(&"max_mp"), a.get(&"strength"), a.get(&"dexterity"), a.get(&"intelligence"), a.get(&"health_stat")]


func _refresh_selection() -> void:
	var sel: int = inv.get(&"selected") if inv != null else -1
	for i in _bag_slots.size():
		_bag_slots[i].set_selected(i == sel)
	for s in _equip_slots:
		_equip_slots[s].set_selected(s == _sel_equip)
	var it: Resource = null
	var q := 1
	if sel >= 0:
		it = inv.call(&"get_item_at", sel)
		q = int(inv.call(&"get_slot", sel).get("qty", 1))
	elif _sel_equip >= 0:
		it = equipment.call(&"get_item", _sel_equip)
	elif _shop_sel != "":
		it = Db.get_item(_shop_sel)
	show_details(it, q)
	_use_btn.disabled = sel < 0
	_use_btn.text = "Equip" if it != null and it.is_equipment() and sel >= 0 else "Use"
	_split_btn.disabled = sel < 0 or q < 2
	_unequip_btn.visible = _sel_equip >= 0 and vendor == null
	_sell_btn.visible = vendor != null
	_sell_btn.disabled = sel < 0 or it == null or it.sell_price <= 0


func show_details(it: Resource, q := 1) -> void:
	if it == null:
		_detail_icon.texture = null
		_detail_name.text = ""
		_detail_body.text = "Tap an item to see its details."
		return
	_detail_icon.texture = Icons.get_icon(it)
	_detail_name.text = it.display_name + (" x%d" % q if q > 1 else "")
	_detail_name.add_theme_color_override(&"font_color", it.rarity_color())
	_detail_body.text = tooltip_text_for(it, attrs)


## Full tooltip text (also used by tests).
static func tooltip_text_for(it: Resource, a: Node = null) -> String:
	var lines := PackedStringArray()
	var head := "%s  ·  %s" % [it.rarity_name(), it.type_name()]
	if it.is_equipment():
		head += "  ·  %s" % Item.SLOT_LABELS[it.slot] + ("  (two-handed)" if it.two_handed else "")
	lines.append(head)
	var req := ""
	if it.required_level > 1:
		req = "Requires level %d" % it.required_level
		if a != null and int(a.get(&"level")) < it.required_level:
			req += " (too low)"
	if not it.allowed_classes.is_empty():
		var names := PackedStringArray()
		for c in it.allowed_classes:
			names.append(String(c).capitalize())
		var cls := "Classes: " + ", ".join(names)
		if a != null and not it.class_allowed(String(a.call(&"get_class_id"))):
			cls += " (not your class)"
		req = (req + "   " if req != "" else "") + cls
	if req != "":
		lines.append(req)
	var b: PackedStringArray = it.bonus_lines()
	if not b.is_empty():
		lines.append("   ".join(b))
	if it.restore_hp > 0.0:
		lines.append("Restores %d HP   (cooldown %.0fs)" % [it.restore_hp, it.use_cooldown])
	if it.restore_mp > 0.0:
		lines.append("Restores %d MP   (cooldown %.0fs)" % [it.restore_mp, it.use_cooldown])
	if it.description != "":
		lines.append(it.description)
	var price := "Sell value: %d gold" % it.sell_price if it.sell_price > 0 else "Cannot be sold"
	if it.max_stack > 1:
		price += "   ·   Stacks to %d" % it.max_stack
	lines.append(price)
	return "\n".join(lines)


# ---------------------------------------------------------------- input
func _on_hover(sv: SlotView) -> void:
	# Desktop: hover preview when nothing is selected.
	if int(inv.get(&"selected")) < 0 and _sel_equip < 0 and sv.item != null:
		show_details(sv.item, sv.qty)


func _on_bag_clicked(sv: SlotView) -> void:
	var sel: int = inv.get(&"selected")
	_shop_sel = ""
	if _sel_equip >= 0:
		_sel_equip = -1
	if sel < 0:
		inv.call(&"select", sv.index)
	elif sel == sv.index:
		inv.call(&"select", -1)
	else:
		inv.call(&"move", sel, sv.index)
		inv.call(&"select", -1)
	_refresh_selection()


func _on_bag_double(sv: SlotView) -> void:
	inv.call(&"select", sv.index)
	_on_use()


func _on_equip_clicked(sv: SlotView) -> void:
	var s: int = sv.get_meta(&"equip_slot")
	var sel: int = inv.get(&"selected")
	_shop_sel = ""
	if sel >= 0:
		var it: Resource = inv.call(&"get_item_at", sel)
		if it != null and it.is_equipment() and it.fits_slots().has(s):
			_report(equipment.call(&"equip_from_inventory", inv, sel, s), it)
			inv.call(&"select", -1)
			return
		inv.call(&"select", -1)
	_sel_equip = -1 if _sel_equip == s else s
	_refresh_selection()


func _on_use() -> void:
	var sel: int = inv.get(&"selected")
	if sel < 0:
		return
	var it: Resource = inv.call(&"get_item_at", sel)
	var r: String = inv.call(&"use_at", sel)
	_report(r, it)
	if r == "ok":
		inv.call(&"select", -1)
	_refresh_selection()


func _on_split() -> void:
	var sel: int = inv.get(&"selected")
	if sel >= 0:
		var to: int = inv.call(&"split", sel)
		if to >= 0:
			inv.call(&"select", to)


func _on_unequip() -> void:
	if _sel_equip < 0:
		return
	var it: Resource = equipment.call(&"get_item", _sel_equip)
	var r: String = equipment.call(&"unequip_to_inventory", inv, _sel_equip)
	if r == "ok":
		_sel_equip = -1
		_notify("Unequipped %s" % it.display_name)
	else:
		_report(r, it)
	_refresh_selection()


func _on_sell() -> void:
	var sel: int = inv.get(&"selected")
	if vendor == null or sel < 0:
		return
	var it: Resource = inv.call(&"get_item_at", sel)
	var res: Dictionary = ShopLogic.sell(inv, sel, -1)
	if res["result"] == "ok":
		_notify("Sold %s for %d gold" % [it.display_name, res["gold"]], Color(1.0, 0.84, 0.35))
		inv.call(&"select", -1)
	else:
		_notify(ShopLogic.message(res["result"]))
	_refresh_selection()


func buy(item_id: String, qty := 1) -> String:
	var it: Resource = Db.get_item(item_id)
	var r := ShopLogic.buy(inv, item_id, qty)
	if r == "ok":
		_notify("Bought %s for %d gold" % [it.display_name, it.buy_price * qty], Color(1.0, 0.84, 0.35))
	else:
		_notify(ShopLogic.message(r))
	return r


func _build_shop_rows() -> void:
	for c in _shop_list.get_children():
		_shop_list.remove_child(c)
		c.queue_free()
	if vendor == null:
		return
	for id in vendor.get(&"stock"):
		var it: Resource = Db.get_item(id)
		if it == null:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 10)
		var sv := _make_slot(-1, 64.0)
		sv.set_item(it, 1)
		sv.clicked.connect(func(_v): _select_shop(id))
		sv.hovered.connect(_on_hover)
		row.add_child(sv)
		var nm := Style.label(it.display_name, 18, it.rarity_color())
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.mouse_filter = Control.MOUSE_FILTER_STOP
		nm.gui_input.connect(func(e: InputEvent): if e is InputEventMouseButton and e.pressed: _select_shop(id))
		row.add_child(nm)
		row.add_child(Style.label("%d g" % it.buy_price, 18, Color(1.0, 0.84, 0.35)))
		var b := Style.button("BUY", 18)
		b.custom_minimum_size = Vector2(96, 56)
		b.pressed.connect(func(): buy(id, 1))
		row.add_child(b)
		_shop_list.add_child(row)


func _select_shop(id: String) -> void:
	inv.call(&"select", -1)
	_sel_equip = -1
	_shop_sel = id
	_refresh_selection()


# ---------------------------------------------------------------- messages
func _report(r: String, it: Resource) -> void:
	var n: String = it.display_name if it != null else "item"
	var msg: String = {"ok": "", "level": "Requires level %d" % (it.required_level if it else 1), "class": "Your class cannot use %s" % n,
		"inventory_full": "Inventory full", "hp_full": "HP is already full", "mp_full": "MP is already full",
		"cooldown": "Potion not ready", "slot": "That does not go there", "not_usable": "%s cannot be used" % n,
		"dead": "You are dead", "empty": ""}.get(r, r)
	if r == "ok" and it != null and it.is_equipment():
		msg = "Equipped %s" % n
	if msg != "":
		_notify(msg)


func _notify(text: String, color := Color(0.95, 0.9, 0.75)) -> void:
	if hud != null:
		hud.call(&"notify", text)
		hud.call(&"add_log", text, color)
