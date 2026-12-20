# Living realms playtest

Use a fresh world with seed 1337. The save root is user://saves/living_v1. Landscape preview saves remain in their previous folder.

* F3 shows coordinates. Walk toward X 128, Z 128. Look for the keep, irrigated plots and the timber crossing to the east.
* Stand near a resident to see their offer. Press F to trade with the closest resident. Three trades reduce that resident's price. The healer restores health. The guard patrols the road and pursues night enemies. Watch the others at work in the morning, in the square in the afternoon and heading home at night.
* Cross the bridge going east. At X 167, Z 128 descend into the crypt. Avoid the gravel plate. Aim at the warden and hold left mouse to attack. A sword or axe hits harder. Press F near the chest after the fight. Reopen the world and verify the treasure stays claimed.
* Try survival at dusk outside town. Night enemies disappear in daylight. A defeat returns you to the position where this session began. Creative mode prevents damage.
* Explore different climates for pines, stone outcrops, high snow, static spring cascades, animal groups, ruins and other towns.

## Scope

Sites use seeded templates. Roads connect plots within a site. Farms are decorative. Snow is a surface treatment on stone. Actors use local steps and avoidance, can overlap or get stuck, and reset their positions when unloaded. Trust, health, trap state, defeated wardens, treasure and the day of ordinary kills are stored in living.json per seed. Inventory uses the existing player save. There is no quest dialogue, production economy, intercity pathfinding or tameable livestock yet.

Run python tools/verify.py all --visual on the staged snapshot. The realms route covers generation, trade, damage, treasure, reload, real scene boot and a rendered contact sheet.

## Furnished villages

Return to the settlement in a living_v1 save. Approach a cottage and use Interact (F by default) to swing the door. Residents open doors on their way home and sleep in assigned beds after 18:43. The guard sleeps in the morning and patrols overnight. Schedules run near the player. The smithy, well and generated furnishings are scenery. The window lattice follows the underlying glass block.

Right-click a clear, flat floor to place an oak chest, wool bed, highback chair, trestle table, oak bench, bookshelf, oak barrel, brass lantern, beeswax candles, woven rug or flower pot. The piece faces you. Aim at your own piece and use Interact to collect it before mining its support. Furniture placement is persisted per world. Storage and player sleeping are not implemented.
