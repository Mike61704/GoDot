# Castle & Keep

Creative → Castle contains 24 visual items. Each supports inventory, hand and pickup display. The keep is a staged art review using tests/castle_keep.gd. It does not spawn in generated worlds. Placement, collision, recipes, gate motion and sound remain separate work.

| IDs in order | Contents |
| --- | --- |
| 586–591 | Curtain Wall, Arrow Slit, Battlement, Wall Coping, Stone Corbel, Buttress |
| 592–597 | Gate Arch, Portcullis, Drawbridge, Keep Doors, Arched Window, Rose Window |
| 598–603 | Slate Roof, Tile Roof, Slate Ridge, Timber Gable, Tower Spire, Chimney |
| 604–609 | Castle Steps, Vault Stair, Round Pillar, Square Pier, Carved Frieze, Lion Crest |

## Placement reference for Hermes

Use 32 design units per metre, +Y up, +Z front. Use the authored pivot, without the inventory scale. Curtain walls repeat every metre. Gate Arch spans three metres with a 2.25 m opening. Portcullis and Keep Doors are alternative inserts at the arch origin. The bridge extends along Z with its pivot halfway along its three metre length. For a hinge, offset the bridge centre 1.5 m forward of the pivot and lower the mesh by 0.25 m to put its deck at floor level.

Roof panels rise one metre per metre along X. Rotate 180 degrees on Y for the opposite slope. Fit the ridge parallel to Z. Spires cover a three by three tower. Both stair flights rise one metre over a two metre run toward negative X. Allow space for projecting trim.

Keep IDs stable. Start recipes with masonry and verify recipe collisions and save round trips. Before enabling placement, test rotated footprints, blocked cells, chunk boundaries, removal and reload. Add audio cues alongside the actual interactions.

## Rebuild and inspect

Run python tools/castle.py with the dependencies used by tools/adventuring.py. Existing item records are preserved. Import in Godot, run tests/castle_review.gd with -- --icons and reimport. Run python tools/verify.py blocks tools ui --visual and inspect castle.png and castle_keep.png in the report folder.
