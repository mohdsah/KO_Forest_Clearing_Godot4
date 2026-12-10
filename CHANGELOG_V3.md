# Changelog V3 – MMORPG character system (2026-12-11)

Built on V2. The forest map, monster AI and spawns, quality presets, debug HUD and the legacy `demo/TestPlayer.tscn` are all kept. Engine: Godot 4.7.2.

## New
- **`characters/player/PlayerCharacter.tscn`**, a reusable player with nodes Model, Health, Attributes, Equipment, Animator, Combat and CameraRig.
  - **Controller** (`player_character.gd`):
    - WASD/arrows, camera-relative.
    - Walk 3.5 m/s and run 6.5 m/s. Shift held swaps walk/run, R toggles run.
    - Space jumps. Left click moves to the clicked point.
    - The character turns to face its movement direction, and input locks on death.
    - Respawn is automatic and the API is reusable.
  - **Camera** (`player_camera.gd`):
    - Smooth follow, with a SpringArm3D so it doesn't go through walls.
    - Right-drag orbits and the mouse wheel zooms.
    - On touch, a free finger orbits and two fingers pinch to zoom.
  - **Animation state machine** (`character_animator.gd`): Idle, Walk, Run, Attack, Hit, Death. These are procedural **placeholder** clips.
- **Attributes** (`characters/attributes/`), data-driven through `CharacterClassData` (`classes/warrior.tres`):
  - HP, MP, Level, EXP, STR, DEX, INT and Health.
  - HP/MP regeneration (HP only after a delay with no damage).
  - EXP curve, multi-level gains, stat points and full heal on level-up.
  - Defence reduces incoming damage. Respawn is built in, and save/load is available through `to_dict` / `from_dict`.
- **Equipment** (`characters/equipment/`):
  - 5 sockets: Head, Body, RightHand, LeftHand, Back.
  - The hand sockets follow the GPU-animated arms, because the CPU computes the same angles as the shader.
  - `EquipmentItem` resources carry slot, bonuses and the visual. The visual can be a scene (e.g. GLB), a mesh, or a procedural placeholder.
  - 12 demo items. Two-handed weapons are handled, and items can be swapped at runtime without rebuilding the scene.
- **HUD** (`ui/hud/`), medieval style:
  - Player frame (name, level, class, HP/MP), EXP bar and target frame.
  - Status panel (C or STAT): attributes with stat point buttons, derived stats, and equipment slots you tap to change.
  - Level-up toast and death overlay.
- **Android controls** (`ui/touch/`):
  - Multi-touch joystick plus ATK, RUN (toggle), TGT and STAT buttons.
  - They show automatically on touch screens. F6 shows them on desktop.
  - Responsive UI: `canvas_items` stretch.
- **Tests:** `tests/v3_test_runner.gd` (90 checks) and `tests/run_tests.sh` (strict: also fails on any engine/script error). `tests/screenshot.gd` renders screenshots.

## Changed / fixed
- **`gameplay/creature_model.gd`:**
  - Knight rig with sockets, run blend (bigger stride plus forward lean), hit flinch pose.
  - Animation LOD: creatures more than 35 m from the camera update every 4th frame.
  - Shadow toggle. The V2 API still works for monsters.
- **`gameplay/creature.gdshader`:** instance uniform `swing_scale`.
- **`creature_mesh_builder.gd`:** `knight_base()` (body without gear) plus rig constants.
- **`gameplay/health_component.gd`:** `defense` (0 = V2 behaviour).
- **`gameplay/base_monster.gd`:** kill EXP goes to `Attributes`, and there are no monster shadows on LOW.
- **Foliage camera fade** (MED/HIGH): the foliage shader is split into `foliage_common.gdshaderinc` plus a `foliage_fade` variant. Leaves right in front of the camera dither away. LOW keeps the shader without `discard` (better for weak GPUs).
- **Fix: black grass.** On the Compatibility renderer, MultiMesh custom data was multiplied into the vertex colour. Instances now get explicit white instance colours.
- **Fix: grass back-face lighting** on double-sided blades.
- **Fix: quality auto-detect** now uses the renderer actually running (`RenderingServer.get_current_rendering_method`) instead of the project setting.
- **Fix: navmesh agent values** (height 2.0, climb 0.5), which removes the precision warnings.
- **Fix: starting HP.** The character now spawns with full HP after the starting equipment has been applied.
- **`demo/Main.tscn`:** uses PlayerCharacter, CharacterHUD and TouchControls. The debug overlay moves to the top right.
