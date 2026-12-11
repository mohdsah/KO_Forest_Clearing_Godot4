# Test Report – V6 (NPC, Quest & Village)

**Engine:** Godot 4.7.2-stable (Linux x86_64), headless, `--fixed-fps 60`.
**Command:** `GODOT=/path/to/godot tests/run_tests.sh` – runs the V3, V4, V5 and V6 suites. A run fails on any FAIL line **or** any `SCRIPT ERROR` / `ERROR` in the engine log.
**Date:** 2026-12-11.

## Result (actually executed)

| Suite | Result | Engine/script errors |
|---|---|---|
| V3 – map, monsters, character, equipment, animation, camera, touch, HUD | **90/90 PASS** | 0 |
| V4 – classes, target combat, damage, skills, monsters, HUD | **130/130 PASS** | 0 |
| V5 – items, inventory, equipment, potions, shop, loot, save, UI | **117/117 PASS** | 0 |
| V6 – village, NPCs, dialogue, quests, rewards, save, quest UI, touch | **132/132 PASS** | 0 |

Stability: after the last code change the full run (all four suites) was executed twice in a row, both 100 % with 0 errors. Before that: 3 runs, of which one had a single V4 failure (a touch tap landed on another kekoon of the same camp); that test now checks the monster actually under the finger.

## The 17 required V6 test items

| # | Requirement | Covered by (V6 section) |
|---|---|---|
| 1 | NPC interaction distance | "1 NPC": far → walks (navmesh) → opens in range, stops within range, prompt near/far, E key |
| 2 | Dialogue progression | "2 Dialogue": 3 lines, Next/Prev, Space, choices only on the last line, Esc |
| 3 | Accept quest | "3 Accept": accept via dialogue, duplicate prevented, tracker, prerequisites, level, abandon |
| 4 | Decline quest | "4 Decline": not accepted, still available, flag remembered |
| 5 | Kill objective | "5 Kill": real V4 monster deaths, wrong type ignored, no over-count |
| 6 | Collect objective | "6 Collect": herb gathering (V5 add_item), dynamic count, walk-to-gather, quest drops from bandicoots |
| 7 | Talk objective | "7 Talk": Brom + Tomas, reply line in dialogue, return to the Elder |
| 8 | Location objective | "8 Location": Old Shrine trigger (physics Area3D) |
| 9 | Quest completion | "9 Complete": toast, "?" marker, turn-in via dialogue, only at the right NPC |
| 10 | Reward claim | "10 Rewards": EXP, gold, multiple items, consumed quest items, class reward (Rune Blade) |
| 11 | Duplicate reward prevention | "11 Duplicate": second turn-in refused, one-time quest locked, repeatable pays once per round |
| 12 | Save/load quest progress | "12 Save": version 6, active/progress/completed/flags, recount, no re-reward, invalid ids, V5 file, autosave |
| 13 | Full inventory rewards | "13 Full bag": gold paid, item kept as pending, claim fails while full, survives save/load, claim once |
| 14 | V5 inventory still works | V5 suite 117/117 + "14 V5" |
| 15 | V4 combat still works | V4 suite 130/130 + "15 V4" |
| 16 | Android touch | "16 Touch": tap NPC, Next, choice, Accept, Goodbye, QUEST button, tab (touch + emulated mouse) |
| 17 | Godot 4.7.2 validation | "17 Validation": all V6 scripts/scenes load, quest database ids verified; strict runner = 0 engine errors |

## Changes to older tests (because V6 changed behaviour on purpose)
- V3: the player now starts/respawns in Greenleaf Village, so the spawn checks compare with `main.start_spawn` instead of the Karus marker; the walk-cycle check walks on open arena ground (inside the village a wall could stop the walk).
- V5: the save-version check expects the current version (6).
- V4: the touch-selection check uses the monster under the finger (see above).

## Problems found and fixed during V6 testing
- Variant type inference errors (warnings-as-errors) in new scripts – typed.
- The player spawn faced the well, so the V3 run test hit it – spawn moved to a clear lane.
- Camera ended inside the well/house roofs (no roof colliders) – roof colliders above head height added (screenshot check).
- The "Click / E to talk" prompt stayed visible during the dialogue – hidden while talking.
- Quest tracker hid the "rewards waiting" line when no quest was active – fixed.

## Not tested
- V6 on a real Android device (touch was simulated: ScreenTouch + emulated mouse, as the engine delivers a tap).
- Mobile and Forward+ renderers (no GPU here); screenshots were rendered with the Compatibility renderer (Mesa software) and checked by eye: docs/V6_screenshots.png.

## V6 checks (all PASS in the final run)

- [17 Validation] quest database: every monster/item/NPC/location id is real
- [17 Validation] 7 quests incl. the 5 required ones
- [17 Validation] all V6 scripts/scenes load in Godot 4.7.2
- [17 Validation] all 4 objective types used (kill, collect, talk, reach)
- [17 Validation] one repeatable quest + prerequisites + level requirement present
- [Village] village built as part of the map (merged mesh + colliders)  (87 colliders)
- [Village] 5 NPCs of the 5 types
- [Village] player spawn point inside the village
- [Village] NPC spawn positions inside the village
- [Village] village floor levelled (max dh < 0.2 m inside the fence)  (0.024 m)
- [Village] monster spawn areas unchanged and away from the village
- [Village] navmesh path from outside the gate to the elder (around the well)  (18 points)
- [Village] well blocks the player (collision)  (1.45 m)
- [1 NPC] prompt hidden when far away
- [1 NPC] far: click -> player walks, dialogue not open yet
- [1 NPC] player walks over (navmesh) and the dialogue opens in range  (200 frames)
- [1 NPC] player stopped within interaction distance (3.5 m)
- [1 NPC] prompt hidden while the dialogue is open
- [1 NPC] NPC turns to face the player
- [1 NPC] player movement locked while talking
- [1 NPC] prompt shown when close (dialogue closed)
- [1 NPC] movement unlocked after closing
- [1 NPC] idle animation (model moves)
- [1 NPC] quest marker '!' over the elder (quests available)
- [1 NPC] no marker over the merchant
- [1 NPC] E key talks to the nearest NPC
- [1 NPC] merchant (V5) still opens the shop directly
- [2 Dialogue] dialogue window open with NPC name and text
- [2 Dialogue] multiple lines, choices hidden until the last line
- [2 Dialogue] Next -> line 2
- [2 Dialogue] Previous -> line 1
- [2 Dialogue] keyboard Space advances to the last line
- [2 Dialogue] choices: available quests (!), Goodbye  (! Herb Collection, ! Village Messenger, Goodbye)
- [2 Dialogue] condition: quest with unmet prerequisite (Lost Supplies) not offered
- [2 Dialogue] choice buttons built (touch size >= 54 px)
- [2 Dialogue] Esc closes
- [2 Dialogue] condition: level-locked quest shown disabled (Forest Guardian, Lv 3)  (Forest Guardian  (requires level 3), Wolf Culling  (requires level 2), Goodbye)
- [3 Accept] offer page shows quest text + Accept/Decline
- [3 Accept] Accept -> quest active
- [3 Accept] duplicate acceptance prevented
- [3 Accept] HUD tracker lists the quest
- [3 Accept] elder marker: '…' (in progress) and '!' (messenger still available)
- [4 Decline] Decline -> not accepted, still available
- [4 Decline] decline remembered as a quest flag
- [3 Accept] prerequisites: Lost Supplies locked until Herb Collection is done
- [3 Accept] level requirement: Forest Guardian needs level 3
- [3 Accept] abandon (cancel) an active quest
- [5 Kill] accept Forest Patrol
- [5 Kill] other monster types do not count
- [5 Kill] kekoon + bandicoot kills counted (V4 death event)
- [5 Kill] 3/3 -> ready; repeated death events on the same monster don't over-count
- [9 Complete] completion notification (HUD toast)
- [9 Complete] guard shows '?' (hand in here)
- [6 Collect] 5 Moonleaf gathered from herb patches (V5 inventory)
- [6 Collect] collect progress 5/5 -> ready
- [6 Collect] gathered patch regrows later (not instantly re-gatherable)
- [6 Collect] selling/dropping one -> back to 4/5, not ready
- [6 Collect] picking it up again -> ready
- [6 Collect] herb: too far -> walks over and gathers
- [6 Collect] walked to the herb and gathered it  (100 frames)
- [6 Collect] Lost Supplies unlocked after its prerequisite
- [6 Collect] bandicoots drop Lost Supply Bundles while the quest is active (never more than needed)  (3 bundles on the ground)
- [6 Collect] picked-up bundles count for the quest (V5 pickup) -> ready
- [6 Collect] no more bundles once enough are held; wolves never drop them
- [6 Collect] no quest drops when the quest is not active
- [7 Talk] messenger: 0/2 talks
- [7 Talk] talking to Brom completes his objective; his reply is the first dialogue line
- [7 Talk] not ready yet (Tomas missing)
- [7 Talk] talking to Tomas -> both done -> ready
- [7 Talk] talking again does not change anything
- [7 Talk] return to the original NPC (elder shows '?')
- [9 Complete] dialogue offers '? Complete: Village Messenger'
- [9 Complete] turn in via dialogue -> done
- [10 Rewards] messenger rewards: 40 gold + 2 MP potions
- [9 Complete] turn-in only at the right NPC
- [8 Location] Scout the Old Shrine accepted (prereq met)
- [8 Location] not reached while away
- [8 Location] entering the Old Shrine trigger completes the objective (map trigger)
- [10 Rewards] turn in Forest Patrol: +60 gold
- [10 Rewards] +120 EXP (level-ups handled)
- [11 Duplicate] second turn-in refused, no second payout
- [11 Duplicate] one-time quest cannot be accepted again
- [11 Duplicate] repeatable Wolf Culling round 1 accepted
- [11 Duplicate] repeatable round 1 pays 40 gold once
- [11 Duplicate] repeatable Wolf Culling round 2 accepted
- [11 Duplicate] repeatable round 2 pays 40 gold once
- [11 Duplicate] repeat count recorded
- [10 Rewards] herb turn-in consumes exactly 5 herbs (2 left)
- [10 Rewards] multiple reward items: 3 HP + 2 MP potions
- [10 Rewards] Forest Guardian (lycan) -> rare Rune Blade for a warrior + 300 gold
- [10 Rewards] reward validation: no unknown items paid
- [13 Full bag] full bag: quest still completes, gold paid, item NOT lost
- [13 Full bag] pending item is the mage's Crystal Staff
- [13 Full bag] HUD tracker tells about the waiting reward
- [13 Full bag] claim while still full -> stays pending
- [13 Full bag] pending reward survives save/load
- [13 Full bag] after making room: claim moves it into the bag
- [13 Full bag] claiming again gives nothing more
- [12 Save] save (version 6, quests included)
- [12 Save] reload restores class/inventory/gold (not overwritten)
- [12 Save] active quests + kill progress restored
- [12 Save] collect progress recounted from the inventory
- [12 Save] completed ids + flags restored
- [12 Save] no duplicate rewards after loading (done quest can't be turned in again)
- [12 Save] missing quest ids dropped, progress clamped, done quest not re-activated  ({ "source": "main", "version": 6, "dropped": 4 })
- [12 Save] V5 save loads: class, inventory, gold, equipment kept; empty quest log
- [12 Save] V5 save re-written as version 6 after loading
- [12 Save] autosave after a quest change
- [UI] L opens the quest window
- [UI] Active tab lists Forest Patrol
- [UI] details: objective progress 1/3
- [UI] reward preview: EXP + gold
- [UI] Available tab lists open quests
- [UI] reward preview shows item icons (2 potion stacks)
- [UI] Completed tab lists done quests
- [UI] responsive: quest window fits the screen  ([P: (160.0, 440.0), S: (1280.0, 720.0)] in (1600.0, 1600.0))
- [UI] Esc closes the quest window
- [UI] HUD tracker shows objective progress
- [UI] HUD Quests button exists next to Bag (V5 HUD kept)
- [16 Touch] tap on the NPC opens the dialogue (touch + emulated mouse)  (tap (799.9999, 885.9128))
- [16 Touch] touch controls hidden while talking
- [16 Touch] tap Next advances the dialogue
- [16 Touch] tap a choice button (offer page opens)
- [16 Touch] tap Accept -> quest active
- [16 Touch] tap Goodbye closes, touch controls back
- [16 Touch] touch QUEST button opens the quest window
- [16 Touch] tap a tab in the quest window
- [14 V5] inventory stacking + equip still work
- [14 V5] shop buy still works
- [15 V4] basic attack still works
- [15 V4] damage applied (DamageCalculator)
- [15 V4] skills still work
