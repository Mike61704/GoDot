# Fittings and furniture for Hermes

The [model sheet](../artifacts/fittings.png) and [staged inn](../artifacts/fittings_inn.png) extend [the first pack](FRONTIER_ASSETS.md). These are inventory items. Creative > Fittings, inventory icons, held meshes and pickup meshes are available. Interaction, recipes, crafting costs, collision, light sources and placement belong to later gameplay work. Keep the models silent until there is a real gameplay event.

## Registry

| Item IDs in order | Models in the same order | Placement notes for future work |
| --- | --- | --- |
| 508–511 | Oak Stairs, Stone Stairs, Oak Slab, Stone Slab | Local +Z is the low step. Two half-height treads or one half-height slab. |
| 512–515 | Oak Fence, Garden Gate, Oak Ladder, Trapdoor | Fence spans X. Gate rotates about its left jamb. Ladder is one block high. Hatch pivots at the rear edge and extends toward +Z. |
| 516–519 | Wool Bed, Highback Chair, Trestle Table, Oak Bench | Bed runs two cells along Z with pillow at -Z. Table and bench run across two cells along X. |
| 520–523 | Bookshelf, Oak Barrel, Shipping Crate, Wall Shelf | Bookshelf is two cells tall. Face the shelf outward and check support behind it. |
| 524–527 | Brass Lantern, Beeswax Candles, Stag Banner, Woven Rug | Lantern and flame surfaces have static emission. Banner faces +Z. Rug runs two cells along Z. |
| 528–531 | Flower Pot, Pewter Tankard, Iron Brazier, Alchemy Stand | Use a support check for tabletop props. Preview point lights exist only in the staged inn. |

Use the GLBs under assets/models directly at authored scale. The file stem matches the snake_case display name. The GLB pivot is at the base center unless a hinge is specified. The hand and drop code recenters the visual mesh for display. Never write IDs 508–531 into byte-sized voxel data.

## First implementation for local models

Start with an oak slab and a stair. Verify occupied space, player traversal, correct face targeting, rotation, save and reload, then break and collect one item. Keep materials obtainable in Survival. Reuse the oak material sounds once they exist. For furniture, verify multi-cell removal from both ends yields only one item. Keep the Creative category under 28 entries until pagination exists.

## Rebuild

Run python tools/fittings.py with NumPy. It owns these 24 initial item definitions and uses the shared frontier_models GLB writer. Existing JSON is checked and preserved. Import with Godot 4.7.2, then intentionally rebake icons with --windowed --script res://tests/fittings_review.gd -- --icons and import again. Check the blocks, tools and ui routes with --visual. Inspect the shelf, cushions and crate joints in the inn, then verify each catalog entry can be selected at the smallest window size.
