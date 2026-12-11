# Technical Audit – V6 (NPC, Quest & Village)

## Pre-change audit (V5, commit e0c4385)
Pulled `main` (it was at e0c4385, nothing newer) and backed it up (`KO_Forest_V5_backup.zip`). What V5 already had and V6 reuses instead of duplicating:

| Need | V5 system reused |
|---|---|
| Kill objectives | `BaseMonster._on_died` (once-only guard, killer credited, also DoT kills) – one extra call to the killer's `Quests` node |
| Collect objectives | `InventoryManager.changed` + `count()`; quest drops use V5 `LootDrop` and V5 pickup |
| Rewards | `CharacterAttributes.add_exp` (level-ups), `InventoryManager.add_gold / add_item` (partial adds return the amount) |
| Merchant | V5 `VendorNPC` + shop window – now a subclass of the new NPC class with the same API |
| Picking | `CombatManager._try_pick` already calls `on_player_pick` on layer-5 objects – NPCs and herbs just implement it |
| Save | V5 versioned JSON (atomic write, `.bak`, validation) – a `quests` block was added, version 5 → 6 |
| Map | V2 POI system (`Layout.POIS`) – the village is a new POI, so trees, the spur trail and a signpost come for free |

Missing in V5 (implemented in V6): NPC framework, dialogue, quests, herb items/gathering, location triggers, a village, navmesh-based click-to-move for the player.

## Architecture

```
ForestMap
└─ Village (forest_village.gd)          buildings, fence, well, props: 1 mesh + 1 StaticBody3D (navmesh source)
Main
├─ Village (runtime)                     5 NPCs, 6 HerbNodes, 3 QuestLocations, gate sign
├─ Dialogue  (DialogueManager)           pages built from NPCData + QuestManager state
└─ QuestWindow                           Available / Active / Completed
PlayerCharacter
└─ Quests (QuestManager)                 active, completed, flags, pending_rewards
```

- **Village:** POI `village` at angle 3.10 rad, 57 m from the centre (west forest, between the Bandicoot Burrow and the west trail). The terrain is levelled only within 13.5 m (blending out to 18.5 m); everywhere else the height function is unchanged (tested at every monster zone). No monster zone is within 25 m of the village centre. Layout data lives in `village_layout.gd` (buildings, NPC spawns, player spawn, herb spots, quest locations).
- **NPC:** `NPC.tscn` + `npc.gd` + `NPCData` (`gameplay/npc/data/*.tres`). Types: Quest Giver (Elder Maren), Merchant (Aldric), Blacksmith (Brom, shop via dialogue "Trade"), Village Guard (Tomas), General NPC (Lina). Name/title label, quest marker (! ? …), interaction prompt, idle bob/sway, turns to face a nearby player, speech bubbles, walk-to-then-interact.
- **Quests:** `QuestData` (`characters/quests/data/*.tres`), `QuestDatabase` with `validate()` against the real item, monster, NPC and location ids. 7 quests: Forest Patrol, Herb Collection, Lost Supplies, Village Messenger, Scout the Old Shrine, Forest Guardian (lycan → rare class weapon), Wolf Culling (repeatable).
- **Rewards exactly once:** `turn_in` removes the quest from `active` and records it in `completed` before paying; a second call returns `not_active`. One-time quests in `completed` can never be accepted again; on load, an "active" entry for a completed one-time quest is dropped.
- **Full bag:** EXP and gold are always paid; items that do not fit go to `pending_rewards` (saved), shown in the HUD tracker and claimable with "Claim rewards" in the quest window. Nothing is deleted.
- **Player navigation:** `move_to` now follows a navmesh path (`NavigationServer3D.map_get_path`) when the map is ready, so walking to an NPC goes around the well, houses and fence. Straight line as fallback.

## Performance (Android)
- Village: one merged mesh with the shared vertex-colour material (1 draw call + shadow), 87 primitive colliders (measured by the test), no lights, no particles, no textures. Draw calls in the clearing stayed in the same range as V5 (LOW ~130–180 with UI, Compatibility renderer).
- NPCs: 5 knight rigs (same as the player model), Label3Ds; proximity checks every 0.2 s.
- Herb nodes: tiny meshes, no shadows.

## Known limitations
- Talk/turn-in text is English only.
- The village gate is the only entrance; the fence blocks the rest (intended). Monsters' navmesh also includes the village, but monsters stay leashed to their camps.
- Quest NPC markers update on quest/level changes, not on every frame.
- No timed or failable quests; "cancelled" = abandon from the dialogue or the quest window (progress lost, items kept).
- The Blacksmith shop reuses the V5 shop window (no repair/upgrade system).
- Not yet tested on a phone.
