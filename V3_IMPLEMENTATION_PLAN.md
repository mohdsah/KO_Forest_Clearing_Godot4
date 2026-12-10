# V3 implementation plan

Rule: V2 map, monster AI, spawns and quality settings stay untouched (only additive hooks). `demo/TestPlayer.tscn` is kept working as legacy.

## New files
```
characters/player/PlayerCharacter.tscn     reusable player scene (root CharacterBody3D, group "player")
characters/player/player_character.gd      movement: keyboard / virtual joystick / click-to-move, walk/run, jump, rotation, death lock
characters/player/player_camera.gd         follow camera: orbit (mouse/touch), zoom (wheel/pinch), smoothing, collision (SpringArm3D)
characters/player/player_combat.gd         targeting + auto-attack, damage from attributes, attack button API
characters/animation/character_animator.gd state machine IDLE/WALK/RUN/ATTACK/HIT/DEATH driving CreatureModel
characters/attributes/character_class_data.gd + classes/warrior.tres   data-driven class growth
characters/attributes/character_attributes.gd   HP(→Health) MP Level EXP STR DEX INT HEALTH, regen, level-up, stat points, respawn
characters/equipment/equipment_item.gd + items/*.tres     item data (slot, bonuses, mesh / scene / procedural kind)
characters/equipment/equipment_manager.gd  equip/unequip to sockets Head, Body, RightHand, LeftHand, Back
characters/equipment/equipment_meshes.gd   procedural placeholder meshes (helmet, armour, sword, shield, axe, mace, cape)
ui/hud/CharacterHUD.tscn + character_hud.gd + medieval_style.gd   name/level, HP/MP/EXP bars, target frame, status panel, death overlay
ui/touch/TouchControls.tscn + virtual_joystick.gd + touch_button.gd   joystick, attack, run, target, status
tests/v3_test_runner.gd                    automated headless tests (12 Phase 8 items)
```

## Modified files
- `gameplay/creature_model.gd`:
  - knight base rig with sockets that follow the GPU limb animation (same maths on the CPU);
  - run/hit poses and distance-based animation throttling;
  - the V2 API is kept.
- `gameplay/creature.gdshader`: adds an instance uniform `swing_scale` (run).
- `gameplay/creature_mesh_builder.gd`: `knight_base()` (body without equipment) + rig constants. `knight()` is kept.
- `gameplay/health_component.gd`: `defense` (0 by default, so monsters are unchanged).
- `gameplay/base_monster.gd`: EXP goes to `Attributes` when present, and monster shadows depend on quality.
- `demo/Main.tscn` / `main.gd` / `debug_hud.gd`: PlayerCharacter + CharacterHUD + TouchControls. The debug HUD moves to the top right.
- `maps/forest_clearing/Navigation/forest_navigation.gd`: agent height 2.0 and climb 0.5 (fixes the precision warnings).
- `project.godot`: stretch mode `canvas_items` / `expand` (responsive UI) and input actions.

## Contracts kept
- Group `player` and child `Health` with `take_damage(amount, source)` / `is_dead`, used by the monster AI.
- `Model` node API: `play_attack`, `play_hit`, `play_death`, `reset_pose`.

## Test plan
`godot --headless --fixed-fps 60 --path . -s tests/v3_test_runner.gd` loads `demo/Main.tscn`, waits for `map_ready`, simulates input (actions and touch events) and asserts all 12 Phase 8 items. Any `SCRIPT ERROR` in the output is a failure. Results go into TEST_REPORT_V3.md.
