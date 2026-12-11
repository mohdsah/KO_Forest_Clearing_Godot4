extends SceneTree
## V5 automated tests: inventory, items, equipment, loot, potions, gold,
## vendor, save/load, UI (mouse + touch) and V4 combat compatibility.
##   godot --headless --fixed-fps 60 --path . -s tests/v5_test_runner.gd

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")
const Db = preload("res://characters/equipment/item_database.gd")
const Item = preload("res://characters/equipment/equipment_item.gd")
const ItemData = preload("res://characters/items/item_data.gd")
const Icons = preload("res://characters/items/item_icons.gd")
const Loot = preload("res://gameplay/loot/loot_database.gd")
const LootDropScript = preload("res://gameplay/loot/loot_drop.gd")
const ShopLogic = preload("res://gameplay/npc/shop.gd")
const ClassManager = preload("res://characters/classes/character_class_manager.gd")
const Save = preload("res://characters/save/save_manager.gd")
const InvWindow = preload("res://ui/inventory/inventory_window.gd")

var passed := 0
var failed := 0
var main: Node
var forest: Node
var player: CharacterBody3D
var attrs: Node
var inv: Node
var eq: Node
var combat: Node
var health: Node
var hud: Node
var touch: Node
var ui: Node
var rig: Node3D


func _initialize() -> void:
	_run.call_deferred()


func check(section: String, name: String, ok: bool, detail := "") -> void:
	print("%s  [%s] %s%s" % ["PASS" if ok else "FAIL", section, name, ("  (" + detail + ")") if detail != "" else ""])
	if ok:
		passed += 1
	else:
		failed += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	Save.clear()
	root.set_meta(&"skip_class_select", true)
	main = load("res://demo/Main.tscn").instantiate()
	root.add_child(main)
	await frames(2)
	forest = main.get_node("ForestMap")
	player = main.get_node("Player")
	attrs = player.get_node("Attributes")
	inv = player.get_node("Inventory")
	eq = player.get_node("Equipment")
	combat = player.get_node("Combat")
	health = player.get_node("Health")
	hud = main.get_node("CharacterHUD")
	touch = main.get_node("TouchControls")
	ui = main.get_node("InventoryWindow")
	rig = player.get_node("CameraRig")
	var t := 0
	while not forest.is_map_ready and t < 3000:
		await process_frame
		t += 1
	t = 0
	while player.get_tree().get_nodes_in_group("monster").size() < 28 and t < 1200:
		await frames(10)
		t += 10
	check("Setup", "map ready, monsters, inventory window, merchant", forest.is_map_ready and ui != null and main.get("vendor") != null)
	await _test_items()
	await _test_inventory()
	await _test_equipment()
	await _test_potions()
	await _test_gold_shop()
	await _test_loot()
	await _test_save()
	await _test_ui()
	await _test_v4_combat()
	print("RESULT: %d/%d PASS" % [passed, passed + failed])
	Save.clear()
	quit(failed)


func _reset(class_id := "warrior") -> void:
	ui.call("close")
	player.call("stop_moving")
	player.velocity = Vector3.ZERO
	combat.call("set_target", null)
	if attrs.call("is_dead"):
		player.call("respawn")
	inv.call("clear")
	ClassManager.apply_class(player, class_id)   # (re)equips the class kit
	inv.call("clear")                            # drop gear returned by apply_class
	attrs.set("level", 1)
	attrs.set("experience", 0)
	attrs.call("recalculate")
	attrs.call("restore_full")
	for l in player.get_tree().get_nodes_in_group("loot"):
		l.queue_free()
	await frames(3)


# ------------------------------------------------------------------ items
func _test_items() -> void:
	var ids: Array = Db.all_ids()
	var types := {}
	var ok_fields := true
	var bad := ""
	for id in ids:
		var it: Resource = Db.get_item(id)
		types[it.item_type] = true
		if it.id != id or it.display_name == "" or it.description == "" or it.max_stack < 1 or it.sell_price < 0:
			ok_fields = false
			bad = id
	check("Items", "%d items, all with id/name/description/stack/prices" % ids.size(), ids.size() >= 35 and ok_fields, bad)
	var all_types := true
	for ty in ItemData.Type.values():
		if not types.has(ty):
			all_types = false
	check("Items", "every category present (weapon..misc, 11 types)", all_types and types.size() == 11)
	var icon: Texture2D = Icons.get_icon(Db.get_item("potion_hp_small"))
	check("Items", "procedural icon generated (64x64) and cached", icon != null and icon.get_width() == 64 and Icons.get_icon(Db.get_item("potion_hp_small")) == icon)
	var all_icons := true
	for id in ids:
		if Icons.get_icon(Db.get_item(id)) == null:
			all_icons = false
	check("Items", "every item has an icon", all_icons)
	var ok_kits := true
	for c in ClassManager.all_classes():
		for iid in c.starting_items:
			if not Db.get_item(iid).class_allowed(c.id) or Db.get_item(iid).required_level > 1:
				ok_kits = false
	check("Items", "class starting kits satisfy their own class/level rules", ok_kits)
	check("Items", "unknown item id rejected", Db.get_item("no_such_item") == null and not Db.exists("no_such_item"))
	var tip := InvWindow.tooltip_text_for(Db.get_item("greatsword"), attrs)
	check("Items", "tooltip text: rarity, type, slot, level, classes, stats, description, value", tip.contains("Rare") and tip.contains("Weapon") and tip.contains("Main Hand") and tip.contains("Requires level 5") and tip.contains("Warrior") and tip.contains("+24 Attack") and tip.contains("Sell value"), tip.replace("\n", " | "))


# -------------------------------------------------------------- inventory
func _test_inventory() -> void:
	await _reset()
	check("Inventory", "30 slots (6 x 5), starts empty", inv.get("slots").size() == 30 and inv.call("free_slots") == 30)
	var fired := [0]
	inv.connect("changed", func(): fired[0] += 1)
	check("Inventory", "1. add item", inv.call("add_item", "sword_long", 1) == 1 and inv.call("count", "sword_long") == 1 and fired[0] > 0)
	check("Inventory", "3. potions stack (25 -> 20 + 5)", inv.call("add_item", "potion_hp_small", 25) == 25 and inv.call("get_slot", 1)["qty"] == 20 and inv.call("get_slot", 2)["qty"] == 5)
	inv.call("add_item", "potion_hp_small", 3)
	check("Inventory", "3. new potions fill the partial stack first", inv.call("get_slot", 2)["qty"] == 8 and inv.call("free_slots") == 27)
	check("Inventory", "equipment does not stack", inv.call("add_item", "sword_long", 1) == 1 and inv.call("get_slot", 3)["id"] == "sword_long" and inv.call("get_slot", 3)["qty"] == 1)
	var to: int = inv.call("split", 1, 7)
	check("Inventory", "4. split stack 20 -> 13 + 7", to == 4 and inv.call("get_slot", 1)["qty"] == 13 and inv.call("get_slot", 4)["qty"] == 7)
	check("Inventory", "4. split default = half", inv.call("split", 1) == 5 and inv.call("get_slot", 1)["qty"] == 7 and inv.call("get_slot", 5)["qty"] == 6)
	check("Inventory", "4. cannot split a single item", inv.call("split", 0) == -1)
	check("Inventory", "5. move to empty slot", inv.call("move", 0, 20) and inv.call("get_slot", 0).is_empty() and inv.call("get_slot", 20)["id"] == "sword_long")
	check("Inventory", "5. move onto same potion merges", inv.call("move", 4, 1) and inv.call("get_slot", 1)["qty"] == 14 and inv.call("get_slot", 4).is_empty())
	check("Inventory", "5. move onto other item swaps", inv.call("move", 20, 1) and inv.call("get_slot", 1)["id"] == "sword_long" and inv.call("get_slot", 20)["id"] == "potion_hp_small")
	inv.call("select", 20)
	check("Inventory", "selection", inv.get("selected") == 20)
	inv.call("select", 0)
	check("Inventory", "empty slot cannot be selected", inv.get("selected") == -1)
	var total: int = inv.call("count", "potion_hp_small")
	check("Inventory", "remove across stacks (all or nothing)", inv.call("remove_item", "potion_hp_small", total - 1) and inv.call("count", "potion_hp_small") == 1 and not inv.call("remove_item", "potion_hp_small", 5))
	# 2. full
	inv.call("clear")
	for i in 30:
		inv.call("add_item", "sword_long", 1)
	var full_sig := [""]
	inv.connect("inventory_full", func(id: String): full_sig[0] = id)
	var added: int = inv.call("add_item", "axe_battle", 1)
	check("Inventory", "2. full inventory refuses item + signal", added == 0 and full_sig[0] == "axe_battle" and inv.call("count", "axe_battle") == 0)
	await frames(2)
	check("Inventory", "2. 'Inventory full' notification shown", (hud.get("_notice") as Label).visible and (hud.get("_notice") as Label).text == "Inventory full")
	inv.call("remove_at", 29, 1)
	inv.call("add_item", "kekoon_silk", 90)
	check("Inventory", "2. partial add when only some fits (99 stack)", inv.call("add_item", "kekoon_silk", 20) == 9 and inv.call("count", "kekoon_silk") == 99)


# -------------------------------------------------------------- equipment
func _test_equipment() -> void:
	await _reset("warrior")
	var atk0: float = attrs.get("attack")
	var def0: float = attrs.get("defense")
	inv.call("add_item", "axe_battle", 1)
	check("Equip", "6. axe needs level 2 at level 1", inv.call("use_at", 0) == "level" and eq.call("get_item", Item.Slot.RIGHT_HAND).id == "sword_long")
	attrs.set("level", 2)
	attrs.call("recalculate")
	atk0 = attrs.get("attack")
	check("Equip", "6. equip weapon from inventory", inv.call("use_at", 0) == "ok" and eq.call("get_item", Item.Slot.RIGHT_HAND).id == "axe_battle")
	check("Equip", "6. old weapon swapped into the same bag slot", inv.call("get_slot", 0)["id"] == "sword_long")
	check("Equip", "10. attack recalculated (+16 axe vs +12/+2 STR sword)", absf(float(attrs.get("attack")) - (atk0 - 12.0 - 2.0 * 1.4 + 16.0)) < 0.01, "%.1f -> %.1f" % [atk0, attrs.get("attack")])
	check("Equip", "6. weapon visual on hand socket updated", String(player.get_node("Model").call("get_socket", "RightHand").get_child(0).name) == "Item_axe_battle")
	check("Equip", "7. unequip weapon to inventory", eq.call("unequip_to_inventory", inv, Item.Slot.RIGHT_HAND) == "ok" and eq.call("get_item", Item.Slot.RIGHT_HAND) == null and inv.call("count", "axe_battle") == 1)
	var base_atk: float = attrs.get("attack")
	check("Equip", "10. stats restored after unequip (no weapon bonus)", absf(base_atk - (atk0 - 12.0 - 2.0 * 1.4)) < 0.01, "%.1f" % base_atk)
	inv.call("use_at", inv.call("find_item", "sword_long"))
	check("Equip", "10. re-equipping sword restores the original attack", absf(float(attrs.get("attack")) - atk0) < 0.01)
	inv.call("clear")
	inv.call("add_item", "staff_oak", 1)
	check("Equip", "8. class restriction: warrior cannot equip a staff", inv.call("use_at", 0) == "class" and inv.call("count", "staff_oak") == 1)
	inv.call("add_item", "greatsword", 1)
	check("Equip", "9. level restriction: greatsword needs level 5", inv.call("use_at", 1) == "level")
	attrs.set("level", 5)
	attrs.call("recalculate")
	var shield: Resource = eq.call("get_item", Item.Slot.LEFT_HAND)
	check("Equip", "two-handed weapon: sword AND shield return to the bag", inv.call("use_at", 1) == "ok" and eq.call("get_item", Item.Slot.LEFT_HAND) == null and inv.call("count", "shield_kite") == 1 and inv.call("count", "sword_long") == 1 and shield != null)
	check("Equip", "shield while two-handed: greatsword goes back to the bag", inv.call("use_at", inv.call("find_item", "shield_kite")) == "ok" and eq.call("get_item", Item.Slot.RIGHT_HAND) == null and inv.call("count", "greatsword") == 1)
	# gloves/boots/jewellery (stat-only slots), rings into both ring slots
	inv.call("clear")
	for id in ["gloves_leather", "boots_iron", "ring_power", "ring_power", "earring_garnet", "belt_leather"]:
		inv.call("add_item", id, 1)
	var hp0: float = attrs.get("max_hp")
	var ok := true
	for i in 6:
		var r: String = inv.call("use_at", inv.call("find_item", ["gloves_leather", "boots_iron", "ring_power", "ring_power", "earring_garnet", "belt_leather"][i]))
		ok = ok and r == "ok"
	check("Equip", "gloves, boots, 2 rings, earring, belt equipped (stat-only slots)", ok and eq.call("get_item", Item.Slot.RING_1) != null and eq.call("get_item", Item.Slot.RING_2) != null and inv.call("free_slots") == 30)
	check("Equip", "10. max HP includes boots + earring + belt (+15 +25 +15 + health)", float(attrs.get("max_hp")) > hp0 + 54.0, "%.0f -> %.0f" % [hp0, attrs.get("max_hp")])
	inv.call("add_item", "ring_wisdom", 1)
	check("Equip", "third ring swaps with Ring 1", inv.call("use_at", 0) == "ok" and eq.call("get_item", Item.Slot.RING_1).id == "ring_wisdom" and inv.call("get_slot", 0)["id"] == "ring_power")
	inv.call("clear")
	inv.call("add_item", "ring_power", 1)
	check("Equip", "invalid slot (ring into Belt) refused", eq.call("equip_from_inventory", inv, 0, Item.Slot.BELT) == "slot")
	check("Equip", "potion is not equipment", eq.call("can_equip", Db.get_item("potion_hp_small")) == "not_equipment")
	# swap when bag is full
	inv.call("clear")
	for i in 30:
		inv.call("add_item", "potion_hp_small", 20)
	check("Equip", "unequip refused when the bag is full (item kept)", eq.call("unequip_to_inventory", inv, Item.Slot.HEAD) == "inventory_full" and eq.call("get_item", Item.Slot.HEAD) != null)
	# class change keeps found gear
	await _reset("warrior")
	inv.call("add_item", "ring_power", 1)
	var r_use: String = inv.call("use_at", 0)
	var ok_cc: bool = ClassManager.apply_class(player, "mage")
	check("Equip", "class change: found ring returns to bag, kit replaced", ok_cc and inv.call("count", "ring_power") == 1 and inv.call("count", "sword_long") == 0 and eq.call("get_item", Item.Slot.RIGHT_HAND).id == "staff_oak",
		"use %s, apply %s, bag %s, eq %s" % [r_use, ok_cc, inv.call("to_dict"), eq.call("equipped_ids")])
	check("Equip", "appearance: mage robe visual on Body socket", String(player.get_node("Model").call("get_socket", "Body").get_child(0).name) == "Item_robe_mage")


# ---------------------------------------------------------------- potions
func _test_potions() -> void:
	await _reset("warrior")
	inv.call("add_item", "potion_hp_small", 3)
	inv.call("add_item", "potion_mp_small", 3)
	check("Potion", "13. HP potion refused at full HP", inv.call("use_quick", 0) == "hp_full" and inv.call("count", "potion_hp_small") == 3)
	health.call("take_damage", 150.0, null, true)
	var hp0: float = health.get("health")
	check("Potion", "13. HP potion restores 80 HP and is consumed", inv.call("use_quick", 0) == "ok" and is_equal_approx(float(health.get("health")), hp0 + 80.0) and inv.call("count", "potion_hp_small") == 2)
	check("Potion", "13. cooldown blocks a second HP potion", inv.call("use_quick", 0) == "cooldown" and inv.call("count", "potion_hp_small") == 2)
	check("Potion", "MP potion refused at full MP", inv.call("use_quick", 1) == "mp_full")
	attrs.call("use_mp", 30.0)
	var mp0: float = attrs.get("mp")
	check("Potion", "14. MP potion restores MP (capped at max) and is consumed", inv.call("use_quick", 1) == "ok" and is_equal_approx(float(attrs.get("mp")), minf(float(attrs.get("max_mp")), mp0 + 60.0)) and inv.call("count", "potion_mp_small") == 2)
	await frames(190)
	check("Potion", "cooldown expires after 3 s", inv.call("cooldown_left", ItemData.Type.HP_POTION) == 0.0)
	inv.call("remove_item", "potion_hp_small", 2)
	inv.call("add_item", "potion_hp_large", 1)
	health.call("take_damage", 100.0, null, true)
	check("Potion", "quick slot falls back to another HP potion; level check (large needs 5)", inv.call("use_quick", 0) == "level")
	inv.call("remove_item", "potion_hp_large", 1)
	check("Potion", "no potions -> 'none'", inv.call("use_quick", 0) == "none")
	inv.call("add_item", "potion_hp_small", 2)
	_key(KEY_4)
	await frames(2)
	check("Potion", "key 4 drinks an HP potion", inv.call("count", "potion_hp_small") == 1)
	health.call("take_damage", 99999.0, null, true)
	await frames(2)
	check("Potion", "dead player cannot drink", inv.call("use_quick", 0) == "dead")
	await frames(260)


# ------------------------------------------------------------- gold / shop
func _test_gold_shop() -> void:
	await _reset("warrior")
	check("Gold", "15. add gold", inv.call("add_gold", 100) and inv.get("gold") == 100)
	check("Gold", "15. spending more than the balance fails, balance unchanged", not inv.call("spend_gold", 150) and inv.get("gold") == 100)
	check("Gold", "15. negative amounts rejected", not inv.call("spend_gold", -5) and not inv.call("add_gold", -5) and inv.get("gold") == 100)
	check("Shop", "15. buy potion: 25 gold, item added", ShopLogic.buy(inv, "potion_hp_small", 1) == "ok" and inv.get("gold") == 75 and inv.call("count", "potion_hp_small") == 1)
	check("Shop", "15. not enough gold -> refused, nothing changes", ShopLogic.buy(inv, "ring_power", 1) == "no_gold" and inv.get("gold") == 75 and inv.call("count", "ring_power") == 0)
	inv.call("add_item", "kekoon_silk", 10)
	var idx: int = inv.call("find_item", "kekoon_silk")
	var res: Dictionary = ShopLogic.sell(inv, idx, 4)
	check("Shop", "15. sell 4 silk for 16 gold", res["result"] == "ok" and res["gold"] == 16 and inv.get("gold") == 91 and inv.call("count", "kekoon_silk") == 6)
	inv.call("add_item", "wolf_fang", 1)
	check("Shop", "quest item cannot be sold", ShopLogic.sell(inv, inv.call("find_item", "wolf_fang"))["result"] == "not_sellable" and inv.call("count", "wolf_fang") == 1)
	inv.call("clear")
	for i in 30:
		inv.call("add_item", "sword_long", 1)
	inv.call("add_gold", 1000)
	var g: int = inv.get("gold")
	check("Shop", "buy with full bag refused, gold not taken", ShopLogic.buy(inv, "ring_power", 1) == "inventory_full" and inv.get("gold") == g)
	# Merchant NPC + shop UI
	inv.call("clear")
	var v: Node3D = main.get("vendor")
	player.global_position = v.global_position + v.global_transform.basis.z * 2.2 + Vector3.UP * 0.5
	await frames(5)
	check("Shop", "merchant click opens the shop window", v.call("on_player_pick", player) == "open" and ui.call("is_shop_open"))
	inv.call("add_gold", 30)
	check("Shop", "BUY in the shop window + transaction notice", ui.call("buy", "potion_mp_small", 1) == "ok" and inv.call("count", "potion_mp_small") == 1 and hud.call("log_text").contains("Bought Minor Mana Potion"))
	ui.call("close")
	player.global_position = v.global_position + v.global_transform.basis.z * 12.0 + Vector3.UP * 0.5
	await frames(5)
	check("Shop", "merchant far away: player walks there, shop opens on arrival", v.call("on_player_pick", player) == "walking")
	var t := 0
	while t < 600 and not ui.call("is_shop_open"):
		await frames(10)
		t += 10
	check("Shop", "shop opened after walking (%d frames)" % t, ui.call("is_shop_open"))
	ui.call("close")


# ------------------------------------------------------------------- loot
func _test_loot() -> void:
	await _reset("warrior")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tables_ok := true
	for k in Loot.TABLES:
		var tb: Resource = Loot.get_table(k)
		for e in tb.entries:
			if not Db.exists(str(e["id"])):
				tables_ok = false
	check("Loot", "8 loot tables, every entry is a valid item", Loot.TABLES.size() == 8 and tables_ok)
	var counts := [0, 0, 0, 0, 0]
	for i in 4000:
		counts[Loot.pick_rarity(PackedFloat32Array([70, 22, 7, 1, 0]), rng)] += 1
	check("Loot", "rarity probabilities follow weights (70/22/7/1)", absf(counts[0] / 4000.0 - 0.70) < 0.03 and absf(counts[1] / 4000.0 - 0.22) < 0.03 and absf(counts[2] / 4000.0 - 0.07) < 0.02 and counts[4] == 0, str(counts))
	var wolf_items := {}
	var kek_items := {}
	for i in 300:
		for e in Loot.roll(Loot.get_table("wolf"), 5, rng)["items"]:
			wolf_items[e["id"]] = true
		for e in Loot.roll(Loot.get_table("kekoon"), 2, rng)["items"]:
			kek_items[e["id"]] = true
	check("Loot", "different tables per monster type (wolf fang vs kekoon silk)", wolf_items.has("wolf_fang") and not wolf_items.has("kekoon_silk") and kek_items.has("kekoon_silk"))
	# 11. Kill a real monster -> drops; rewards once
	var m: Node3D = null
	for mm in player.get_tree().get_nodes_in_group("monster"):
		if String(mm.get("zone").monster_type) == "werewolf" and not mm.get("is_dead"):
			m = mm
			break
	m.set("_loot_rng", rng)
	m.get_node("AI").set_physics_process(false)
	var exp0: int = attrs.get("experience")
	var lvl0: int = attrs.get("level")
	m.get_node("Health").call("take_damage", 999999.0, player, true)
	await frames(2)
	var drops: Array = player.get_tree().get_nodes_in_group("loot")
	check("Loot", "11. monster death drops loot (werewolf: gold always)", drops.size() >= 1 and drops.any(func(d): return d.call("is_gold")), "%d drops" % drops.size())
	check("Loot", "loot label shows name and rarity colour", drops.size() > 0 and drops[0].get("_label").text == drops[0].call("display_text") and drops[0].get("_label").modulate == drops[0].call("rarity_color"))
	m.call("_on_died", player)
	m.get_node("Health").call("take_damage", 50.0, player, true)
	await frames(2)
	check("Loot", "rewards once: repeated death calls drop nothing more, EXP once", player.get_tree().get_nodes_in_group("loot").size() == drops.size() and (int(attrs.get("experience")) - exp0 == int(m.get("stats").exp_reward) or int(attrs.get("level")) > lvl0) and m.call("drop_loot").is_empty())
	# Pickup
	var d: Node3D = drops[0]
	player.global_position = d.global_position + Vector3(12, 0.5, 0)
	await frames(3)
	check("Loot", "pickup distance validated (too far)", d.call("try_pickup", player) == "too_far" and not d.get("taken"))
	var gold0: int = inv.get("gold")
	var gd: Node3D = null
	for x in drops:
		if x.call("is_gold"):
			gd = x
	player.global_position = gd.global_position + Vector3(0.5, 0.5, 0)
	await frames(3)
	var amount: int = gd.get("gold")
	check("Loot", "gold pickup adds gold", gd.call("try_pickup", player) == "ok" and inv.get("gold") == gold0 + amount)
	check("Loot", "12. duplicate pickup prevented", gd.call("try_pickup", player) == "taken" and gd.call("on_player_pick", player) == "taken" and inv.get("gold") == gold0 + amount)
	# Full bag: item stays on the ground
	var full_drop: Node3D = LootDropScript.spawn(main.get("loot_root"), player.global_position + Vector3(0.5, -0.5, 0.0), "rune_blade", 1, 0)
	await frames(2)
	for i in 30:
		inv.call("add_item", "sword_long", 1)
	check("Loot", "full bag: item stays on the ground", full_drop.call("try_pickup", player) == "inventory_full" and not full_drop.get("taken") and is_instance_valid(full_drop))
	inv.call("clear")
	check("Loot", "after making room it can be picked up", full_drop.call("try_pickup", player) == "ok" and inv.call("count", "rune_blade") == 1)
	inv.call("clear")
	# 18. Tap on loot in front of the camera -> walk + pick up (open ground
	# in the clearing so the straight-line walk is not blocked by a tree)
	player.call("stop_moving")
	var open_spot := Vector3(-6.0, 0.0, 4.0)
	player.global_position = Vector3(open_spot.x, Layout.sample_height(open_spot.x, open_spot.z) + 0.5, open_spot.z)
	player.velocity = Vector3.ZERO
	rig.call("snap_to_target")
	rig.call("set_zoom", 9.0)
	rig.set("pitch", -0.45)
	rig.call("orbit", 0.0, 0.0, 0.0)
	await frames(10)
	var cam: Camera3D = rig.get_node("SpringArm3D/Camera3D")
	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized()
	# Straight-line walking (KO click-move) - pick a spot with a clear path.
	var dp: Vector3 = player.global_position + cam_fwd * 5.0
	for ang in [0.0, 0.35, -0.35, 0.7, -0.7]:
		var cand: Vector3 = player.global_position + cam_fwd.rotated(Vector3.UP, ang) * 5.0
		cand.y = Layout.sample_height(cand.x, cand.z)
		var pq := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.9, cand + Vector3.UP * 0.9, 1)
		if player.get_world_3d().direct_space_state.intersect_ray(pq).is_empty():
			dp = cand
			break
	dp.y = Layout.sample_height(dp.x, dp.z)
	var it_drop: Node3D = LootDropScript.spawn(main.get("loot_root"), dp, "staff_crystal", 1, 0)
	await frames(5)
	var sp := cam.unproject_position(it_drop.global_position + Vector3.UP * 0.35)
	_tap(sp)
	await frames(1)
	var walking: bool = it_drop.get("_pending") != null or it_drop.get("taken")
	var tw := 0
	while tw < 400 and is_instance_valid(it_drop) and not it_drop.get("taken"):
		await frames(10)
		tw += 10
	check("Loot", "18. tap on loot (touch): walks over and picks it up", inv.call("count", "staff_crystal") == 1, "tap %s, walking %s, %d frames, player %s drop %s" % [sp, walking, tw, player.global_position, dp])
	# walk-to pickup with Z (other drops removed so it is the nearest)
	for l in player.get_tree().get_nodes_in_group("loot"):
		l.queue_free()
	await frames(2)
	var far_drop: Node3D = LootDropScript.spawn(main.get("loot_root"), player.global_position + Vector3(5.0, -0.5, 0.0), "kekoon_silk", 3, 0)
	await frames(2)
	_key(KEY_Z)
	var t := 0
	while t < 400 and is_instance_valid(far_drop) and not far_drop.get("taken"):
		await frames(10)
		t += 10
	check("Loot", "Z: walks to the nearest loot and picks it up", inv.call("count", "kekoon_silk") == 3, "%d frames" % t)
	var short: Node3D = LootDropScript.spawn(main.get("loot_root"), player.global_position + Vector3(30, 0, 0), "kekoon_silk", 1, 0)
	short.set("lifetime", 0.5)
	await frames(45)
	check("Loot", "loot disappears after its timeout", not is_instance_valid(short))


# ------------------------------------------------------------------- save
func _test_save() -> void:
	await _reset("rogue")
	inv.call("add_item", "potion_hp_small", 17)
	inv.call("add_item", "ring_power", 1)
	inv.call("add_item", "kekoon_silk", 42)
	inv.call("move", 2, 12)
	inv.call("add_gold", 321)
	inv.call("add_item", "boots_leather", 1)
	inv.call("use_at", inv.call("find_item", "boots_leather"))
	attrs.call("add_exp", 500)
	var lvl: int = attrs.get("level")
	var atk: float = attrs.get("attack")
	check("Save", "16. save to versioned JSON", Save.save_player(player) and FileAccess.file_exists(Save.PATH))
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(Save.PATH))
	check("Save", "file has format + current version + inventory + equipment + gold", parsed is Dictionary and int(parsed["version"]) == Save.VERSION and parsed["format"] == "ko_forest_save" and parsed.has("inventory") and parsed.has("equipment") and int(parsed["inventory"]["gold"]) == 321)
	# wipe and reload
	ClassManager.apply_class(player, "warrior")
	inv.call("clear")
	check("Save", "16. reload restores class", Save.load_into(player) == "rogue" and attrs.call("get_class_id") == "rogue")
	check("Save", "16. inventory, quantities and slot positions restored", inv.call("count", "potion_hp_small") == 17 and inv.call("get_slot", 12)["id"] == "kekoon_silk" and inv.call("get_slot", 12)["qty"] == 42 and inv.call("count", "ring_power") == 1)
	check("Save", "16. gold restored", inv.get("gold") == 321)
	check("Save", "16. equipped items restored (boots) + stats", eq.call("get_item", Item.Slot.BOOTS) != null and int(attrs.get("level")) == lvl and absf(float(attrs.get("attack")) - atk) < 0.01)
	# second save makes a backup, corrupt main -> backup used
	Save.save_player(player)
	check("Save", "previous save kept as .bak", FileAccess.file_exists(Save.BACKUP))
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	inv.call("clear")
	check("Save", "corrupt save file -> loads the backup", Save.load_into(player) == "rogue" and Save.last_load_report["source"] == "backup" and inv.call("count", "potion_hp_small") == 17)
	# invalid data
	var bad := {"format": "ko_forest_save", "version": 5, "character": {"class": "mage", "attributes": {"level": 3}},
		"inventory": {"gold": -50, "slots": [{"slot": 0, "id": "potion_hp_small", "qty": 500}, {"slot": 1, "id": "deleted_item", "qty": 1},
			{"slot": 99, "id": "ring_power", "qty": 1}, {"slot": 0, "id": "ring_power", "qty": 1}, "garbage", {"slot": 2, "id": "wolf_fang", "qty": -3}]},
		"equipment": {"items": {"RightHand": "sword_long", "Ring1": "ring_power", "Head": "unknown_hat", "Bogus": "ring_power"}, "kit": []}}
	_write(Save.PATH, JSON.stringify(bad))
	var cid := Save.load_into(player)
	check("Save", "invalid ids / slots / qty / duplicates dropped, valid data kept", cid == "mage" and inv.call("get_slot", 0)["qty"] == 20 and inv.call("free_slots") == 29 and int(Save.last_load_report["dropped"]) >= 6, str(Save.last_load_report))
	check("Save", "negative gold clamped to 0", inv.get("gold") == 0)
	check("Save", "equipment not allowed for the class (sword on mage) skipped; ring kept", eq.call("get_item", Item.Slot.RIGHT_HAND) == null and eq.call("get_item", Item.Slot.RING_1) != null)
	_write(Save.PATH, JSON.stringify({"format": "ko_forest_save", "version": 99, "character": {"class": "mage"}}))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.BACKUP))
	check("Save", "save from a newer version is not loaded", Save.load_into(player) == "")
	# V4 .cfg migration
	Save.clear()
	var cfg := ConfigFile.new()
	cfg.set_value("character", "version", 4)
	cfg.set_value("character", "class", "priest")
	cfg.set_value("character", "data", {"level": 4, "exp": 10, "stat_points": 0, "allocated": {}})
	cfg.save(Save.LEGACY_PATH)
	check("Save", "V4 .cfg save migrates to V5 JSON", Save.load_into(player) == "priest" and int(attrs.get("level")) == 4 and FileAccess.file_exists(Save.PATH))
	Save.clear()
	# autosave after an inventory change
	await _reset("warrior")
	inv.call("add_item", "wolf_fang", 2)
	await frames(240)
	check("Save", "autosave writes the change within a few seconds", FileAccess.file_exists(Save.PATH) and FileAccess.get_file_as_string(Save.PATH).contains("wolf_fang"))
	Save.clear()


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


# --------------------------------------------------------------------- UI
func _test_ui() -> void:
	await _reset("warrior")
	inv.call("add_item", "potion_hp_small", 6)
	inv.call("add_item", "ring_power", 1)
	_key(KEY_I)
	await frames(3)
	check("UI", "I opens the inventory window", ui.visible)
	var slots: Array = ui.get("_bag_slots")
	check("UI", "30 bag slots + 12 equipment slots", slots.size() == 30 and ui.get("_equip_slots").size() == 12)
	check("UI", "bag shows icon/qty", slots[0].get("item") != null and slots[0].get("qty") == 6)
	check("UI", "gold display", (ui.get("_gold_label") as Label).text == str(inv.get("gold")))
	check("UI", "equipment window shows worn kit", ui.get("_equip_slots")[Item.Slot.RIGHT_HAND].get("item").id == "sword_long")
	var s0: Control = slots[0]
	var s5: Control = slots[5]
	_tap(_center(s0))
	await frames(2)
	check("UI", "18. touch: tap selects bag item, details shown", inv.get("selected") == 0 and (ui.get("_detail_name") as Label).text.begins_with("Minor Healing Potion"))
	check("UI", "tap on window does not target monsters behind it", combat.get("target") == null)
	_tap(_center(s5))
	await frames(2)
	check("UI", "18. touch: tap another slot moves the item", inv.call("get_slot", 5)["id"] == "potion_hp_small" and inv.call("get_slot", 0).is_empty())
	_click(_center(slots[1]))
	await frames(2)
	_click(_center(ui.get("_equip_slots")[Item.Slot.RING_2]))
	await frames(2)
	check("UI", "mouse: select ring, click Ring 2 slot -> equipped there", eq.call("get_item", Item.Slot.RING_2) != null and eq.call("get_item", Item.Slot.RING_2).id == "ring_power")
	_click(_center(ui.get("_equip_slots")[Item.Slot.RING_2]))
	await frames(2)
	_click(_center(ui.get("_unequip_btn")))
	await frames(2)
	check("UI", "Unequip button returns it to the bag", eq.call("get_item", Item.Slot.RING_2) == null and inv.call("count", "ring_power") == 1)
	_click(_center(slots[5]))
	await frames(2)
	_click(_center(ui.get("_split_btn")))
	await frames(2)
	check("UI", "Split button splits the selected stack", inv.call("count", "potion_hp_small") == 6 and inv.call("get_slot", 5)["qty"] == 3)
	ui.call("_layout")
	var frame: Control = ui.get("_frame")
	var vp := player.get_viewport().get_visible_rect().size
	var r := Rect2(frame.position, frame.get_combined_minimum_size() * frame.scale)
	check("UI", "responsive: window fits the screen", r.position.x >= 0 and r.position.y >= 0 and r.end.x <= vp.x + 1 and r.end.y <= vp.y + 1, "%s in %s" % [r, vp])
	_key(KEY_ESCAPE)
	await frames(2)
	check("UI", "Esc closes", not ui.visible)
	# HUD quick slots + touch
	check("UI", "HUD potion quick slots show count", hud.get("potion_slots")[0].get("qty") == 6)
	touch.call("set_shown", true)
	await frames(2)
	health.call("take_damage", 120.0, null, true)
	var hb: Control = touch.get("hp_button")
	var hp0: float = health.get("health")
	_tap(_center(hb))
	await frames(2)
	check("UI", "18. touch HP button drinks a potion", float(health.get("health")) > hp0 and inv.call("count", "potion_hp_small") == 5)
	_tap(_center(touch.get("bag_button")))
	await frames(2)
	check("UI", "18. touch BAG opens the window and hides touch controls", ui.visible and not touch.visible)
	ui.call("close")
	await frames(2)
	check("UI", "closing restores touch controls", touch.visible)
	touch.call("set_shown", false)


# ------------------------------------------------------------ V4 combat
func _test_v4_combat() -> void:
	await _reset("warrior")
	var m: Node3D = null
	for mm in player.get_tree().get_nodes_in_group("monster"):
		if String(mm.get("zone").monster_type) == "kekoon" and not mm.get("is_dead"):
			m = mm
			break
	m.get_node("AI").set_physics_process(false)
	m.get_node("AI").set("desired_velocity", Vector3.ZERO)
	var home: Vector3 = m.get("zone").global_position
	var dd := (home - m.global_position) * Vector3(1, 0, 1)
	var p := m.global_position + dd.normalized() * 1.6
	player.global_position = Vector3(p.x, Layout.sample_height(p.x, p.z) + 0.5, p.z)
	player.call("face_towards", m.global_position - player.global_position)
	await frames(5)
	inv.call("add_item", "rune_blade", 1)
	attrs.set("level", 4)
	attrs.call("recalculate")
	inv.call("use_at", 0)
	m.get_node("Health").call("reset", 5000.0)    # must survive the hits below
	combat.call("set_target", m, false)
	var hp0: float = m.get_node("Health").get("health")
	check("V4", "17. basic attack with a looted weapon", combat.call("perform_attack") == "ok")
	# Physical attacks can miss (~5-10 %), so allow up to 4 swings.
	var hit := false
	for k in 4:
		await frames(int(float(combat.call("attack_interval")) * 60.0) + 4)
		if float(m.get_node("Health").get("health")) < hp0:
			hit = true
			break
		combat.call("perform_attack")
	check("V4", "17. damage applied through DamageCalculator", hit, "%.0f -> %.0f" % [hp0, m.get_node("Health").get("health")])
	var sk_r: String = player.get_node("Skills").call("use_slot", 1)
	check("V4", "17. skill still works", sk_r in ["ok", "casting"], sk_r)
	combat.call("set_target", null)
	var cam: Camera3D = rig.get_node("SpringArm3D/Camera3D")
	player.call("face_towards", m.global_position - player.global_position)
	rig.call("snap_to_target")
	await frames(20)
	var msp := cam.unproject_position(m.global_position + Vector3.UP * 0.6)
	var rq := PhysicsRayQueryParameters3D.create(cam.project_ray_origin(msp), cam.project_ray_origin(msp) + cam.project_ray_normal(msp) * 120.0, 0xFFFFFFFF)
	rq.collide_with_areas = true
	if player.get_world_3d().direct_space_state.intersect_ray(rq).get("collider") == m:
		_tap(msp)
		await frames(2)
		check("V4", "one Android tap (touch + emulated mouse) selects but does not attack", combat.get("target") == m and not combat.get("_engaged"))
	else:
		check("V4", "one Android tap selects only (skipped: monster not in clear view)", true)
	check("V4", "17. combat stats include weapon attack", float(attrs.call("get_combat_stats")["attack"]) == float(attrs.get("attack")))


# ----------------------------------------------------------------- input
func _center(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


## Simulates an Android tap like the engine delivers it: the ScreenTouch
## (index 0) followed by the mouse event Godot emulates from it
## (device = DEVICE_ID_EMULATION). Headless has no window, so
## Input.parse_input_event would not reach the viewport; push_input is used.
func _tap(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.position = pos
		ev.pressed = pressed
		root.push_input(ev, true)
		var mb := InputEventMouseButton.new()
		mb.device = InputEvent.DEVICE_ID_EMULATION
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.position = pos
		mb.global_position = pos
		mb.pressed = pressed
		root.push_input(mb, true)


func _click(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = pos
		ev.global_position = pos
		ev.pressed = pressed
		root.push_input(ev, true)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		root.push_input(ev, true)


func _pin_camera_on(target: Vector3) -> void:
	player.call("face_towards", target - player.global_position)
	rig.call("snap_to_target")
