# Bestiary

Preload scripts/monsters.gd and call create(kind, world_seed, spawn_id). The factory returns a visual Node3D with feet at the origin and +Z forward. Ghosts hover. Use a persistent spawn ID independent of load order. The same inputs reproduce a profile under this generator version. Persist a versioned profile if save compatibility across future generator changes is needed.

| Kind | Possible gear |
| --- | --- |
| skeleton | Spear, dagger, mace |
| zombie | Bare hands, dagger, axe |
| goblin | Dagger, axe, mace |
| orc | Halberd, hammer, axe |
| bandit | Spear, axe, dagger |
| troll | Hammer, axe, mace |
| dark_knight | Halberd, mace, rune blade |
| necromancer | Ember, frost or grove staff, star wand |
| giant_spider, ghost, slime, dragon | Natural variants with optional spines, halo, crown or crest |

The generator can add a shield to compatible one-handed sets. Item IDs reference the existing gear catalog. These are visual attachments only. No inventory items are consumed or awarded. Profiles vary palettes, size, details and idle timing. Stop the idle process when a controller takes over the joints.

## Hermes handoff

The ruined gate is a staged review. World generation, saves, collision, attacks, AI, sound and loot are separate. Keep hitboxes and navigation on a gameplay parent. Check body scale and clearance before enabling spawns. Gear selection alone grants no combat stats.

## Verification

Run python tools/monsters.py with the same dependencies as tools/animals.py. Import in Godot and run python tools/verify.py monsters townsfolk fauna --visual. Review monsters.png, monsters_variants.png and monsters_ruins.png. The sheets normalize model sizes. The variants sheet selects distinct weapon rolls for comparison. Launch Godot with --script res://tests/monsters_variants.gd -- --live to inspect motion. Escape exits.
