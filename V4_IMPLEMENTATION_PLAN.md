# V4 implementation plan

## Reuse, don't duplicate
- `CharacterClassData` is **extended**: defence, attack, magic power, crit, attack speed, evasion, speeds, role, description, starting skills and starting gear. Four `.tres` files: warrior, rogue, mage, priest.
- `CharacterAttributes` is **extended**: derived magic power/crit/evasion/attack interval, timed **modifiers** (buffs), `set_class()`, `get_combat_stats()`.
- `HealthComponent.take_damage(amount, source, mitigated := false)`: pre-calculated damage skips the V3 defence (V3 behaviour is kept for other callers).
- `characters/player/player_combat.gd` is **replaced** by `characters/combat/combat_manager.gd` (same node name `Combat`, superset API), so there's no second combat system.

## New
```
characters/classes/character_class_manager.gd   registry of the 4 classes + apply_class(player, id)
characters/combat/damage_calculator.gd          physical/magic/heal, defence, crit, miss, variation, level diff
characters/combat/combat_manager.gd             target selection/switching, indicator, range/cooldown, hit-point damage
characters/combat/combat_feedback.gd            pooled damage numbers, hit sparks, combat log signal
characters/skills/skill_data.gd + data/*.tres   12 skills (3 per class)
characters/skills/skill_manager.gd              validation, MP, cooldowns, cast time (cancelled by moving), effects
characters/skills/skill_projectile.gd           pooled-light projectile visual; damage on arrival
characters/save/save_manager.gd                 user://ko_forest_save.cfg (class + attributes)
ui/class_select/ClassSelect.tscn + class_select.gd
tests/v4_test_runner.gd
```

## Updated
- `gameplay/monster_stats.gd` + `stats/*.tres`: defence, evasion, crit.
- `gameplay/base_monster.gd`: combat stats, statuses (slow/burn/stun), hit flinch, kill credit **once**.
- `gameplay/monster_ai.gd`: hits go through DamageCalculator; stunned monsters don't attack.
- `ui/hud/character_hud.gd`: hotbar with cooldown sweep, combat log, notifications, class shown in the status panel with a "Change class" button.
- `ui/touch/*`: three skill buttons around ATK with cooldown overlays.
- `demo/main.gd`: class select on first start, save/load, quality on F7–F9.

## Tests
The V3 suite must stay green. A new V4 suite covers every Phase 11 item.
