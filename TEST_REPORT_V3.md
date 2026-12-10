# Test report V3

**Environment:** Godot **4.7.2.stable.official** (Linux), run with `tests/run_tests.sh`, which calls `godot --headless --fixed-fps 60 --path . -s tests/v3_test_runner.gd`. The script fails on any FAIL **and** on any `SCRIPT ERROR` / `ERROR` in the engine output.

**Result:** **90/90 PASS, 0 engine/script errors, in 5 consecutive runs (plus 10 earlier runs of the 89-check version).**

## What was tested and how
| # | Area | Method |
|---|---|---|
| 1 | Spawning | Main.tscn loaded; position vs the Karus spawn, on floor, full HP including equipment bonuses |
| 2 | Walking / running / jump | Input actions pressed for 60 physics frames; measured distance (3.50 m / 6.50 m per second); Shift inversion; jump height and landing |
| 3 | Rotation | Model yaw vs movement direction (error 0.000 rad) |
| 4 | Camera | Active camera, follow distance, orbit, zoom clamp, spring arm length |
| 5 | Animation transitions | State history Idle/Walk/Run, Attack → Idle, Hit → Idle, weapon socket rotation during attack |
| 6 | HP / MP | Damage with defence formula, MP use/fail, MP regen, HP regen only after delay, HUD bar value |
| 7 | EXP / level | Threshold, level-up, stat points, max HP growth, full heal, stat spending, multi-level gain, HUD level text |
| 8 | Equipment | 5 sockets, starting items visible, replace on the same socket, bonus recalculation, two-handed vs shield, unequip, HUD slot cycling, hand socket follows the arm swing |
| 9 | Death / respawn | died signal, DEATH state, input lock, overlay, respawn after delay, full HP/MP, spawn position, IDLE |
| 10 | Android touch | Touch events pushed into the viewport: joystick moves the player, a second finger orbits the camera at the same time (multi-touch), release stops, RUN/ATK/STAT buttons |
| 11 | Monster AI compatibility | 30 monsters spawned by the V2 manager; a wolf patrols, detects (Alert/Chase), damages player Health; player auto-attack kills it; EXP granted; target cleared |
| 12 | V2 map compatibility | map_ready + navmesh, 939 trees, navmesh query at the arena, quality switch LOW/HIGH/MED at runtime, player still grounded |

## Visual checks (screenshots)
Rendered with the Compatibility renderer on Xvfb + Mesa (`tests/screenshot.gd`); see `docs/V3_screenshots.png`. These led to fixes that the logic tests could not catch:
- **Black grass:** MultiMesh custom data was multiplied into COLOR on Compatibility. Found by A/B renders (constant albedo was bright, raw COLOR was dark). Fixed and re-rendered.
- **Camera inside tree canopies:** fixed with the MED/HIGH dithered foliage fade, and re-rendered on MEDIUM.
- **Status panel overlapping the touch joystick:** layout fixed.
- **Character spawning at ~73% HP:** init order, fixed, and test 1 extended.

## Bugs found by testing and fixed during V3
- `VirtualJoystick` class name clashed with a native Godot 4.7 class (renamed `TouchJoystick`).
- Assigning a property on a `const` resource is a parse error in 4.7 (environment controller).
- Quality auto-detect ignored the renderer actually in use.
- Test-isolation issue: a target left over from the touch test made the player walk away during the monster test. This was found by tracing AI state changes; the game behaviour itself was correct.

## NOT tested (honest scope)
- The Mobile/Vulkan and Forward+ renderers (no Vulkan driver here): **shadows, SSAO, volumetric fog and the look on your phone were not seen.**
- A real Android device: real fingers, screen sizes, FPS and thermals.
- Network/multiplayer (not implemented).

## Raw output (last run)
```
PASS  [12 Map] map_ready emitted (navmesh baked)  (1222 frames)
PASS  [1 Spawn] player in group 'player' with Health/Attributes/Equipment
PASS  [1 Spawn] spawned at Karus spawn  (dist 0.00)
PASS  [1 Spawn] spawns with full HP/MP (equipment bonuses included)  (300 / 300)
PASS  [1 Spawn] standing on terrain  (y -0.03 ground -0.03)
PASS  [2 Walk/Run] walks ~3.5 m in 1 s  (3.50 m)
PASS  [2 Walk/Run] animator WALK while walking  (Walk)
PASS  [2 Walk/Run] runs ~6.5 m in 1 s  (6.50 m)
PASS  [2 Walk/Run] animator RUN while running  (Run)
PASS  [2 Walk/Run] Shift inverts run toggle
PASS  [2 Walk/Run] stops and returns to IDLE  (Idle)
PASS  [2 Walk/Run] jump leaves the ground  (dy 0.77)
PASS  [2 Walk/Run] lands again
PASS  [3 Rotation] model faces movement direction (right)  (error 0.000 rad)
PASS  [3 Rotation] model faces movement direction (back)  (error 0.000 rad)
PASS  [4 Camera] player camera is the active camera
PASS  [4 Camera] rig follows the player  (0.00 m)
PASS  [4 Camera] camera moved with the player  (3.48 m)
PASS  [4 Camera] orbit changes yaw
PASS  [4 Camera] zoom clamped to max
PASS  [4 Camera] camera distance <= spring length
PASS  [5 Animation] IDLE, WALK and RUN all reached
PASS  [5 Animation] attack starts ATTACK
PASS  [5 Animation] weapon arm swings during attack (socket rotates)  (1.87 rad)
PASS  [5 Animation] ATTACK returns to IDLE  (Idle)
PASS  [5 Animation] damage triggers HIT  (Hit)
PASS  [5 Animation] HIT returns to IDLE  (Idle)
PASS  [6 HP/MP] damage reduced by defense  (hp 228.1 expected 228.1 (def 39))
PASS  [6 HP/MP] use_mp spends MP
PASS  [6 HP/MP] use_mp fails when MP too low
PASS  [6 HP/MP] MP regenerates  (56.0 -> 60.4)
PASS  [6 HP/MP] no HP regen during regen delay
PASS  [6 HP/MP] HP regenerates after delay  (228.1 -> 240.7)
PASS  [6 HP/MP] HUD HP bar shows current HP  (240.7 vs 240.7)
PASS  [7 EXP/Level] EXP accumulates below threshold
PASS  [7 EXP/Level] level up at threshold
PASS  [7 EXP/Level] stat points granted
PASS  [7 EXP/Level] max HP grows with level  (300 -> 332)
PASS  [7 EXP/Level] full heal on level up
PASS  [7 EXP/Level] spend stat point
PASS  [7 EXP/Level] multi-level gain from big EXP  (level 4)
PASS  [7 EXP/Level] HUD shows level  (Lv 4 Warrior)
PASS  [8 Equipment] socket Head exists
PASS  [8 Equipment] socket Body exists
PASS  [8 Equipment] socket RightHand exists
PASS  [8 Equipment] socket LeftHand exists
PASS  [8 Equipment] socket Back exists
PASS  [8 Equipment] starting item visible in slot Head
PASS  [8 Equipment] starting item visible in slot Body
PASS  [8 Equipment] starting item visible in slot RightHand
PASS  [8 Equipment] starting item visible in slot LeftHand
PASS  [8 Equipment] starting item visible in slot Back
PASS  [8 Equipment] sword replaced by axe on the same socket
PASS  [8 Equipment] attack recalculated from item bonuses  (51.5 -> 53.1 (expected 53.1))
PASS  [8 Equipment] two-handed weapon removes shield
PASS  [8 Equipment] shield removes two-handed weapon
PASS  [8 Equipment] unequip helmet removes visual and defense
PASS  [8 Equipment] HUD status panel cycles BACK slot (cape swap)
PASS  [8 Equipment] hand socket swings with the arm over a walk cycle  (max 0.27 rad, hand moved 0.39 m)
PASS  [8 Equipment] sockets are children of the animated body
PASS  [9 Death] died signal + dead state
PASS  [9 Death] animator DEATH
PASS  [9 Death] input locked while dead
PASS  [9 Death] HUD death overlay visible
PASS  [9 Death] respawned after delay
PASS  [9 Death] full HP/MP after respawn
PASS  [9 Death] back at spawn point
PASS  [9 Death] animator back to IDLE  (Idle)
PASS  [9 Death] death overlay hidden
PASS  [10 Touch] touch controls shown, legacy stick disabled
PASS  [10 Touch] joystick drag moves the player  (3.18 m, vector (0.0, -0.909091))
PASS  [10 Touch] second finger orbits camera (multi-touch)  (yaw 1.14 -> 0.18)
PASS  [10 Touch] releasing stick stops the player
PASS  [10 Touch] RUN button toggles running
PASS  [10 Touch] ATTACK button fires
PASS  [10 Touch] STATUS button opens status panel
PASS  [11 Monsters] monsters spawned by V2 spawn manager  (30 monsters)
PASS  [11 Monsters] wolf found
PASS  [11 Monsters] monster AI patrolling/idle before contact  (Idle)
PASS  [11 Monsters] monster detects and chases/attacks the player  (["Attack"])
PASS  [11 Monsters] monster damage reaches player Health  (376 -> 364 after 10 frames)
PASS  [11 Monsters] player auto-attack kills the wolf  (140 frames)
PASS  [11 Monsters] kill grants EXP to attributes
PASS  [11 Monsters] target cleared after kill
PASS  [12 Map] V2 forest generated  (939 trees)
PASS  [12 Map] navmesh available at arena centre  ((0.0, 0.25, 0.0))
PASS  [12 Map] quality switch 0 keeps player alive & grounded
PASS  [12 Map] quality switch 2 keeps player alive & grounded
PASS  [12 Map] quality switch 1 keeps player alive & grounded
PASS  [12 Map] player still on floor after rebuilds
RESULT: 90/90 PASS
Engine/script errors: 0
```
