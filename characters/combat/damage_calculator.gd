class_name DamageCalculator
extends RefCounted
## Central damage / healing formulas for players, monsters and skills.
## Inputs are "combat stats" dictionaries:
##   {level, attack, magic_power, defense, magic_defense, crit_chance, evasion}
## (CharacterAttributes.get_combat_stats() / BaseMonster.get_combat_stats()).
##
##   hit?      miss = clamp(BASE_MISS + evasion + 2% per level the defender is
##             above the attacker, 0, 0.75); magic and heals never miss
##   raw       physical: attack * power + flat   magic: magic_power * power + flat
##   level     x clamp(1 + 3% * (attacker - defender level), 0.7, 1.3)
##   defence   x 100 / (100 + defence)           (magic uses magic_defense)
##   crit      x CRIT_MULTIPLIER with chance crit_chance (+ bonus)
##   variation x random 0.9 .. 1.1
##   result    >= 1 when it hits, never negative / NaN

enum Kind { PHYSICAL, MAGIC, HEAL }

const BASE_MISS := 0.05
const MISS_PER_LEVEL := 0.02
const LEVEL_FACTOR := 0.03
const CRIT_MULTIPLIER := 1.75
const VARIATION := 0.1


static func _f(d: Dictionary, key: String, default := 0.0) -> float:
	var v = d.get(key, default)
	if v == null:
		return default
	var x := float(v)
	return default if is_nan(x) or is_inf(x) else x


static func level_modifier(attacker_level: float, defender_level: float) -> float:
	return clampf(1.0 + LEVEL_FACTOR * (attacker_level - defender_level), 0.7, 1.3)


static func miss_chance(attacker: Dictionary, defender: Dictionary) -> float:
	var diff := maxf(0.0, _f(defender, "level", 1.0) - _f(attacker, "level", 1.0))
	return clampf(BASE_MISS + _f(defender, "evasion") + MISS_PER_LEVEL * diff, 0.0, 0.75)


## Returns {amount: float, hit: bool, crit: bool, kind: int}.
## options: power (multiplier, default 1), flat (added), crit_bonus, can_miss,
##          rng (RandomNumberGenerator; global randf() if absent)
static func calculate(attacker: Dictionary, defender: Dictionary, kind: int, options := {}) -> Dictionary:
	var rng: RandomNumberGenerator = options.get("rng")
	var power := maxf(0.0, _f(options, "power", 1.0))
	var flat := maxf(0.0, _f(options, "flat", 0.0))
	var result := {"amount": 0.0, "hit": true, "crit": false, "kind": kind}
	if kind == Kind.HEAL:
		var heal := (_f(attacker, "magic_power") * power + flat) * _roll(rng, 1.0 - VARIATION, 1.0 + VARIATION)
		result["amount"] = maxf(0.0, heal)
		return result
	var can_miss: bool = options.get("can_miss", kind == Kind.PHYSICAL)
	if can_miss and _roll(rng, 0.0, 1.0) < miss_chance(attacker, defender):
		result["hit"] = false
		return result
	var raw: float
	var def: float
	if kind == Kind.MAGIC:
		raw = _f(attacker, "magic_power") * power + flat
		def = _f(defender, "magic_defense")
	else:
		raw = _f(attacker, "attack") * power + flat
		def = _f(defender, "defense")
	var dmg := raw * level_modifier(_f(attacker, "level", 1.0), _f(defender, "level", 1.0))
	dmg *= 100.0 / (100.0 + maxf(0.0, def))
	var crit_chance := clampf(_f(attacker, "crit_chance") + _f(options, "crit_bonus"), 0.0, 1.0)
	if _roll(rng, 0.0, 1.0) < crit_chance:
		dmg *= CRIT_MULTIPLIER
		result["crit"] = true
	dmg *= _roll(rng, 1.0 - VARIATION, 1.0 + VARIATION)
	result["amount"] = maxf(1.0, dmg) if not is_nan(dmg) else 1.0
	return result


static func _roll(rng: RandomNumberGenerator, a: float, b: float) -> float:
	return rng.randf_range(a, b) if rng != null else randf_range(a, b)
