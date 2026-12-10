# Technical Audit – V5 (Inventory & Equipment)

Pre-audit of the V4 code: V5_PRE_AUDIT.md. Backup of V4 before editing: `KO_Forest_V4_backup.zip`.

## Architecture

```
PlayerCharacter
├─ Attributes   recalculate() sums Equipment.total_bonuses() (now incl. magic_power); restore_mp() for potions
├─ Equipment    EquipmentManager – 12 slots, can_equip / equip_from_inventory / unequip_to_inventory, kit_slots, to/from_dict
├─ Inventory    InventoryManager – 30 slots {id, qty}, gold, potion cooldowns, quick slots, to/from_dict   (NEW)
├─ Combat       CombatManager – picks monsters, loot and NPCs (layer 5); Z pickup; 4/5 potions
└─ ...
Main
├─ Loot (group loot_root)  LootDrop nodes (Area3D, layer 5)          (NEW)
├─ Merchant                VendorNPC (StaticBody3D, layers 1 + 5)   (NEW)
├─ InventoryWindow         CanvasLayer 15 (group inventory_ui)       (NEW)
├─ CharacterHUD            + potion quick slots, Bag button, gold
└─ TouchControls           + HP, MP, BAG, PICK buttons (group touch_controls)
```

Data: `ItemDatabase` (explicit preload list, export-safe) → `ItemData` / `EquipmentItem` `.tres`. Loot: `LootDatabase` → `LootTable` `.tres` per monster type. Shop rules: `Shop` (pure logic, used by the window and tests).

## Rules and safeguards
- **Inventory:** `add_item` fills stacks first and returns the number added (partial adds possible, `inventory_full` signal for the rest). `remove_item` is all-or-nothing. `move` = move / merge (rest stays) / swap. `split` needs a free slot. Empty slots cannot be selected.
- **Gold:** `spend_gold` refuses negative amounts and amounts above the balance; `add_gold` refuses ≤ 0; capped at 999,999,999.
- **Equip from bag:** class → level → slot → displaced items must fit (the freed slot counts). The first displaced item goes into the freed slot (swap); two-handed weapons also return the off-hand item and vice versa. Rings use the free ring slot, else Ring 1.
- **Stats:** every equip/unequip emits `equipment_changed` → `Attributes.recalculate()`. Tests check that attack returns exactly to the previous value after unequip/re-equip.
- **Class change:** free class-kit items (tracked in `kit_slots`) are replaced; other gear goes to the bag; refused when it would not fit (nothing is lost).
- **Loot once:** `BaseMonster._on_died` is guarded by `is_dead`; loot is rolled inside that guard and `drop_loot()` itself has a `loot_dropped` flag. Each `LootDrop` sets `taken` before granting; repeat calls return "taken". Gold drops never fail; item drops stay on the ground if the bag is full.
- **Potions:** refused when dead, level too low, on cooldown, HP/MP full; consumed only on success. Shared cooldown per HP / MP type (3 s).
- **Shop:** buy checks price > 0, gold, space before taking gold; sell checks sell price > 0 (quest items unsellable).
- **Save (JSON v5):** temp file → rename; previous file kept as `.bak`; parse failure or wrong format → `.bak`; newer version → not loaded. Load validates: unknown item ids, out-of-range or duplicate slots, quantity ≤ 0 (dropped), quantity > stack (clamped), gold < 0 (→ 0), equipment in a wrong slot / not allowed for the class / conflicting two-hander (skipped). `last_load_report` counts dropped entries. V4 `.cfg` is migrated and re-saved as JSON. Autosave: 3 s after an inventory/gold/equipment change, plus on `WM_CLOSE_REQUEST`, `APPLICATION_PAUSED`, `APPLICATION_FOCUS_OUT` and Android back.
- **Input:** a touch tap reaches the game twice on Android (ScreenTouch + emulated mouse). The combat picker now ignores emulated mouse events, so a tap on a monster only selects it (V4 would also have attacked on the same tap). Inventory/shop windows use `MOUSE_FILTER_STOP` panels, so taps on them do not reach the world (tested). Touch controls are hidden while the window is open.

## Performance
- Icons: generated once per item on first display (64×64 CPU drawing), cached as `ImageTexture`.
- Loot drops: 2–4 meshes + 1 Label3D each, no lights; Rare+ adds one unshaded additive cylinder. Drops expire (90 s).
- Merchant: 12 box/sphere meshes + the existing knight rig. No new lights or particles. LOW/MED/HIGH presets unchanged.

## Known limitations
- Gloves, boots, earrings, necklace, rings and belt change stats only – the procedural knight model has no hand/feet/jewellery sockets, so they have no 3D visual. Weapons, shields, helmets, chest armour and capes do change the model.
- Moving items is tap-select-then-tap-target (no drag-and-drop).
- Click/tap pickup and walking to the merchant use straight-line movement (V3 click-move); a tree in the way can block the walk.
- The merchant is placed after the navmesh is baked; monsters' pathing does not avoid the stall (they rarely reach the clearing centre).
- The V3 status-panel "tap to change" equipment cycling still exists (V3 tests rely on it). It can put catalogue items on the character without them being in the bag – treat it as a debug/demo feature.
- Single-player only: no trading, no server-side validation; the save is local and editable.
- Tested on the Compatibility renderer (Xvfb + Mesa) and headless only; not yet re-tested on an Android device for V5.
