# Changelog

## V6.0 (2026-12-11) – NPC, Quest & Village

Built on V5 (commit e0c4385). Details: TECHNICAL_AUDIT_V6.md, TEST_REPORT_V6.md.

### Added
- **Greenleaf Village** (`maps/forest_clearing/Village/`): original procedural village in a levelled forest glade west of the clearing – gate arch with sign, palisade, main square with well, merchant house with market stall, open blacksmith forge (anvil, forge, weapon rack), Elder's house with quest board, benches, lantern posts, cart, hay, barrels, crates, flower beds. Collision for every solid part, part of the navmesh. New spur trail + signpost ("Greenleaf Village") from the ring trail.
- **NPC system** (`gameplay/npc/`): `NPCData` resource + reusable `NPC.tscn`; 5 NPCs of the 5 types (Quest Giver, Merchant, Blacksmith, Village Guard, General NPC); interaction range, click/tap/E, prompt, idle animation, facing the player, quest markers, speech bubbles.
- **DialogueManager** (`ui/dialogue/`): NPC name + text, multiple lines with Next/Back, choice buttons, Accept / Decline / Complete quest / Trade / Goodbye, conditions from player level and quest state; mouse, keyboard (Space, ←, 1–9, Esc) and touch.
- **Quests** (`characters/quests/`): `QuestData`, `QuestDatabase` (with id validation), `QuestManager` (available, accept, decline, active, progress, ready, turn in, abandon, prerequisites, level requirement, repeatable). Objective types: kill, collect, talk, reach. 7 quests: Forest Patrol, Herb Collection, Lost Supplies, Village Messenger, Scout the Old Shrine, Forest Guardian, Wolf Culling (repeatable).
- **Rewards:** EXP, gold, multiple items, class-specific items; exactly once; full bag → pending rewards with Claim.
- **Quest UI:** quest window (L/J, QUEST touch button) with tabs, details, objective progress, reward preview with icons, Abandon, Claim; HUD quest tracker; completion / accept / turn-in toasts; "Quests (L)" hotbar button.
- **Gathering & triggers:** 6 Moonleaf herb patches (regrow), quest location triggers (Old Shrine, Hunter Camp, Village Gate). New items: Moonleaf Herb, Lost Supply Bundle (quest drop from bandicoots).
- **Save v6:** quests (active, progress, completed, flags, pending rewards) in the V5 JSON save; V5 files still load and are upgraded.
- Tests: `tests/v6_test_runner.gd` (132 checks); `run_tests.sh` runs V3–V6.

### Changed
- New characters start and respawn in Greenleaf Village (Karus/El Morad spawns still exist).
- Merchant Aldric moved into the village (same V5 shop behaviour; now an NPC subclass).
- Click-to-move follows the navmesh (around buildings) instead of a straight line.
- E = talk to the nearest NPC, L/J = quest log. Jump is blocked while input is locked (dialogue).

## V5.0 (2026-12-11) – Inventory & Equipment

Built on V4.1 (commit be62e89). Details: TECHNICAL_AUDIT_V5.md, TEST_REPORT_V5.md. V3/V4 history: CHANGELOG_V3.md, CHANGELOG_V4.md.

### Added
- **ItemData** resource (`characters/items/item_data.gd`): id, name, description, procedural icon, type (Weapon, Armor, Helmet, Shield, Gloves, Boots, Accessory, HP Potion, MP Potion, Quest Item, Miscellaneous), rarity (Common → Legendary, with colours), max stack, buy/sell price, required level, class restrictions, stat bonuses (incl. new `magic_power`), potion restore + cooldown. `EquipmentItem` now extends it, so all V3/V4 items keep working.
- **ItemDatabase**: 37 items – the 15 existing pieces of equipment (now with descriptions, prices, rarity, class rules) plus 13 new (Steel Dagger, Rune Blade, Crystal Staff, gloves, boots, earring, necklace, 2 rings, 2 belts) and 9 non-equipment items (4 potions, quest item Wolf Fang, 4 crafting/misc drops).
- **Original procedural icons** (`item_icons.gd`): 64×64 icons drawn in code per item kind, tinted by item colour, background by rarity. No external art.
- **InventoryManager** (`characters/inventory/`, node `Inventory` on the player): 30 slots (6×5), add/remove, stacking, move/merge/swap, split, selection, "Inventory full" signal + notice, gold wallet (no negative balance), potion use with shared cooldown per HP/MP type, 2 quick slots.
- **Equipment**: 12 slots – Main Hand, Off Hand, Helmet, Chest Armor, Gloves, Boots, Earrings, Necklace, Ring 1, Ring 2, Belt, plus the existing Cape. Equip/unequip/swap through the inventory with class, level and slot validation, two-hand/shield rule, inventory-space check, immediate stat recalculation and model visuals on the socket slots.
- **Loot** (`gameplay/loot/`): a loot table per monster type (8 `.tres`), gold + item rolls with rarity weights, ground drops with name label in rarity colour and a light pillar for Rare+, pickup by click/tap (walks over when too far) or Z, pickup distance check, single pickup, timeout with blinking. Rewards are granted only once per death.
- **Merchant Aldric** (test vendor NPC with market stall) in the clearing; shop window to buy, SELL button to sell; quest items cannot be sold; gold and space validated; transaction notices.
- **UI**: inventory + equipment window (I/B, Esc, X), item details/tooltip, rarity borders, gold, Use/Equip, Split, Unequip, Sell; responsive scaling; tap-to-select / tap-to-move for touch. HUD: potion quick slots (4/5), Bag button, gold. Touch: HP, MP, BAG and PICK buttons.
- **Save**: versioned JSON `user://ko_forest_save.json` (version 5) with inventory, equipment, gold, quick slots; atomic write + `.bak`; corrupt file → backup; ids/slots/quantities validated; V4 `.cfg` migrated; autosave 3 s after changes and on Android pause / focus loss / close.
- New characters get 5 HP + 5 MP potions and 50 gold.
- Tests: `tests/v5_test_runner.gd` (116 checks); `run_tests.sh` runs V3 + V4 + V5.

### Changed
- Class change moves found/bought equipment into the bag (free class-kit items are replaced); it is refused if the bag has no room.
- Plate Armor requirement lowered from level 3 to 1 (it is the Warrior's starting armour).
- Combat picking also hits loot and NPCs (physics layer 5). Mouse events emulated from a touch are ignored by the combat picker, so one tap no longer counts twice.
- Loot from earlier kills is cleared between V4 test cases (test hygiene only).

## V2.0 (2026-12-11)

Built on V1: the terrain, the movement/camera controller, the quality presets and the HUD are kept, and the scene structure is unchanged. One node (`Props`) is new.

### Graphics
- **Trees:** canopies are now layered with a dark inner core, and trunks have root flares and more branches. Pines have drooping double layers. There is a new **birch** tree type (2 variants). Every tree type has **3 LODs**.
- **Ground:** the terrain uses a generated tileable **detail texture** for colour blotches, pebbles on trails, leaf litter and grain. It is sampled at 2 scales to hide tiling, and trail edges are darker.
- **Surface detail:** bark, stone and cut wood get triplanar texture detail, and leaves get painterly patches. All of this comes from one shared texture and is turned off on LOW.
- **Ambient occlusion:** canopy shade is baked into the ground and the grass, so areas under trees are darker.
- **Grass:** dry golden patches, dry trail edges, darker grass under trees, wider blade variety and two flower styles. There are no extra draw calls.
- **Rocks:** 4 shapes (boulder, angular with layered terraces, standing stone, flat slab) with faceted moss caps and crevice shading.
- **Vegetation:** saplings, fuller bushes and ferns.
- **Lighting:** sun, fog, height fog and aerial perspective are tuned. HIGH has soft sun shadows, and ambient light is balanced against the baked AO.

### World
- **Ring trail** at r ≈ 48 m connecting all four radial trails and the spawn camps.
- **Spur trails** to two new points of interest:
  - **Old Shrine ruins**: pillars, walls, a fallen column and an altar, all with collision.
  - **Hunter Camp**: a campfire with fire particles and a flickering light on MED/HIGH, a tent, benches, crates and a barrel.
- **Signposts** at the 4 junctions and the 2 spur trails.
- **28 tree stumps** with collision.
- Monster zones: **6 → 8**. The new ones are Silan Thicket and Lycan Grove in the outer ring. Rock formations were moved off the new trail.

### Gameplay (offline / server-side)
- `HealthComponent` for players and monsters.
- `MonsterStats` resources for 8 types, mapped in `MonsterDatabase`.
- `MonsterAI` state machine: Idle → Patrol → Alert → Chase → Attack → Return. Detection uses radius + field of view + line of sight. Passive monsters fight back when hit, and pack mates assist. The leash makes a monster return and heal to full.
- `BaseMonster` with a procedural model for each body type (quadruped, biped, worm, flyer). Each monster is 1 mesh animated on the GPU, so 1 draw call.
- Player:
  - New armoured **knight model** (same 1-mesh GPU animation: walking, sword slash, cape sway). The controller is unchanged apart from a 4-function API.
  - `player_combat.gd`: click or tap a monster to target it, Tab targets the nearest, auto-attack. EXP and HP show on the HUD, and you respawn on death.

### Performance
- **Render scale:** LOW 0.75, MED 0.9, HIGH 1.0.
- Terrain shadow casting is off on LOW/MED.
- Texture detail is off on LOW.
- 3 tree LODs, with shadows from LOD0/1 only.
- Monster labels are distance-culled.
- Textures are imported VRAM-compressed with mipmaps.

### Not implemented (deliberately)
- Network replication: there are no MultiplayerSynchronizer/Spawner nodes. The AI only checks that it runs on the server.
- Skills, items, loot, a real EXP curve, and player-vs-player damage rules.
