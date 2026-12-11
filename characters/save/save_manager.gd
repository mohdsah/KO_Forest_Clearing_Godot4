class_name SaveManager
extends RefCounted
## Local single-player save (no accounts / online login). Prototype
## persistence only - not an authoritative server database.
##
## V5 format: versioned JSON in user://ko_forest_save.json
##   {"format": "ko_forest_save", "version": 5, "saved_at": unix,
##    "character": {"class": id, "attributes": {...}},
##    "inventory": {"slots": [{"slot": i, "id": s, "qty": n}], "gold": n, "quick": [id, id]},
##    "equipment": {"items": {"RightHand": id, ...}, "kit": ["RightHand", ...]},
##    "quests": {"active": {id: {"progress": [..]}}, "completed": {id: n}, "flags": {}, "pending": [...]}}  (V6)
## Written atomically (temp file + rename) and the previous save is kept as
## .bak; a corrupt main file falls back to the .bak. Item ids, slots and
## quantities are validated on load. V4 .cfg saves are migrated.

const PATH := "user://ko_forest_save.json"
const BACKUP := "user://ko_forest_save.json.bak"
const TEMP := "user://ko_forest_save.json.tmp"
const LEGACY_PATH := "user://ko_forest_save.cfg"
const FORMAT := "ko_forest_save"
## 6 = V6 (adds "quests"). V5 files (no quests) still load.
const VERSION := 6
const ClassManager = preload("res://characters/classes/character_class_manager.gd")

## Report of the last load (entries dropped by validation, source file).
static var last_load_report := {}


static func has_save() -> bool:
	return FileAccess.file_exists(PATH) or FileAccess.file_exists(BACKUP) or FileAccess.file_exists(LEGACY_PATH)


static func clear() -> void:
	for p in [PATH, BACKUP, TEMP, LEGACY_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


static func build_data(player: Node) -> Dictionary:
	var attrs := player.get_node(^"Attributes")
	var data := {
		"format": FORMAT, "version": VERSION, "saved_at": int(Time.get_unix_time_from_system()),
		"character": {"class": attrs.call(&"get_class_id"), "attributes": attrs.call(&"to_dict")},
	}
	var inv := player.get_node_or_null(^"Inventory")
	if inv != null:
		data["inventory"] = inv.call(&"to_dict")
	var eq := player.get_node_or_null(^"Equipment")
	if eq != null:
		data["equipment"] = eq.call(&"to_dict")
	var qm := player.get_node_or_null(^"Quests")
	if qm != null:
		data["quests"] = qm.call(&"to_dict")
	return data


static func save_player(player: Node) -> bool:
	var text := JSON.stringify(build_data(player), "  ")
	var f := FileAccess.open(TEMP, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	var g_path := ProjectSettings.globalize_path(PATH)
	if FileAccess.file_exists(PATH):
		var g_bak := ProjectSettings.globalize_path(BACKUP)
		if FileAccess.file_exists(BACKUP):
			DirAccess.remove_absolute(g_bak)
		DirAccess.rename_absolute(g_path, g_bak)
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(TEMP), g_path) == OK


## Parses and checks a save file; {} if missing/corrupt/wrong format.
static func read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var parsed = json.data
	if not (parsed is Dictionary):
		return {}
	if parsed.get("format", "") != FORMAT or not (parsed.get("version") is float or parsed.get("version") is int):
		return {}
	if int(parsed["version"]) > VERSION:
		push_warning("Save file is from a newer version (%d)" % int(parsed["version"]))
		return {}
	return parsed


static func read_best() -> Dictionary:
	var d := read_file(PATH)
	if not d.is_empty():
		d["_source"] = "main"
		return d
	d = read_file(BACKUP)
	if not d.is_empty():
		d["_source"] = "backup"
		return d
	return _read_legacy()


## V4 ConfigFile save -> V5 dictionary (no inventory/equipment yet).
static func _read_legacy() -> Dictionary:
	if not FileAccess.file_exists(LEGACY_PATH):
		return {}
	var cfg := ConfigFile.new()
	if cfg.load(LEGACY_PATH) != OK:
		return {}
	var attrs_d = cfg.get_value("character", "data", {})
	return {"format": FORMAT, "version": 4, "_source": "legacy_cfg",
		"character": {"class": str(cfg.get_value("character", "class", "")), "attributes": attrs_d if attrs_d is Dictionary else {}}}


## Returns the saved class id ("" if none / invalid). Applies class,
## progress, inventory, gold and equipment.
static func load_into(player: Node) -> String:
	last_load_report = {}
	var d := read_best()
	if d.is_empty():
		return ""
	var ch = d.get("character", {})
	if not (ch is Dictionary):
		return ""
	var cid := str(ch.get("class", ""))
	if ClassManager.get_class_data(cid) == null:
		return ""
	var inv := player.get_node_or_null(^"Inventory")
	if inv != null:
		inv.call(&"clear")
	ClassManager.apply_class(player, cid)
	var a = ch.get("attributes", {})
	if a is Dictionary:
		player.get_node(^"Attributes").call(&"from_dict", a)
	var dropped := 0
	if inv != null and d.get("inventory") is Dictionary:
		dropped += int(inv.call(&"from_dict", d["inventory"]))
	var eq := player.get_node_or_null(^"Equipment")
	if eq != null and d.get("equipment") is Dictionary:
		dropped += int(eq.call(&"from_dict", d["equipment"]))
	# V6 quests (after the inventory: collect progress is counted from it).
	var qm := player.get_node_or_null(^"Quests")
	if qm != null:
		dropped += int(qm.call(&"from_dict", d["quests"] if d.get("quests") is Dictionary else {}))
	player.get_node(^"Attributes").call(&"recalculate")
	player.get_node(^"Attributes").call(&"restore_full")
	last_load_report = {"source": d.get("_source", ""), "version": int(d.get("version", 0)), "dropped": dropped}
	if d.get("_source", "") == "legacy_cfg" or int(d.get("version", 0)) < VERSION:
		save_player(player)          # migrate V4 .cfg / V5 JSON -> current version
	return cid


static func saved_class() -> String:
	var d := read_best()
	var ch = d.get("character", {})
	return str(ch.get("class", "")) if ch is Dictionary else ""
