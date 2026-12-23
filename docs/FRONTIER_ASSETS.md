# Frontier asset handoff for Hermes

This pack supplies art and IDs. Keep recipes in the crafting branch until the features are integrated. Use the item registry and Blocks.Id symbols when writing code. Do not renumber existing saves. The [model sheet](../artifacts/frontier.png) shows every new model and material. The [house](../artifacts/frontier_house.png) is a staged renderer test.

## Ready for block recipes

All seven new cubes can be granted through Creative > Building, placed and mined through the standard voxel path. They drop themselves. Use player actions to confirm each proposed ingredient is available before enabling a recipe.

| ID | Registry name | Purpose |
| --- | --- | --- |
| 6 | log | Existing tree trunk |
| 15 | planks | Existing boards |
| 16 | cobblestone | Existing rubble masonry. Give players a path from mined stone (3) to this output. |
| 17 | glass | Existing opaque glass cube. The leaded window is a separate item. |
| 18–20 | brick, stone_bricks, sandstone | Existing masonry |
| 21 | gravel | Existing loose aggregate. Decide a crushing input and check for material multiplication loops. |
| 30 | log_wall | Stacked horizontal logs for cabin walls |
| 31 | hewn_oak | Vertical beam with end grain |
| 32 | timber_frame | Diagonal oak brace and pale infill |
| 33 | limewash | Pale plaster infill |
| 34 | thatch | Bound straw courses. A straw source is still needed. |
| 35 | oak_shingles | Staggered wooden roof courses |
| 36 | ashlar | Dressed limestone masonry |

First integration proof: gather wood and stone from a clean Survival inventory. Produce planks, stacked wall, beam, cobblestone, gravel and ashlar. Build across a chunk edge, save, reload, break the pieces and verify exact totals. Do not introduce a second inventory or modify block drops just to satisfy the recipe test.

## Inventory models

All models have matching 64 px icons, held meshes and rotating pickup meshes. Item IDs are separate from voxel bytes. Never write the following numbers into a region cell.

| IDs | Contents and status |
| --- | --- |
| 250–253, 254–257, 258–261, 262–265 | Existing leather, iron, gold and diamond sets. Each runs helmet, chestplate, leggings, boots. These are display models. Equipping, stats, durability and rigging are separate tasks. |
| 302, 303 | Existing iron and gold ingots |
| 309, 310 | New copper and steel ingots. Design their sources before enabling Survival production. |
| 500, 501 | Oak and iron doors, one by two blocks. Left jamb pivot. |
| 502, 503 | Leaded window and oak shutter, one by one. Left jamb pivot. |
| 504–507 | Crafting table, charcoal furnace, smithing anvil, oak chest. Base centered on the ground. |

Items 500–507 live in Creative > Building. World placement, rotation, collisions, hinge animation, station logic and save records are pending. Use the existing GLBs in assets/models with +Y up and +Z front. Preserve the origin for placement. The hand and pickup use centered scaled copies only. Test both occupied door cells, reload, removal and one refund before enabling door recipes. Ensure stations release contents once. The furnace ember color is static art. Connect ignition state and the existing audio plan when adding gameplay. No sound is required for a passive new material.

## Rebuild and validate

- The new sources are original procedural geometry and textures. Rebuild from the root using Python with NumPy and Pillow. Run python tools/frontier_tiles.py, then python tools/bake_atlas.py with GODOT set to the pinned console executable. The atlas is 8160 pixels wide. Move to a second row or array before adding more columns beyond the 8192 target.
- Run python tools/frontier_models.py and import in Godot. For an intentional icon rebake run Godot windowed with --script res://tests/frontier_review.gd -- --icons and reimport. This replaces 28 icon PNGs.
- Stage the targeted assets, import metadata, registry and tests. Run python tools/verify.py blocks tools mining ui --visual. Inspect the cabin, sheet and block views. Before merging with crafting, rerun both sets of tests including the crafting route. Check that both branches' changes to scripts/hud.gd and tools/verify.py survive.
