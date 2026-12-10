class_name SaveManager
extends RefCounted
## Minimal local save (single player): class + attributes snapshot.
## File: user://ko_forest_save.cfg  (no accounts / online login in V4)

const PATH := "user://ko_forest_save.cfg"
const ClassManager = preload("res://characters/classes/character_class_manager.gd")


static func has_save() -> bool:
	return FileAccess.file_exists(PATH)


static func clear() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


static func save_player(player: Node) -> bool:
	var attrs := player.get_node(^"Attributes")
	var cfg := ConfigFile.new()
	cfg.set_value("character", "version", 4)
	cfg.set_value("character", "class", attrs.call(&"get_class_id"))
	cfg.set_value("character", "data", attrs.call(&"to_dict"))
	return cfg.save(PATH) == OK


## Returns the saved class id ("" if none). Applies class + progress.
static func load_into(player: Node) -> String:
	if not has_save():
		return ""
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return ""
	var cid := str(cfg.get_value("character", "class", ""))
	if ClassManager.get_class_data(cid) == null:
		return ""
	ClassManager.apply_class(player, cid)
	var data = cfg.get_value("character", "data", {})
	if data is Dictionary:
		player.get_node(^"Attributes").call(&"from_dict", data)
	return cid


static func saved_class() -> String:
	var cfg := ConfigFile.new()
	if not has_save() or cfg.load(PATH) != OK:
		return ""
	return str(cfg.get_value("character", "class", ""))
