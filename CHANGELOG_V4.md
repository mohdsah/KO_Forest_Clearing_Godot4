# Changelog – V4 (Combat & Classes)

Built on V3 (commit 2a0e29c). Independent project: no RenegadesKO code, assets or server connection. No multiplayer — everything is single-player and local.

## Added
- **4 data-driven classes** (`characters/attributes/classes/*.tres`, `CharacterClassData`): Warrior (tank, highest HP/defence/attack), Rogue (fastest attacks and movement, highest crit/evasion), Mage (highest magic power/MP, fragile), Priest (healer/support). Each has id, role, description, base STR/DEX/INT/Health, HP/MP/attack/magic/defence/crit/evasion formulas, attack interval, basic-attack range, starting equipment and 3 starting skills.
- **CharacterClassManager** (`characters/classes/character_class_manager.gd`): applies a class (stats, equipment, skills, speeds, tunic colour), keeps level/EXP and refunds stat points on switch.
- **CombatManager** (`characters/combat/combat_manager.gd`, replaces `characters/player/player_combat.gd`): tap/click to select, click again to attack, Tab cycle, F attack, valid-target checks, range, cooldown from class attack speed, faces target, damage applied at the swing hit point, stops when the target dies, red ring + arrow target indicator.
- **DamageCalculator** (`characters/combat/damage_calculator.gd`): single formula for physical, magic and heal — attack/magic power, defence/magic defence (`100/(100+def)`), level difference (±3 %/level, 0.7–1.3), critical ×1.75, ±10 % variation, miss chance (5 % + evasion + level gap, physical only), min 1 damage, NaN/negative-safe. Used by player attacks, skills and monster attacks.
- **SkillManager + 12 skills** (`characters/skills/`): Power Strike, Sword Slash, Defensive Stance; Quick Strike, Critical Shot, Evasion; Fireball, Ice Bolt, Lightning Strike; Heal, Protection, Holy Attack. Each has id, name, description, MP cost, cooldown, cast time, range, power/flat value and target type. Real effects: damage, crit bonus, homing projectiles, burn (DoT), slow, stun, timed stat buffs, heal. Casts are interrupted by moving, death or target loss; MP/cooldown are spent when the skill fires.
- **Monster combat**: defence/evasion/crit per monster type, attacks resolved through DamageCalculator, hit reaction flash, burn/slow/stun status, `get_combat_stats()`, killer credited for DoT kills, EXP granted exactly once.
- **CombatFeedback** (`characters/combat/combat_feedback.gd`): pooled floating damage/heal/MISS numbers and hit sparks, combat log signal.
- **Combat HUD**: desktop skill hotbar (keys 1–3) with cooldown sweep and seconds, cast bar, active buffs, target status (Burning/Slowed/Stunned), combat log (last 5 lines), notifications ("Select a target first", "Not enough MP", …), "Change class" button.
- **Android/touch**: 3 skill buttons in an arc around ATK (class colours, labels, cooldown pie), TGT button cycles targets, tap a monster to select.
- **Class selection screen** (`ui/class_select/`): name, role, description, starting attributes (computed with starting equipment, identical to in-game values), starting skills with MP/CD/cast/range. Shown on first launch; choice saved to `user://ko_forest_save.cfg` (`SaveManager`), together with level/EXP/stat points. No account or login.
- New equipment: oak staff, mage robe, priest robe.
- Tests: `tests/v4_test_runner.gd` (127 checks); `tests/run_tests.sh` now runs V3 + V4 suites strictly. Screenshot script covers class select and combat.

## Changed
- Quality hotkeys moved from 1/2/3 to **F7/F8/F9** (1/2/3 are now skills).
- Click on a monster now selects it; clicking the selected monster again attacks (classic KO). Previously one click selected and attacked.
- `HealthComponent.take_damage(amount, source, mitigated)` — `mitigated=true` skips the old V3 defence step because the calculator already applied defence. Monster damage to the player now uses the calculator.
- Warrior class data rebalanced to be the tank (other classes are new).
- Debug help panel made narrower so it no longer overlaps the target frame.

## Removed
- `characters/player/player_combat.gd` (functionality moved into CombatManager; node name `Combat` unchanged).

## Preserved
- V1/V2 forest map, navmesh, spawn zones, monster AI states (IDLE/PATROL/ALERT/CHASE/ATTACK/RETURN/DEAD), respawn, LOW/MED/HIGH quality.
- V3 character, equipment sockets, animation state machine, camera, status panel, joystick — V3 test suite still 90/90.

## V4.1 fixes (after first Android test)
- Monster attack finishing after the player died no longer logs "hits you for 0"; the monster drops the dead target. Misses are logged ("X misses you").
- Debug overlay is compact (quality + FPS) on touch devices so it no longer covers the STAT button; F6 switches compact/full together with the touch UI.
