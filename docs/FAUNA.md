# Field & Forest

The ten models are actors with movable rigid parts. They do not consume item IDs. No automatic spawning, pathfinding, collision, behavior, breeding, riding, drops or sound is enabled.

## Godot use

Preload res://scripts/fauna.gd and call create(species) with horse, cow, sheep, pig, deer, wolf, dog, rabbit, chicken or robin. Unknown keys return null. Add the returned Node3D to the scene and place the root at ground level. Forward is +X, up is +Y. Model dimensions use 32 design units per metre. The review sheet normalizes sizes for visibility. The pasture uses actual scale.

Each Body has Neck/Head and Tail children. Mammals have FrontLeft, FrontRight, RearLeft and RearRight with a matching Lower child, for example FrontLeft/FrontLeftLower. Birds have WingLeft, WingRight, LegLeft and LegRight. Use pose(actor, phase, stride, feeding) with phase in radians and weights from zero to one to inspect the joints. pose(actor, 0) resets the rest pose. This sampler is for visual development. It has no root motion, foot locking, terrain adaptation or species-specific gait timing.

## Preview and verification

Run python tools/animals.py with the frontier_models dependencies to rebuild. Reimport in Godot. Run python tools/verify.py fauna blocks --visual. Check fauna.png and fauna_pasture.png. For live pose inspection run Godot with --script res://tests/fauna_review.gd -- --live and press Escape to exit.

## Hermes handoff

Keep behavior and save data on an actor parent so visual variants can change independently. Before enabling spawns, check ground clearance, unloaded chunks, population limits and persistence. Plan sound events with the corresponding behavior.
