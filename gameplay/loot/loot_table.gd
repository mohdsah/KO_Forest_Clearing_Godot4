class_name LootTable
extends Resource
## V5: what one monster type drops. One table per monster type in
## gameplay/loot/tables/<type>.tres (see LootDatabase).
## Roll: gold (chance, range scaled by level), then `rolls` item rolls - each
## succeeds with `drop_chance`, picks a rarity by `rarity_weights`, then an
## entry of that rarity (falls back to lower rarities) by `weight`.

@export_range(0.0, 1.0) var gold_chance := 0.8
@export var gold_min := 3
@export var gold_max := 10
## Extra gold range per monster level above 1 (both ends).
@export var gold_per_level := 1.5
@export var rolls := 2
@export_range(0.0, 1.0) var drop_chance := 0.5
## Weights for Common, Uncommon, Rare, Epic, Legendary.
@export var rarity_weights: PackedFloat32Array = PackedFloat32Array([70, 22, 7, 1, 0])
## [{"id": "potion_hp_small", "weight": 3.0, "min": 1, "max": 2}, ...]
@export var entries: Array[Dictionary] = []
