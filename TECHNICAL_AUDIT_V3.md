# Technical audit V3

## Architecture
```
Player (PlayerCharacter, CharacterBody3D, layer 2, group "player")
├─ Model       CreatureModel (knight_base mesh, 1 draw call) + Sockets/{Head,Body,Back,ShoulderR/RightHand,ShoulderL/LeftHand}
├─ Health      HealthComponent  ← monster AI damages this (V2 contract kept)
├─ Attributes  CharacterAttributes (+ CharacterClassData)  → pushes max HP/regen/defense into Health
├─ Equipment   EquipmentManager → items on sockets, emits equipment_changed → Attributes.recalculate()
├─ Animator    CharacterAnimator (state machine) → drives Model
├─ Combat      player_combat.gd (targeting, auto-attack, EXP forwarding)
└─ CameraRig   player_camera.gd (top_level smooth follow) / SpringArm3D / Camera3D
UI: CharacterHUD (CanvasLayer 5), TouchControls (CanvasLayer 6), DebugHUD
```
- **Input order:** the GUI and touch controls take their events first, through `_input` and the input-handled flag. After that, `_unhandled_input` reaches the CameraRig, then Combat (which consumes clicks on monsters), then the player root (click-to-move).
- **Damage formula:** `dealt = amount × 100 / (100 + defense)`, minimum 1.
- **EXP curve:** `100 × level^1.6`.

## Performance notes
- **Player draw calls:** 1 for the body, plus 1 per equipped item (5). The equipment drops its shadows on LOW.
- **Monsters:** still 1 mesh each. No shadows on LOW, and the animation uniforms update every 4th frame beyond 35 m.
- **Collision:**
  - The player is a single capsule.
  - Monsters and players don't collide with each other (masks), which is cheap and MMO-style.
  - Equipment has no collision.
- **Foliage:** `discard` is only used in the MED/HIGH foliage shader variant.
- **Measured** (Compatibility renderer, Xvfb + Mesa CPU rendering, LOW, clearing view): about **99–110 draw calls** and about **156k primitives**. FPS on CPU rendering means nothing; check FPS on a real device with the debug overlay.

## Asset status
- **No character art exists.** The knight body and all 12 items are procedural **placeholders**, and so are all animations (GPU limb rotation plus pose offsets).
- **Upgrade path:**
  - Set `EquipmentItem.scene` or `.mesh` to an imported GLB for real gear.
  - Replace `CreatureModel` / `CharacterAnimator` with a skinned model and an `AnimationTree` that keeps the same methods: `play_attack`, `play_hit`, `play_death`, `revive` / `reset_pose`, `get_socket`.

## Known limitations
- **Not tested in this environment:**
  - Rendering with the **Mobile** (Vulkan) and **Forward+** renderers, because there's no Vulkan driver here. Visuals were checked with the Compatibility renderer only.
  - A real Android device. Touch was tested with simulated touch events in the engine.
- **Jump** has no dedicated animation.
- **Equipment** comes from the item catalogue via the status panel. There are no inventory, loot or item drops yet.
- **Saving:** stats aren't saved to disk. `to_dict` / `from_dict` exist but nothing writes a save file.
- **No multiplayer replication.**
- **`demo/TestPlayer.tscn`** (V2) is kept for reference but no longer used by `Main.tscn`.
