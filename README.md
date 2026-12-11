# Knight Online – Forest Clearing V6 (Godot 4.7)

A standalone single-player MMORPG prototype in the style of classic Knight Online, built in Godot 4.7 for **Android and low-end PCs**. You choose a class, hunt monsters in a procedurally built forest clearing with classic target-based combat and skills, collect loot and gold, manage a 30-slot inventory and 12 equipment slots, and take quests from the villagers of Greenleaf Village. Everything (map, characters, monsters, equipment) is generated from code. There are no external art assets, no server and no online login.

![V6 screenshots](docs/V6_screenshots.png)

## Quick start

1. Open `project.godot` in **Godot 4.7** (tested with 4.7.2) and press **F5**. The main scene is `res://demo/Main.tscn`.
2. On the first run, pick a class on the **class selection screen**. New characters get 5 HP potions, 5 MP potions and 50 gold. Progress, inventory, equipment and gold are saved locally (`user://ko_forest_save.json`), so the screen is skipped next time. Use **Change class** in the status panel (C / STAT) to switch.
3. You start in **Greenleaf Village**. Talk to the villagers with a gold **!** over their heads (click/tap them or press E), accept quests, then head out through the gate. Select a monster, attack it and use your three class skills. Pick up the loot, open the bag (I / BAG), equip what you find, and come back to hand in quests (**?**). Merchant Aldric and Brom the blacksmith sell gear.

## Versions

| Version | Content | Docs |
|---|---|---|
| **V6** | Greenleaf Village, 5 NPCs, dialogue, 7 quests (kill / collect / talk / reach), quest log + tracker, rewards with pending claim, save v6 | CHANGELOG.md, TECHNICAL_AUDIT_V6.md, TEST_REPORT_V6.md |
| V5 | Inventory (30 slots), 37 items with procedural icons, 12 equipment slots, loot tables, potions, gold, merchant, JSON save | CHANGELOG.md, TECHNICAL_AUDIT_V5.md, TEST_REPORT_V5.md |
| V4 | Target combat, 4 classes, 12 skills, DamageCalculator, combat HUD, Android skill buttons, class selection + local save | CHANGELOG_V4.md, TECHNICAL_AUDIT_V4.md, TEST_REPORT_V4.md |
| V3 | MMORPG player character: attributes, equipment sockets, animation state machine, camera, status panel, touch joystick | CHANGELOG_V3.md, TECHNICAL_AUDIT_V3.md, TEST_REPORT_V3.md |
| V2 | Graphics upgrade, monster AI (IDLE/PATROL/ALERT/CHASE/ATTACK/RETURN/DEAD), spawn zones, respawn | CHANGELOG.md |
| V1 | Forest Clearing map | CHANGELOG.md |

## Controls

| Desktop | Android / touch | Action |
|---|---|---|
| WASD / arrows, Shift, Space | Joystick (bottom left), RUN | Move, run, jump |
| Left click on the ground | – | Click-to-move (KO style) |
| Right-drag, mouse wheel | Drag on the right half | Orbit and zoom the camera |
| Click a monster | Tap a monster | Select it as target |
| Click the target again / F | ATK | Walk to the target and auto-attack (no target → nearest monster) |
| Tab / Esc | TGT | Cycle targets / clear the target |
| 1 / 2 / 3 | 3 skill buttons around ATK | Use class skills (cooldown shown on the button) |
| R / C | STAT | Toggle walk/run / status panel (stat points, Change class) |
| I or B / Esc | BAG | Open/close inventory + equipment window |
| 4 / 5 | HP / MP | Drink an HP / MP potion (quick slots, 3 s cooldown) |
| Z, or click/tap the loot | PICK, or tap the loot | Pick up loot (walks over if it is too far) |
| Click/tap an NPC, or E | Tap the NPC | Talk (dialogue) – the merchant opens his shop |
| L or J | QUEST | Quest log (Available / Active / Completed, Claim rewards) |
| Space / ← / 1–9 / Esc | Buttons | Dialogue: next line / back / choose / close |
| F7 / F8 / F9 | – | Quality LOW / MEDIUM / HIGH (moved from 1/2/3 in V4) |
| F6 / F4 / F3 | – | Show touch UI on desktop / spawn-zone debug rings / hide debug overlay |

On touch screens the debug overlay is compact (quality + FPS only).

## Classes

| Class | Role | Level 1 HP / MP | Strength |
|---|---|---|---|
| **Warrior** | Melee tank | 380 / 46 | Highest HP, defence and physical attack |
| **Rogue** | Fast assassin | 190 / 72 | Fastest attacks and movement, highest crit and evasion |
| **Mage** | Ranged magic | 144 / 407 | Highest magic power and MP, but fragile |
| **Priest** | Healer / support | 265 / 208 | Heals and defence buff, holy magic damage |

Class data lives in `characters/attributes/classes/*.tres` (base attributes, growth, HP/MP/attack/magic/defence/crit/evasion formulas, attack speed, range, starting equipment, skills). Tune these without touching code.

## Skills

| Class | Skill | MP | Cooldown | Cast | Range | Effect |
|---|---|---|---|---|---|---|
| Warrior | Power Strike | 12 | 6 s | – | 2.8 m | Heavy hit, 220 % attack |
| Warrior | Sword Slash | 6 | 2.5 s | – | 2.8 m | 140 % attack, +10 % crit |
| Warrior | Defensive Stance | 15 | 25 s | – | self | Defence ×1.6 for 12 s |
| Rogue | Quick Strike | 5 | 1.5 s | – | 2.8 m | Fast 115 % hit |
| Rogue | Critical Shot | 14 | 7 s | – | 12 m | Ranged projectile, 160 %, +50 % crit |
| Rogue | Evasion | 12 | 30 s | – | self | +35 % evasion for 8 s |
| Mage | Fireball | 18 | 4 s | 0.8 s | 16 m | 160 % magic + burn for 3 s |
| Mage | Ice Bolt | 14 | 5 s | 0.5 s | 16 m | 120 % magic, slows 50 % for 4 s |
| Mage | Lightning Strike | 26 | 9 s | 1.2 s | 14 m | 240 % magic, stuns 1 s |
| Priest | Heal | 20 | 4 s | 1.0 s | self | Heals 40 + 2 × magic power |
| Priest | Protection | 18 | 30 s | – | self | +20 defence for 30 s |
| Priest | Holy Attack | 12 | 3 s | 0.4 s | 12 m | 130 % holy magic damage |

Skills are `.tres` files in `characters/skills/data/`. Moving cancels a cast. MP and cooldown are spent only when the skill fires.

## Village, NPCs and quests

- **Greenleaf Village** lies in the western forest, reached by its own trail from the ring trail (signpost). Gate, palisade, square with a well, merchant house, blacksmith forge, Elder's house with a quest board. Moonleaf herbs grow outside the fence.
- **NPCs:** Elder Maren (quest giver), Merchant Aldric (shop), Brom (blacksmith – Trade in the dialogue), Tomas (village guard, quests), Lina (herbalist). Data in `gameplay/npc/data/*.tres`, scene `gameplay/npc/NPC.tscn`.
- **Quests** (`characters/quests/data/*.tres`):

| Quest | Giver | Objective | Rewards |
|---|---|---|---|
| Forest Patrol | Tomas | Slay 3 kekoons or bandicoots | 120 EXP, 60 gold |
| Herb Collection | Elder Maren | Gather 5 Moonleaf Herbs | 150 EXP, 3 HP + 2 MP potions |
| Village Messenger | Elder Maren | Talk to Brom and Tomas, return | 100 EXP, 40 gold, 2 MP potions |
| Lost Supplies | Elder Maren (after Herb Collection) | Recover 3 bundles dropped by bandicoots | 200 EXP, 80 gold, Leather Boots |
| Scout the Old Shrine | Elder Maren (after Messenger) | Reach the Old Shrine | 120 EXP, 30 gold |
| Forest Guardian | Tomas (Lv 3, after Patrol) | Defeat a lycan | 600 EXP, 300 gold, Rune Blade (Warrior/Rogue) or Crystal Staff (Mage/Priest) |
| Wolf Culling (repeatable) | Tomas (Lv 2, after Patrol) | Cull 2 wolves | 80 EXP, 40 gold |

- Rewards are given exactly once. If the bag is full, EXP and gold are paid and the items wait as **pending rewards** – claim them in the quest log.

## Inventory, items and equipment

- **Inventory:** 30 slots (6 × 5). Tap/click an item to select it and see its details, tap another slot to move it (same potion = merge, other item = swap), double-tap or **Use/Equip**, **Split** halves a stack. Potions and drops stack (20 / 50 / 99).
- **Items:** 37 items in `characters/equipment/items/` (equipment) and `characters/items/data/` (potions, quest, misc). Each has a description, type, rarity (Common white, Uncommon green, Rare blue, Epic purple, Legendary orange), stack size, buy/sell price, required level, class restrictions and bonuses. Icons are drawn in code (`item_icons.gd`).
- **Equipment (12 slots):** Main Hand, Off Hand, Helmet, Chest Armor, Gloves, Boots, Earrings, Necklace, Ring 1, Ring 2, Belt, Cape. Class and level are checked; two-handed weapons and shields exclude each other; replaced items go back to the bag. Weapons, shields, helmets, armour and capes change the 3D model; gloves, boots and jewellery change stats only.
- **Loot:** each monster type has a table in `gameplay/loot/tables/` (gold range, drop chance, rarity weights, items). Drops show their name in rarity colour and vanish after 90 s. Rewards are given once per kill.
- **Merchant:** buys at the listed price and sells potions and basic gear; quest items cannot be sold.
- **Save:** JSON with a version number, written safely (temp file + backup), validated when loading, autosaved after changes and when the app is paused or closed.

## Combat rules

- You need a valid, living target in range. Clear messages appear otherwise ("Select a target first", "Target out of range", "Not enough MP", …).
- Basic-attack damage lands at the hit point of the swing, not when you press the button. Auto-attack stops when the target dies.
- **DamageCalculator** (`characters/combat/damage_calculator.gd`) is the single formula for player attacks, skills and monster attacks:
  - Physical damage uses attack; magic damage uses magic power.
  - Defence reduces damage by `100 / (100 + defence)`.
  - Each level of difference changes damage by ±3 % (limited to 0.7–1.3).
  - Critical hits do ×1.75 damage. All damage varies by ±10 %.
  - Physical attacks can miss: 5 % base chance, plus the defender's evasion, plus extra for a higher-level defender.
  - Every hit deals at least 1 damage, and invalid values (NaN, negative numbers) are guarded against.
- Monsters have defence, evasion and crit chance per type, and can be burned, slowed or stunned. Killing one gives EXP exactly once; it then respawns through its spawn zone.
- When you die, you respawn with full HP/MP and your buffs are cleared. HP and MP regenerate over time.

## Map layout (200 × 200 m)

- **Arena:** radius 25 m (50 m across). It is flat, with short grass in the middle so players stay visible, and tall grass and wildflowers toward the edge. Two low rock clusters give light cover.
- **Tree line:** starts at r ≈ 30 m. It mixes broadleaf trees and pines, with more pines further out, and has small glades inside.
- **Trails:** four winding trails lead out of the arena to `ZoneExits/Exit_*` markers, which you can use for portals to other zones.
- **Edges:** the ground rises gently toward the forest edge. Rim hills plus an invisible ring wall at r = 76 m keep players inside.
- **Greenleaf Village (V6):** a levelled glade in the western forest with its own spur trail; the start and respawn point.
- **Spawn zones:** there are 8 (kekoon, bandicoot, wolf, bulture, silan for solo hunting; werewolf, gavolt and lycan party zones deeper in). Each has 3 spawn points behind trees, bushes or rocks, so monsters come out of cover into the clearing.
- **Player spawns:** `Spawn_Karus` and `Spawn_ElMorad` sit at opposite trail entrances for PvP, plus 4 neutral spawns.
- **Landmarks:** an Ancient Oak and an Elder Pine, which are hand-placeable hero trees.

## Scene structure

```
maps/forest_clearing/
  ForestMap.tscn            root map scene (forest_map.gd – build order + public API)
  Terrain.tscn              mesh terrain + HeightMapShape3D + boundary ring
  Trees/                    ForestTrees.tscn (scatter), BroadleafTree.tscn, PineTree.tscn (hero, LOD)
  Rocks/                    Rocks.tscn (formations + pebbles), Rock.tscn (hero boulder)
  Grass/                    Grass.tscn (chunked MultiMesh grass + wildflowers)
  Vegetation/               Vegetation.tscn (bushes, ferns, mushrooms, collidable logs)
  MonsterSpawnPoints/       MonsterSpawns.tscn, MonsterSpawnZone.tscn (template), CombatZone
  Navigation/               ForestNavigation.tscn (NavigationRegion3D, runtime or pre-baked)
  Environment/              ForestEnvironment.tscn (sun, sky, fog, light shafts), FallingLeaves, Pollen
  Props/                    Props.tscn (V2: shrine ruins, hunter camp, signposts, stumps)
  Shared/                   map_layout.gd (the map "blueprint"), forest_config.gd (quality presets),
                            mesh builders, foliage/grass shaders + materials
gameplay/                   V2: HealthComponent, MonsterStats (+ stats/*.tres), MonsterDatabase,
                            MonsterAI (state machine), BaseMonster.tscn, CreatureModel + GPU-animated meshes
characters/
  player/                   PlayerCharacter.tscn (V3 controller, camera rig)
  attributes/               CharacterAttributes, CharacterClassData + classes/*.tres
  classes/                  CharacterClassManager (applies a class)
  combat/                   CombatManager, DamageCalculator, CombatFeedback (damage numbers, log)
  items/                    ItemData (base item resource), ItemIcons + data/*.tres (potions, quest, misc)
  inventory/                InventoryManager (30 slots, gold, potions, quick slots)
  skills/                   SkillManager, SkillData, SkillProjectile + data/*.tres (12 skills)
  equipment/, animation/    EquipmentManager (12 slots), EquipmentItem + items/*.tres, animation state machine
  save/                     SaveManager (versioned JSON user://ko_forest_save.json)
ui/
  hud/                      CharacterHUD (bars, target frame, hotbar, cast bar, combat log), SkillSlot
  touch/                    Joystick, ATK, skill buttons, RUN, TGT, STAT
  class_select/             ClassSelect.tscn
  inventory/                InventoryWindow (inventory, equipment, shop), ItemSlotView
demo/                       Main.tscn (map + player + HUD + touch + CombatFeedback), debug overlay
gameplay/loot/              LootTable, LootDatabase, LootDrop + tables/*.tres (one per monster type)
gameplay/npc/               NPC.tscn + npc.gd, NPCData + data/*.tres, VendorNPC, Shop (buy/sell rules)
gameplay/quests/            HerbNode (gathering), QuestLocation (reach triggers)
characters/quests/          QuestData + data/*.tres, QuestDatabase, QuestManager
ui/dialogue/, ui/quests/    DialogueManager, QuestWindow
maps/forest_clearing/Village/  VillageLayout (blueprint), forest_village.gd (buildings)
tests/                      v3/v4/v5_test_runner.gd, run_tests.sh, screenshot.gd
```

All geometry is generated from code with SurfaceTool, so no art assets are needed. The map also builds inside the editor (ForestMap → *Editor Preview*). After moving a spawn zone or hero prop, tick **Rebuild Now** in the Inspector.

## Integrating with your game

```gdscript
var forest: ForestMap = $ForestMap
forest.map_ready.connect(_on_map_ready)                  # emitted after the navmesh is baked
player.global_transform = forest.get_player_spawn("karus")    # "elmorad", or "" for neutral

func _on_map_ready():
    var spawner := forest.get_spawn_manager()
    spawner.monster_scenes = {"wolf": WolfScene, "kekoon": KekoonScene}
    spawner.spawn_parent = ^"/root/World/Monsters"   # where your MultiplayerSpawner points
    spawner.start(DefaultMonsterScene)               # does nothing on clients
```

- **Character controller:** put it on physics layer 2 and mask layer 1, and add it to group `player`. The arena and hunting areas are `CombatZone` Area3Ds. They emit `player_entered` / `player_exited` and expose `pvp_enabled` and `is_safe_zone`.
- **Monsters:** put them on layer 3. A monster can optionally define `setup_spawn(zone, level, manager)` and a `died` signal. A zone provides:
  - `get_patrol_points(n, rng)`, snapped to the navmesh
  - `is_within_leash(pos)`
  - `monster_type`, `level_min` / `level_max`, `max_alive`, `respawn_time`, `party_zone`
- **Your own server spawner:** leave `monster_scenes` empty and connect `spawn_requested(zone, transform, level)`. Then call `register_external_monster(m, zone)` so the respawn timers still work.
- **Multiplayer (not implemented in this project; notes for future use):** the layout is fully deterministic from `map_seed`. Everything with collision (trees in the playable area, rocks, logs, terrain) is placed independently of the quality setting. A LOW Android client therefore collides with exactly the same world as a HIGH PC client, and no geometry is sent over the network. Spawning is server-authoritative when a multiplayer peer is active.

## Performance

| | LOW (Android / Compatibility) | MEDIUM (Mobile renderer) | HIGH (Forward+) |
|---|---|---|---|
| Grass | 1.2 clumps/m², 22 m | 3/m², 30 m | 6/m², 42 m |
| Trees | LOD switch 32 m, max 110 m | 45 / 140 m | 55 / 170 m |
| Shadows | Orthogonal, 35 m | 2 splits, 55 m | 4 splits, 80 m |
| Effects | No glow or light shafts | Glow + fake light shafts | SSAO + volumetric-fog god rays |

The default is AUTO, which picks LOW on mobile/web and otherwise goes by the renderer. `vegetation_density` scales all the small visual vegetation.

- **Fewer draw calls:**
  - Trees are merged into one mesh per 24 m chunk for each LOD.
  - Rocks are merged per formation.
  - Grass and vegetation are chunked MultiMeshes.
  - Every tree, bush, rock and log shares one vertex-coloured material. There are no textures, so the effect is the same as a perfect atlas.
- **No alpha:** grass, flowers, ferns, leaves and pollen are opaque geometry. Only the 7 light shafts are additive, and they are merged into a single draw call.
- **Visibility:** visibility ranges are used for distance culling and LOD, with hysteresis margins. Fade is off, because fading switches objects to the transparent pipeline.
- **Shadows:** only near trees cast them. Grass, far LODs, pebbles and particles don't.
- **Collision:** trunks are cylinders, rocks are convex hulls, the terrain is a single heightmap, and bushes have no collision. Bushes hide units but never block movement or skills.
- **Navmesh:** it is baked from static colliders on a worker thread at startup. For instant loading on Android, generate the map in the editor, then tick **Navigation → Bake And Save**. The saved `forest_navmesh.res` is reused automatically.

## Tuning

- **Colours:** change them in the `Terrain.tscn` material, `Shared/foliage_material.tres` and `Shared/grass_material.tres`.
- **Wind:** the same materials hold the wind strength.
- **Sun angle:** set it in `Environment` (sun_elevation / sun_azimuth).
- **Layout:** arena radius, trails and rock formations are in `Shared/map_layout.gd`.
- **Spawn zones:** drag them in `MonsterSpawns.tscn`, or duplicate `MonsterSpawnZone.tscn`. Then use Rebuild Now.

## Tests

```bash
GODOT=/path/to/Godot_v4.7.2 tests/run_tests.sh
```

This runs the V3 (90), V4 (130), V5 (117) and V6 (132) suites headless. The run fails on any FAIL line **or** any engine/script error. Last result: **V3 90/90, V4 130/130, V5 117/117, V6 132/132, 0 errors**. `tests/screenshot.gd` renders screenshots (needs a display, or Xvfb with Mesa).

V4 was also run by hand on an Android phone, at about 45 FPS on LOW quality; V5 and V6 have not been tested on a phone yet. Automated tests used only the Compatibility renderer; the Mobile and Forward+ renderers were not tested automatically. See TEST_REPORT_V4.md.

## Known limitations

- Single-player only: no multiplayer, party or chat. The Priest's Heal and Protection target yourself.
- No player trading, crafting, quests or skill levelling yet. Gloves, boots and jewellery have no 3D visual. Items are moved by tap-select-then-tap (no drag-and-drop).
- Skills reuse the attack animation. There are no unique per-skill animations.
- Balance is first-pass. Several monsters attacking a level-1 Mage together can kill it.

## Independence

This is an independent project. It does not use or connect to any external game server, and contains no third-party game client code or assets.
