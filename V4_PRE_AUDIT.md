# V4 pre-audit (Phase 1)

Audited commit `2a0e29c` (V3). The backup is `KO_Forest_V3_backup.zip`, and the git commit is the restore point. In the V3 state, the strict test suite passes 90/90 with 0 errors in Godot 4.7.2.

## Existing systems
| System | Files | Notes for V4 |
|---|---|---|
| PlayerCharacter scene | `characters/player/PlayerCharacter.tscn` | Model, Health, Attributes, Equipment, Animator, Combat, CameraRig |
| Controller | `characters/player/player_character.gd` | walk/run/jump/click-move, `move_to` / `stop_moving` / `face_towards_world` API, death lock, respawn |
| Attributes | `characters/attributes/character_attributes.gd` + `character_class_data.gd` + `classes/warrior.tres` | Data-driven, but **one class only**. No magic power, crit, attack speed, evasion or buffs |
| HP | `gameplay/health_component.gd` | `take_damage` applies its own `defense` (V3). The monster AI damages players through it |
| MP | `character_attributes.gd` | `use_mp`, regen. **No consumer yet** (no skills) |
| Player combat | `characters/player/player_combat.gd` | Click/tap/Tab target, auto-attack. **Damage is applied instantly** with no hit point, a fixed 1.1 s interval, no miss/crit, no target indicator |
| Damage | spread across 3 places | `roll_damage()` (player), `stats.damage_at()` (monster AI), `defense` inside Health. **Not centralised** |
| Monster AI | `gameplay/monster_ai.gd` | States IDLE/PATROL/ALERT/CHASE/ATTACK/RETURN/DEAD, windup before the hit, leash. Monsters have **no defence** |
| Monster spawning | `maps/forest_clearing/MonsterSpawnPoints/*` | 8 zones, respawn timers, `died` / `tree_exiting` both handled, kill reward guarded by `is_dead` |
| Animation | `characters/animation/character_animator.gd` + `gameplay/creature_model.gd` | Attack, Hit and Death one-shots exist (placeholder procedural) |
| HUD | `ui/hud/character_hud.gd`, `ui/touch/*` | HP/MP/EXP/target frame/status. **No hotbar, cooldowns, damage numbers or combat log** |
| Quality | `maps/forest_clearing/Shared/forest_config.gd` | LOW/MED/HIGH. **Keys 1/2/3** are used for quality switching in `demo/main.gd` |
| Save | `to_dict` / `from_dict` only | **No save file** is written anywhere |

## Gaps V4 must fill
Four classes, a class manager, class selection with save, a central damage calculator, combat with a hit point / range / cooldown, a target indicator, a skill system with real effects (buffs, slow, burn, stun, heal), monster defence and evasion, a hotbar with cooldowns, damage numbers, and a combat log.

## Conflict to resolve
Keys 1/2/3 are wanted as skill hotkeys (classic MMO). Quality switching moves to **F7/F8/F9**, and the debug overlay text is updated.
