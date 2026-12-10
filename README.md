# Knight Online – Forest Clearing V4 (Godot 4.7)

V4 adds classic target-based combat and four classes (Warrior, Rogue, Mage, Priest) with 12 skills, a central DamageCalculator, monster defence/status effects, a combat HUD (hotbar, cast bar, combat log, damage numbers), Android skill buttons and a class selection screen saved locally. See CHANGELOG_V4.md, TECHNICAL_AUDIT_V4.md and TEST_REPORT_V4.md (V3 90/90 + V4 127/127 automated checks in Godot 4.7.2). Screenshots: docs/V4_screenshots.png.

V3 added a reusable MMORPG player character: `characters/player/PlayerCharacter.tscn` with attributes, equipment, animation state machine, camera, HUD and Android touch controls. See CHANGELOG_V3.md, TECHNICAL_AUDIT_V3.md and TEST_REPORT_V3.md (90/90 automated checks in Godot 4.7.2). V2 history is in CHANGELOG.md.

Run tests: `GODOT=/path/to/godot tests/run_tests.sh`

A fantasy forest clearing map in the style of classic Knight Online, with a third-person test knight and placeholder monsters so you can walk it straight away.

**Run it:** open `project.godot` in Godot 4.3 or newer and press F5. The main scene is `res://demo/Main.tscn`.

| Input | Action |
|---|---|
| WASD / arrows, Shift, Space | Move, run, jump |
| Left click | Click-to-move (KO style) |
| Right-drag, mouse wheel | Orbit and zoom the camera |
| Touch | Left half = virtual stick, right half = orbit |
| Click / tap a monster | Select it as target (click/tap it again = walk to it and auto-attack) |
| Tab / F / Esc | Cycle targets / attack the target (or the nearest monster) / clear the target |
| 1 / 2 / 3 | Use hotbar skills 1–3 of your class |
| R / C | Toggle walk/run / character status panel |
| Touch | Joystick + ATK, 3 skill buttons around ATK, RUN, TGT and STAT (F6 shows them on desktop) |
| F7 / F8 / F9 | Switch quality to LOW / MEDIUM / HIGH at runtime (moved from 1/2/3 in V4) |
| F4 / F3 | Show spawn-zone debug rings / hide the HUD |

## Map layout (200 × 200 m)

- **Arena:** radius 25 m (50 m across). It is flat, with short grass in the middle so players stay visible, and tall grass and wildflowers toward the edge. Two low rock clusters give light cover.
- **Tree line:** starts at r ≈ 30 m. It mixes broadleaf trees and pines, with more pines further out, and has small glades inside.
- **Trails:** four winding trails lead out of the arena to `ZoneExits/Exit_*` markers, which you can use for portals to other zones.
- **Edges:** the ground rises gently toward the forest edge. Rim hills plus an invisible ring wall at r = 76 m keep players inside.
- **Spawn zones:** there are 6 (4 at the forest edge for solo hunting, 2 deeper party zones). Each has 3 spawn points behind trees, bushes or rocks, so monsters come out of cover into the clearing.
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
demo/                       Main.tscn, TestPlayer (knight model + player_combat.gd), debug HUD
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
- **Multiplayer:** the layout is fully deterministic from `map_seed`. Everything with collision (trees in the playable area, rocks, logs, terrain) is placed independently of the quality setting. A LOW Android client therefore collides with exactly the same world as a HIGH PC client, and no geometry is sent over the network. Spawning is server-authoritative when a multiplayer peer is active.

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
