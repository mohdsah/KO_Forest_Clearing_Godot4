class_name LootDatabase
extends RefCounted
## V5: loot tables per monster type + the roll. Explicit preload list so it
## works in exported builds.

const Db = preload("res://characters/equipment/item_database.gd")

const TABLES := {
	"kekoon": preload("res://gameplay/loot/tables/kekoon.tres"),
	"bandicoot": preload("res://gameplay/loot/tables/bandicoot.tres"),
	"wolf": preload("res://gameplay/loot/tables/wolf.tres"),
	"bulture": preload("res://gameplay/loot/tables/bulture.tres"),
	"silan": preload("res://gameplay/loot/tables/silan.tres"),
	"werewolf": preload("res://gameplay/loot/tables/werewolf.tres"),
	"gavolt": preload("res://gameplay/loot/tables/gavolt.tres"),
	"lycan": preload("res://gameplay/loot/tables/lycan.tres"),
}


static func get_table(monster_type: String) -> Resource:
	return TABLES.get(monster_type)


## Returns {"gold": int, "items": [{"id": String, "qty": int}, ...]}.
static func roll(table: Resource, level: int, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"gold": 0, "items": []}
	if table == null:
		return out
	if rng.randf() < table.gold_chance:
		var extra: float = table.gold_per_level * maxi(0, level - 1)
		out["gold"] = maxi(1, int(round(rng.randf_range(table.gold_min + extra, table.gold_max + extra))))
	for r in table.rolls:
		if rng.randf() >= table.drop_chance:
			continue
		var rarity := pick_rarity(table.rarity_weights, rng)
		var e := pick_entry(table.entries, rarity, rng)
		if e.is_empty():
			continue
		var qty := rng.randi_range(int(e.get("min", 1)), maxi(int(e.get("min", 1)), int(e.get("max", 1))))
		out["items"].append({"id": str(e["id"]), "qty": qty})
	return out


static func pick_rarity(weights: PackedFloat32Array, rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for w in weights:
		total += maxf(0.0, w)
	if total <= 0.0:
		return 0
	var x := rng.randf() * total
	for i in weights.size():
		x -= maxf(0.0, weights[i])
		if x < 0.0:
			return i
	return 0


## Entry of exactly `rarity`; if the table has none, the next lower rarity.
static func pick_entry(entries: Array, rarity: int, rng: RandomNumberGenerator) -> Dictionary:
	for r in range(rarity, -1, -1):
		var pool: Array = []
		var total := 0.0
		for e in entries:
			var it: Resource = Db.get_item(str(e.get("id", "")))
			if it != null and it.rarity == r:
				pool.append(e)
				total += float(e.get("weight", 1.0))
		if pool.is_empty():
			continue
		var x := rng.randf() * total
		for e in pool:
			x -= float(e.get("weight", 1.0))
			if x < 0.0:
				return e
		return pool[-1]
	return {}
