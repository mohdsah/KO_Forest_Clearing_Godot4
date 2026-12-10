# V3 pre-audit (Phase 1)

Audited commit `3a3df6a` (V2), 2026-12-11. The V2 backup is `KO_Forest_V2_backup.zip` (delivered separately). Git commit `3a3df6a` is the restore point.

## 0. V2 run check (real engine)
- **Engine:** Godot **4.7.2.stable.official**, Linux, `--headless`.
- **Import (`--import`):** OK. No script errors. The ForestMap editor preview builds: `843 trees (510 colliders) | 11180 grass clumps` on MEDIUM.
- **Main scene, 900 frames:** OK. No script errors.
  - Map: `939 trees (510 colliders) | 22499 grass clumps` on HIGH.
  - Navmesh warnings: `agent_height is ceiled` / `agent_max_climb is floored` to cell height. These are values that aren't multiples of 0.25, so they're harmless. Fixed in V3.
- **Not checked before V3:** whether monsters spawn and patrol, and whether combat works. Headless output has no errors, but nothing asserted them either. The V3 test runner now checks these explicitly (see TEST_REPORT_V3.md).

## 1. Project structure (V2)
| Folder | Content |
|---|---|
| `maps/forest_clearing/` | Map root, terrain, trees, rocks, grass, vegetation, props, spawn zones, navigation, environment, shared mesh/shader code |
| `gameplay/` | `health_component.gd`, `monster_stats.gd` + `stats/*.tres` (8 monsters), `monster_database.gd`, `monster_ai.gd`, `base_monster.gd` / `BaseMonster.tscn`, `creature_model.gd`, `creature_mesh_builder.gd`, `creature.gdshader` |
| `demo/` | `Main.tscn` / `main.gd`, `TestPlayer.tscn` / `test_player.gd`, `player_combat.gd`, `debug_hud.gd`, legacy `DummyMonster` |

## 2. Player controller: `demo/test_player.gd` (175 lines)
- `CharacterBody3D`, physics layer 2, mask 1, in group `player`.
- **Movement:**
  - WASD/arrows, camera-relative.
  - Shift = run (×1.6 of 5 m/s), Space = jump.
  - Left click = click-to-move.
- **Touch:** the left half of the screen is an invisible stick, the right half orbits the camera. There are no visible buttons.
- **Model:** rotates to face the movement direction (`$Model.rotation.y`).
- **V2 API added for combat:** `move_to`, `stop_moving`, `has_move_input`, `face_towards_world`.
- **Gaps:**
  - The camera code is mixed into the controller.
  - There is no run toggle for touch, no visible joystick or buttons, and no external move input API.

## 3. Camera
- Nodes `CameraPivot` (yaw) → `SpringArm3D` (pitch, collides with layer 1) → `Camera3D`. Code lives in `test_player.gd`.
- Right-drag orbits, the wheel zooms 3–18 m, and the camera far plane follows quality.
- **Gaps:** no pinch zoom, and no follow smoothing.

## 4. Models and animations
- **Model:** `gameplay/creature_model.gd` + `creature_mesh_builder.gd::knight()`.
  - The model is **one procedural mesh**. Sword, shield, helmet and armour are baked into it.
  - It is animated on the GPU by `creature.gdshader` (limb groups in UV/UV2, instance uniforms).
- **Animations:**
  - **Idle:** breathing bob.
  - **Walk:** limb swing.
  - **Run:** the same as walk, only faster. There is no run animation.
  - **Attack:** arm slash.
  - **Hit:** red flash only, no pose.
  - **Death:** tilt over.
- **Gaps:**
  - There is no state machine. Animation runs on implicit parameters.
  - Run and hit have no real poses.
- **Equipment:** there are **no attachment points**. The equipment can't be swapped without rebuilding the mesh.

## 5. Health and damage
- `gameplay/health_component.gd`: `take_damage`, `heal`, `reset`, regen, and the signals `damaged`, `died`, `health_changed`.
- `monster_ai.gd` finds players through group `player` plus a child node named **`Health`**. This contract must stay.
- `demo/player_combat.gd`:
  - Targeting: click/tap a monster, Tab = nearest, Esc = clear.
  - Auto-attack does 18–28 damage. EXP counts up, but there are no levels.
  - Respawn happens after 4 s.
- **Gaps:** no MP, no level, no attributes, no defence.

## 6. Reusable as-is
- **Map:** all of `maps/`, kept unchanged.
- **Monsters:** `BaseMonster`, `MonsterAI`, `MonsterStats`, spawn manager.
- **Health:** `HealthComponent` (only a defence term is added).
- **Rendering:** `creature.gdshader` + `CreatureModel`, extended for sockets, run and hit.
- **Demo:** `debug_hud.gd`.

## 7. Missing assets
- **No character art files exist** (no `.glb`/`.fbx`/`.gltf`/`.obj`), **no skeleton/rig**, and **no animation clips**.
- V3 therefore uses **clearly labelled procedural placeholders**:
  - knight body, helmet, armour, sword, shield, axe, mace, cape;
  - code-driven animations.
- The equipment system also accepts a real `Mesh` or `PackedScene` (e.g. an imported GLB) per item, so real art can replace the placeholders without changing the character scene.
