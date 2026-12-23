# Townsfolk

Twelve visual roles are available through scripts/townsfolk.gd. Use villager, farmer, blacksmith, merchant, guard, hunter, innkeeper, knight, healer, witch, sorcerer or bard. These are articulated actors, outside the item registry.

## Identity

Call create(role, world_seed, resident_id) on the preloaded script. Give each resident a stable world-wide integer ID independent of spawn order. Reusing the seed and ID recreates the same traits under this generator version. Changing profession preserves the resident's underlying traits. Role-specific uniforms and tools stay recognizable. The profile includes height, hair, colors, accessories and a timed idle gesture. The local RNG leaves world generation untouched.

Use the factory, as the raw GLBs contain all hair and accessory options. The origin is at the feet, +Z forward, Y up. The model uses 32 design units per metre. Stop the idle process with set_process(false) when a gameplay animation needs the same joints.

## Hermes handoff

The market is a staged review. Town spawning, saves, navigation, dialogue, economic behavior and daily schedules remain separate. Persist the ID, world seed and role. Store a versioned profile before changing the generator or engine if old appearances need to survive those changes. Idle gestures do not define job schedules or personality logic.

## Checks

Run python tools/townsfolk.py using the animal generator dependencies, then import with Godot. Run python tools/verify.py townsfolk fauna --visual and review townsfolk.png, townsfolk_variants.png and townsfolk_market.png. For live gestures launch Godot with --script res://tests/townsfolk_variants.gd -- --live and press Escape to exit.
