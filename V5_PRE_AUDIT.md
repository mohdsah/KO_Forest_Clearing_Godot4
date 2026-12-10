# V5 Pre-Audit (Inventory & Equipment)

Audited on the V4.1 code (commit be62e89). Backup: `KO_Forest_V4_backup.zip` (full tree incl. .git).

## What V4 actually has

| Area | V4 implementation | Gap for V5 |
|---|---|---|
| Item data | `EquipmentItem` (Resource): id, display_name, slot (HEAD/BODY/RIGHT_HAND/LEFT_HAND/BACK), two_handed, visual (placeholder mesh / mesh / scene), stat bonuses, required_level | No description, icon, type, rarity, stack size, prices, class restrictions. No non-equipment items. |
| Item catalogue | `ItemDatabase` – static dict of 15 equipment `.tres` | Needs consumables, quest and misc items + lookups/validation. |
| Equipment | `EquipmentManager` – equips onto 5 model sockets, two-hand/shield rule, `total_bonuses()`, `equipment_changed` | Only 5 slots; no gloves/boots/jewellery/belt; `equip()` fails when a slot has no socket; no class check; replaced items are destroyed (no inventory). |
| Stats | `CharacterAttributes.recalculate()` sums equipment bonuses on `equipment_changed` | Item `magic_power` bonus not supported. |
| Class change | `CharacterClassManager.apply_class` unequips everything and equips the class kit | Would destroy items the player found → must move them to the inventory. |
| Debug equipment cycling | V3 status panel "tap to change" cycles every catalogue item for the 5 visual slots (V3 test depends on it) | Kept as a demo/debug feature; the real path is now the inventory. |
| Monster death | `BaseMonster._on_died` (guarded by `is_dead`) grants EXP once | No loot/gold. Loot must be added inside the same guarded block. |
| Picking | `CombatManager._try_pick` ray against monsters (layer 3) + terrain | Needs loot and vendor picking (new layer 5). |
| HP/MP | `HealthComponent.heal`, `CharacterAttributes.mp/use_mp/restore_mp` | Potions can use these directly. |
| Save | `SaveManager` ConfigFile `user://ko_forest_save.cfg`, version 4: class + attributes | No inventory/equipment/gold; not JSON; not atomic. |
| HUD/touch | Hotbar (1–3), touch skill arc, TGT/RUN/STAT | No bag, gold, potion quick slots, shop. |

Nothing required by V5 is missing from V4 in a way that blocks the work; the gaps above are new features.

## Plan / decisions
- `ItemData` base resource (new) – `EquipmentItem` now extends it, so all existing `.tres` keep loading.
- Equipment slots: the V5 list (Main Hand, Off Hand, Helmet, Chest, Gloves, Boots, Earrings, Necklace, Ring 1, Ring 2, Belt) **plus the existing V3 Cape slot** (kept so V3 features are preserved) = 12 slots. Only Head/Body/hands/Cape have model sockets; gloves, boots and jewellery change stats but have no 3D visual (the procedural knight model has no hand/feet sockets).
- Inventory 30 slots (6×5), gold and potion cooldowns in a new `InventoryManager` node on the player.
- Loot tables as `.tres` per monster type; drops are pickable `LootDrop` nodes (layer 5).
- Test vendor NPC in the clearing (buy/sell).
- Save moves to versioned JSON (`user://ko_forest_save.json`, version 5), written atomically with a `.bak`; V4 `.cfg` saves are migrated.
