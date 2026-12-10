class_name ClassSelect
extends CanvasLayer
## Class selection screen: four class cards + details (role, description,
## base attributes, derived combat stats, starting skills) + confirm.
## Emits class_chosen(id). Works with mouse and touch (Buttons).

signal class_chosen(class_id: String)
signal closed

const Style = preload("res://ui/hud/medieval_style.gd")
const ClassManager = preload("res://characters/classes/character_class_manager.gd")
const ItemDB = preload("res://characters/equipment/item_database.gd")
const SkillManagerScript = preload("res://characters/skills/skill_manager.gd")

var selected := "warrior"
var allow_cancel := false
var _details: VBoxContainer
var _confirm: Button
var _cards: Dictionary = {}


func _ready() -> void:
	layer = 20
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 40
	root.offset_right = -40
	root.offset_top = 30
	root.offset_bottom = -30
	root.add_theme_constant_override(&"separation", 16)
	dim.add_child(root)
	var title := Style.label("Choose your class", 36, Style.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override(&"separation", 20)
	root.add_child(row)
	var cards := VBoxContainer.new()
	cards.custom_minimum_size = Vector2(320, 0)
	cards.add_theme_constant_override(&"separation", 12)
	row.add_child(cards)
	for data in ClassManager.all_classes():
		var b := Style.button("%s\n%s" % [data.display_name, data.role], 20)
		b.custom_minimum_size = Vector2(320, 96)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(select.bind(String(data.id)))
		cards.add_child(b)
		_cards[String(data.id)] = b
	var panel := Style.panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_details = VBoxContainer.new()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.add_theme_constant_override(&"separation", 6)
	scroll.add_child(_details)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override(&"separation", 20)
	root.add_child(bottom)
	if allow_cancel:
		var cancel := Style.button("Cancel", 22)
		cancel.custom_minimum_size = Vector2(200, 64)
		cancel.pressed.connect(func(): closed.emit(); queue_free())
		bottom.add_child(cancel)
	_confirm = Style.button("Start", 24)
	_confirm.custom_minimum_size = Vector2(320, 64)
	_confirm.pressed.connect(confirm)
	bottom.add_child(_confirm)
	select(selected)


func select(class_id: String) -> void:
	var data = ClassManager.get_class_data(class_id)
	if data == null:
		return
	selected = class_id
	for cid in _cards:
		(_cards[cid] as Button).modulate = Color(1, 1, 1) if cid == class_id else Color(0.65, 0.65, 0.65)
	for c in _details.get_children():
		_details.remove_child(c)
		c.queue_free()
	_details.add_child(Style.label(data.display_name, 30, Style.GOLD))
	_details.add_child(Style.label(data.role, 18, Color(0.8, 0.9, 1.0)))
	var desc := Style.label(data.description, 17)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_child(desc)
	_details.add_child(HSeparator.new())
	_details.add_child(Style.label("Starting attributes (with starting equipment)", 20, Style.GOLD))
	var st := preview_stats(data)
	_details.add_child(Style.label("Strength %d    Dexterity %d    Intelligence %d    Health %d" % [st["strength"], st["dexterity"], st["intelligence"], st["health"]], 17))
	_details.add_child(Style.label("HP %d    MP %d    Attack %d    Magic %d    Defence %d    Crit %d%%" % [st["max_hp"], st["max_mp"], st["attack"], st["magic_power"], st["defense"], roundf(st["crit_chance"] * 100.0)], 17))
	_details.add_child(Style.label("Attack speed %.2fs    Move %.1f / %.1f m/s" % [st["attack_interval"], data.walk_speed, data.run_speed], 17))
	_details.add_child(HSeparator.new())
	_details.add_child(Style.label("Starting skills", 20, Style.GOLD))
	for sid in data.skills:
		var sk = SkillManagerScript.load_skill(sid)
		if sk == null:
			continue
		var l := Style.label("%s  -  %s\n      %s" % [sk.display_name, sk.description, sk.summary()], 16)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_details.add_child(l)
	_confirm.text = "Start as %s" % data.display_name


func confirm() -> void:
	class_chosen.emit(selected)
	queue_free()


## Level-1 stats for a class with its starting equipment - same formula as
## CharacterAttributes.recalculate(), so the preview matches the game.
static func preview_stats(data: Resource) -> Dictionary:
	var bonus := {}
	for item_id in data.starting_items:
		var it: Resource = ItemDB.get_item(item_id)
		if it == null:
			continue
		var b: Dictionary = it.bonuses()
		for k in b:
			bonus[k] = bonus.get(k, 0) + b[k]
	var stren: int = data.base_strength + int(bonus.get("strength", 0))
	var dex: int = data.base_dexterity + int(bonus.get("dexterity", 0))
	var intel: int = data.base_intelligence + int(bonus.get("intelligence", 0))
	var hea: int = data.base_health + int(bonus.get("health", 0))
	var def: float = data.defense_base + data.defense_per_health * hea + float(bonus.get("defense", 0.0))
	return {
		"strength": stren, "dexterity": dex, "intelligence": intel, "health": hea,
		"max_hp": data.hp_base + data.hp_per_health * hea + float(bonus.get("max_hp", 0.0)),
		"max_mp": data.mp_base + data.mp_per_intelligence * intel + float(bonus.get("max_mp", 0.0)),
		"attack": data.attack_base + data.attack_per_strength * stren + data.attack_per_dexterity * dex + float(bonus.get("attack", 0.0)),
		"magic_power": data.magic_base + data.magic_per_intelligence * intel + float(bonus.get("magic_power", 0.0)),
		"defense": def,
		"crit_chance": minf(0.75, data.crit_base + data.crit_per_dexterity * dex),
		"attack_interval": maxf(0.35, data.attack_interval / (1.0 + dex * 0.004)),
	}
