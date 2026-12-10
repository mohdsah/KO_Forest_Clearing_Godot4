class_name MonsterDatabase
extends RefCounted
## monster_type (as used by MonsterSpawnZone.monster_type) -> MonsterStats.
## Add a new monster: create stats/<type>.tres and add a line here.

const STATS := {
	"wolf": preload("res://gameplay/stats/wolf.tres"),
	"kekoon": preload("res://gameplay/stats/kekoon.tres"),
	"bandicoot": preload("res://gameplay/stats/bandicoot.tres"),
	"bulture": preload("res://gameplay/stats/bulture.tres"),
	"werewolf": preload("res://gameplay/stats/werewolf.tres"),
	"gavolt": preload("res://gameplay/stats/gavolt.tres"),
	"silan": preload("res://gameplay/stats/silan.tres"),
	"lycan": preload("res://gameplay/stats/lycan.tres"),
}


static func get_stats(monster_type: String) -> Resource:
	return STATS.get(monster_type.to_lower(), STATS["wolf"])
