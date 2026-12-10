# Changelog

## V2.0 (2026-12-11)

Built on V1: the terrain, the movement/camera controller, the quality presets and the HUD are kept, and the scene structure is unchanged. One node (`Props`) is new.

### Graphics
- **Trees:** canopies are now layered with a dark inner core, and trunks have root flares and more branches. Pines have drooping double layers. There is a new **birch** tree type (2 variants). Every tree type has **3 LODs**.
- **Ground:** the terrain uses a generated tileable **detail texture** for colour blotches, pebbles on trails, leaf litter and grain. It is sampled at 2 scales to hide tiling, and trail edges are darker.
- **Surface detail:** bark, stone and cut wood get triplanar texture detail, and leaves get painterly patches. All of this comes from one shared texture and is turned off on LOW.
- **Ambient occlusion:** canopy shade is baked into the ground and the grass, so areas under trees are darker.
- **Grass:** dry golden patches, dry trail edges, darker grass under trees, wider blade variety and two flower styles. There are no extra draw calls.
- **Rocks:** 4 shapes (boulder, angular with layered terraces, standing stone, flat slab) with faceted moss caps and crevice shading.
- **Vegetation:** saplings, fuller bushes and ferns.
- **Lighting:** sun, fog, height fog and aerial perspective are tuned. HIGH has soft sun shadows, and ambient light is balanced against the baked AO.

### World
- **Ring trail** at r ≈ 48 m connecting all four radial trails and the spawn camps.
- **Spur trails** to two new points of interest:
  - **Old Shrine ruins**: pillars, walls, a fallen column and an altar, all with collision.
  - **Hunter Camp**: a campfire with fire particles and a flickering light on MED/HIGH, a tent, benches, crates and a barrel.
- **Signposts** at the 4 junctions and the 2 spur trails.
- **28 tree stumps** with collision.
- Monster zones: **6 → 8**. The new ones are Silan Thicket and Lycan Grove in the outer ring. Rock formations were moved off the new trail.

### Gameplay (offline / server-side)
- `HealthComponent` for players and monsters.
- `MonsterStats` resources for 8 types, mapped in `MonsterDatabase`.
- `MonsterAI` state machine: Idle → Patrol → Alert → Chase → Attack → Return. Detection uses radius + field of view + line of sight. Passive monsters fight back when hit, and pack mates assist. The leash makes a monster return and heal to full.
- `BaseMonster` with a procedural model for each body type (quadruped, biped, worm, flyer). Each monster is 1 mesh animated on the GPU, so 1 draw call.
- Player:
  - New armoured **knight model** (same 1-mesh GPU animation: walking, sword slash, cape sway). The controller is unchanged apart from a 4-function API.
  - `player_combat.gd`: click or tap a monster to target it, Tab targets the nearest, auto-attack. EXP and HP show on the HUD, and you respawn on death.

### Performance
- **Render scale:** LOW 0.75, MED 0.9, HIGH 1.0.
- Terrain shadow casting is off on LOW/MED.
- Texture detail is off on LOW.
- 3 tree LODs, with shadows from LOD0/1 only.
- Monster labels are distance-culled.
- Textures are imported VRAM-compressed with mipmaps.

### Not implemented (deliberately)
- Network replication: there are no MultiplayerSynchronizer/Spawner nodes. The AI only checks that it runs on the server.
- Skills, items, loot, a real EXP curve, and player-vs-player damage rules.
