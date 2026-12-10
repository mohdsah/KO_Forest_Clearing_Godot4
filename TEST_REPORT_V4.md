# Test Report – V4

**Engine:** Godot 4.7.2-stable (Linux x86_64), headless, `--fixed-fps 60`.
**Command:** `GODOT=/path/to/godot tests/run_tests.sh` — runs `tests/v3_test_runner.gd` and `tests/v4_test_runner.gd`; fails on any FAIL line **or** any `SCRIPT ERROR` / `ERROR` in the engine log.
**Date:** 2026-12-11.

## Result (actually executed)

| Suite | Result | Engine/script errors |
|---|---|---|
| V3 (map, monsters, character, equipment, animation, camera, touch, HUD) | **90/90 PASS** | 0 |
| V4 (classes, combat, damage, skills, monsters, death/regen, input, HUD, compatibility) | **130/130 PASS** | 0 |

Stability: after the last test-logic fix, the full V3 + V4 run was executed 6 times, all passing with 0 errors (4 runs with 123 V4 checks, then 2 runs with 127 after the class-preview checks were added). The final run was made after the last code change.

Fixes after the first Android run (user screenshot, 45 FPS on LOW): monster hits landing on a dead player were logged as "hits you for 0" (now dropped, misses are logged as "misses you"); the debug overlay covered the STAT button on touch screens (now compact: quality + FPS only). Both have tests. Re-run: V3 90/90, V4 130/130, 0 errors.

Issues found and fixed during testing:
- Target indicator stayed visible after clearing the target → fixed in CombatManager.
- Class selection screen showed stats without starting equipment (e.g. Mage MP 274 vs 407 in game) → preview now uses the in-game formula; test added.
- Hotbar showed cooldown seconds on top of the skill label → label hidden while cooling down.
- Debug help panel overlapped the target frame → panel narrowed.
- Test-only flakiness: mouse-pick test could choose a monster hidden behind a tree; test now picks a monster in clear line of sight (picking through trees is intentionally blocked).

Rendering check: `tests/screenshot.gd` rendered under Xvfb with the Compatibility renderer (OpenGL 3, Mesa software); screenshots inspected visually — see docs/V4_screenshots.png (class select, touch combat, desktop hotbar, Mage Fireball with Burning).

## Not tested
- Mobile and Forward+ renderers (no Vulkan/GPU available).
- A real Android device or real touch hardware (touch was tested with synthetic `InputEventScreenTouch`).
- Real-hardware frame rate.

## V4 checks (all PASS in the final run)

- [Setup] map ready and monsters spawned  (28 monsters)
- [Damage] physical: attack 100 vs defence 100 -> ~50 (+/-10%)  (51.6)
- [Damage] magic: 80 vs magic defence 50 -> ~53  (48.4)
- [Damage] critical hit x1.75  (81.6)
- [Damage] miss chance = base 5% + evasion 50%  (226/400 missed)
- [Damage] magic never misses
- [Damage] level difference: higher level hits harder  (126 vs 73 avg)
- [Damage] invalid inputs give >= 1 damage, never NaN/negative  (1.0)
- [Damage] heal = 40 + 2 x magic power (+/-10%)  (153.3)
- [Class] warrior: skills loaded from class data  (["power_strike", "sword_slash", "defensive_stance"])
- [Class] warrior: starting equipment  (["sword_long", "shield_kite", "armor_plate", "helmet_knight", "cape_red"])
- [Class] warrior: max HP from class formula  (380)
- [Class] warrior: speeds from class data
- [Class] warrior: class screen preview matches in-game stats  (preview { "strength": 20, "dexterity": 10, "intelligence": 4, "health": 18, "max_hp": 380.0, "max_mp": 46.0, "attack": 55.0, "magic_power": 2.0, "defense": 45.0, "crit_chance": 0.08, "attack_interval": 1.15384615384615 })
- [Class] rogue: skills loaded from class data  (["quick_strike", "critical_shot", "evasion"])
- [Class] rogue: starting equipment  (["sword_long", "armor_leather", "helmet_cap", "cape_blue"])
- [Class] rogue: max HP from class formula  (190)
- [Class] rogue: speeds from class data
- [Class] rogue: class screen preview matches in-game stats  (preview { "strength": 14, "dexterity": 22, "intelligence": 8, "health": 10, "max_hp": 190.0, "max_mp": 72.0, "attack": 50.4, "magic_power": 4.0, "defense": 17.0, "crit_chance": 0.268, "attack_interval": 0.73529411764706 })
- [Class] mage: skills loaded from class data  (["fireball", "ice_bolt", "lightning_strike"])
- [Class] mage: starting equipment  (["staff_oak", "robe_mage", "cape_blue"])
- [Class] mage: max HP from class formula  (144)
- [Class] mage: speeds from class data
- [Class] mage: class screen preview matches in-game stats  (preview { "strength": 6, "dexterity": 8, "intelligence": 31, "health": 8, "max_hp": 144.0, "max_mp": 407.0, "attack": 16.2, "magic_power": 88.2, "defense": 8.0, "crit_chance": 0.104, "attack_interval": 1.35658914728682 })
- [Class] priest: skills loaded from class data  (["heal", "protection", "holy_attack"])
- [Class] priest: starting equipment  (["mace", "shield_round", "robe_priest", "helmet_cap"])
- [Class] priest: max HP from class formula  (265)
- [Class] priest: speeds from class data
- [Class] priest: class screen preview matches in-game stats  (preview { "strength": 10, "dexterity": 8, "intelligence": 18, "health": 15, "max_hp": 265.0, "max_mp": 208.0, "attack": 33.4, "magic_power": 42.8, "defense": 26.5, "crit_chance": 0.074, "attack_interval": 1.25968992248062 })
- [Class] Warrior: highest HP and defence
- [Class] Warrior: highest physical attack
- [Class] Rogue: fastest attacks, highest crit, fastest movement
- [Class] Mage: highest magic power and MP
- [Class] Priest: magic support, lower direct attack than Warrior
- [Class] switching class keeps level and refunds stat points
- [ClassSelect] class selection screen opens and locks movement
- [ClassSelect] shows name, role, description, attributes, skills
- [ClassSelect] confirm applies class and unlocks input
- [Save] selected class saved to user://
- [Save] load restores the saved class
- [Target] found a monster in clear view to click
- [Target] mouse click on monster selects it
- [Target] target indicator shown on target
- [Target] HUD target frame shows name and HP
- [Target] selecting does not start attacking yet
- [Target] Tab/target button switches to another monster
- [Target] clear target
- [Attack] out of range is rejected
- [Attack] basic attack requires a target
- [Attack] attack in range starts
- [Attack] immediate second attack blocked by cooldown
- [Attack] damage not applied before the hit point
- [Attack] damage resolved at the swing hit point (~0.2 s)  ([[12, 61.8120192639033]])
- [Attack] attack possible again after cooldown (1.14s)
- [Attack] auto-attack kills the monster  (85 frames)
- [Attack] attacking stops when target dies (target cleared)
- [Attack] monster AI in DEAD state
- [EXP] kill reward granted exactly once (18 EXP)  (gained 18)
- [EXP] no duplicate EXP from damage/death events on a dead monster
- [Skill] no target -> 'no_target' (enemy skill)
- [Skill] Sword Slash activates
- [Skill] MP consumed (6)  (54.0 -> 48.0)
- [Skill] cooldown started
- [Skill] reuse during cooldown -> 'cooldown'
- [Skill] physical skill damage applied (or a logged miss)  (dealt 96.0)
- [Skill] cooldown expires (2.5 s)
- [Skill] not enough MP -> 'no_mp'
- [Skill] Defensive Stance (self buff) activates
- [Skill] defence x1.6 while buffed  (49.0 -> 78.4)
- [Skill] buff expires and defence returns
- [Skill] target too far -> 'out_of_range' (skipped: second kekoon nearby)
- [Skill] Fireball starts casting (0.8 s)
- [Skill] MP not spent until the cast completes
- [Skill] cast bar visible while casting
- [Skill] Fireball: 18 MP spent when the cast completes  (drop 17.8)
- [Skill] Fireball: projectile hit -> magic damage  (2000 -> 1808)
- [Skill] Fireball: target burning
- [Skill] burn deals damage over time
- [Skill] Ice Bolt casts
- [Skill] Ice Bolt slows the target
- [Skill] Lightning Strike casts (1.2 s)
- [Skill] Lightning stuns the target
- [Skill] cast again
- [Skill] moving interrupts the cast, no MP spent
- [Skill] dead target -> 'no_target'
- [Skill] Heal (self) casts without a target
- [Skill] Heal restores HP  (261 -> 381)
- [Skill] Protection: +20 defence
- [Skill] Holy Attack casts
- [Skill] Holy Attack deals magic damage
- [Skill] Rogue Evasion buff: +35% evasion
- [Skill] Critical Shot from 9 m (ranged)
- [Skill] Critical Shot projectile resolves on arrival (damage or miss)  ([165.505683516063])
- [Monster] monster attacks the player (DamageCalculator)  (after 65 frames)
- [Monster] monster hit reported in combat log
- [Monster] monster AI in a combat state  (Attack)
- [Monster] monster has defence and level in combat stats  ({ "level": 7, "attack": 16.0, "magic_power": 16.0, "defense": 13.0, "magic_defense": 7.8, "crit_chance": 0.05, "evasion": 0.04 })
- [Monster] player kills the monster  (85 frames)
- [Monster] dead monster leaves the zone population
- [Monster] dead monster stops colliding / being targetable
- [Monster] monster respawns after 15 s  (4/4)
- [Player] player dies
- [Player] skills blocked while dead
- [Player] basic attack blocked while dead
- [Monster] hit landing on a dead player: no '0 damage' log, target dropped
- [Player] respawns with full HP/MP, buffs cleared
- [Player] MP regenerates
- [Player] HP regenerates after the delay
- [Keyboard] Tab selects a target
- [Keyboard] F starts attacking the target
- [Keyboard] key 2 uses hotbar skill 2
- [Keyboard] F7 = quality LOW (moved from 1)
- [Touch] tap on monster selects it
- [Touch] ATK button engages the target
- [Touch] skill button 1 uses Power Strike
- [Touch] skill button shows cooldown overlay
- [Touch] large touch targets (>= 88 px)
- [Touch] desktop hotbar hidden while touch controls shown
- [HUD] hotbar has the 3 class skills
- [HUD] hotbar cooldown indicator
- [HUD] floating damage numbers shown
- [HUD] combat log lists the skill
- [HUD] notification for invalid use
- [HUD] HP / MP / EXP / level shown
- [HUD] compact debug overlay (touch) shows only quality/FPS lines
- [HUD] full debug overlay on desktop includes key help
- [Compat] V2 map: trees, navmesh, spawn zones
- [Compat] V3 character nodes intact
- [Compat] V3 equipment sockets intact
- [Compat] quality LOW/MED/HIGH switch still works
