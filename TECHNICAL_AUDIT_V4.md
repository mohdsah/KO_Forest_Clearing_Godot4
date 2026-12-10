# Technical Audit – V4

## Architecture

```
PlayerCharacter (CharacterBody3D, group "player")
├─ Health      HealthComponent      HP pool, death, last_attacker
├─ Attributes  CharacterAttributes  class data → stats, MP, EXP, buffs (modifiers), get_combat_stats()
├─ Equipment   EquipmentManager     V3 sockets + stat bonuses
├─ Animator    V3 state machine
├─ Combat      CombatManager        target select/cycle, basic attack, hit point, indicator
├─ Skills      SkillManager         3 class skills, cooldowns, cast, MP, effects
└─ CameraRig
Main
├─ CombatFeedback  pooled damage numbers / sparks / log signal
├─ CharacterHUD    bars, target frame, hotbar, cast bar, log, notices
├─ TouchControls   joystick, ATK, 3 skills, RUN, TGT, STAT
└─ ClassSelect     (created on demand, CanvasLayer 20)
```

Data flow for any hit: attacker `get_combat_stats()` + defender `get_combat_stats()` → `DamageCalculator.calculate()` → `HealthComponent.take_damage(amount, source, true)` → CombatFeedback numbers + log. One formula for player basic attacks, all skills and monster attacks.

## Class balance (level 1 with starting equipment, measured in tests)

| Class | HP | MP | Attack | Magic | Defence | Crit | Attack interval | Run |
|---|---|---|---|---|---|---|---|---|
| Warrior | 380 | 46 | 55 | 2 | 45 | 8 % | 1.15 s | 6.5 |
| Rogue | 190 | 72 | 50 | 4 | 17 | 27 % | 0.74 s | 7.4 |
| Mage | 144 | 407 | 16 | 88 | 8 | 10 % | 1.36 s | 6.5 |
| Priest | 265 | 208 | 33 | 43 | 27 | 7 % | 1.26 s | 6.5 |

All values come from `.tres` data files and can be tuned without code changes.

## Correctness safeguards
- EXP: `base_monster._on_died` returns early if already dead; test confirms extra damage/death calls on a dead monster give no EXP.
- DoT kills are credited through `HealthComponent.last_attacker`.
- Dead monsters: collision layer 0, removed from zone, not valid targets; respawn through the existing V2 spawn manager.
- Calculator clamps NaN/negative inputs and returns ≥ 1 damage; crit ≤ 75 %, evasion ≤ 60 %, attack interval ≥ 0.35 s.
- Casting is cancelled by movement, death or target loss; MP and cooldown are spent only when the skill fires.
- Buffs are cleared on death/respawn and on class change.
- Class-select preview uses the same formula as `CharacterAttributes.recalculate()`; a test asserts they match for all 4 classes.

## Performance
- Damage numbers and sparks are pooled (24 + 8 nodes, created once). Projectiles are one small unshaded sphere each, freed on hit (max 4 s life).
- No new lights or particle systems; LOW/MED/HIGH presets unchanged. Measured in the screenshot run (Compatibility renderer, Xvfb software GL): LOW ~100–165 draw calls with combat UI. FPS in that run (≈4) reflects CPU software rendering only, not real hardware.

## Known limitations (honest)
- Tested only on the **Compatibility** renderer under Xvfb + Mesa software GL. Mobile/Forward+ renderers and a real Android device were **not** tested (no GPU/Vulkan in the build environment).
- No multiplayer, party system or other players — the Priest's Heal/Protection target the player only (ALLY type = self in single-player).
- No inventory/loot drops or skill levelling; skills are the 3 fixed per class.
- Skill and attack animations reuse the V3 attack animation (with a colour flash); there are no unique per-skill animations or VFX beyond projectiles, sparks and numbers.
- Monster balance is first-pass: several monsters attacking a fresh level-1 Mage together can kill it.
- Floating monster name tags can look large when a monster is very close to the camera (pre-existing V2 behaviour).
