# Mill, farm and kitchen assets

For Hermes and the crafting team. This pack follows [Fittings](FITTINGS.md). Inspect the [catalog](../artifacts/trades.png), [crop stages](../artifacts/trades_crops.png) and [staged mill](../artifacts/trades_mill.png) in Godot. All inventory pieces have icons and hand and pickup meshes. They do not add new placement, machine operation, growing, harvesting, eating, NPC or recipe behavior.

## Inventory IDs

| Range | Entries in ID order |
| --- | --- |
| 532–537 | Forge Bellows, Grindstone, Spinning Wheel, Floor Loom, Millstones, Waterwheel |
| 538–543 | Handcart, Hay Bale, Grain Sack, Flour, Wheat Sheaf, Wheat Seeds |
| 544–549 | Flax Bundle, Wool Fleece, Yarn Spool, Linen Bolt, Cauldron, Bread Oven |
| 550–555 | Butter Churn, Stone Mortar, Rolling Pin, Chopping Board, Sickle, Hay Fork |
| 556–561 | Carrot, Cheese Wheel, Apple Pie, Butter, Vegetable Stew, Honey Jar |

Find 532–555 in Creative > Trades and 556–561 in Food. Use the existing bread item 351. Keep the display_mesh property when adding gameplay properties. Sickle and fork are display items until tool metadata and grip testing are added. Food has no assigned hunger effect. Inventory IDs cannot be stored in individual voxel bytes. Use the existing inventory and persistent world systems. Preserve ID assignments and add new IDs after the current catalog.

## Crop and station integration

Load res://assets/models/crop_<kind>_<stage>.glb where kind is wheat, flax or carrot and stage is 0 through 3. Each mesh covers one planted cell. Keep the origin centered on the soil surface, +Y up. Use the same transform as growth advances. Store kind, growth state and timing once per cultivated cell. Keep stage meshes out of the inventory. Wheat ripens to gold, flax buds open blue and carrot shoulders emerge at ground level. Use batching for fields and test frame cost before populating farms.

Start with one wheat plot. Prove that planting consumes exactly one seed, interrupted or refused planting spends nothing, unloaded crops resume correctly and a mature harvest cannot pay twice. Decide how a player acquires their first seeds. Prove the full sequence from sheaf through milling to baking before expanding the ingredients. Distinguish grain sacks from seed stock and prevent conversion loops. Wool comes from animals and linen from flax. Define sources for milk and honey before enabling their recipes.

World-facing models use +Z front and 32 design units per metre. The waterwheel is roughly four metres across and rotates around its local Z axle through the origin. Other stations and the cart are static single meshes. Separate their moving parts before animating. Plan spatial grinding, bellows and cart sounds on confirmed work events, with wheel loops only while turning. No audio runs during asset previews.

## Rebuild and check

Run python tools/trades.py with NumPy and import the project. Use the pinned Godot engine with --windowed --script res://tests/trades_review.gd -- --icons to deliberately rebake the 30 icons, then reimport. Run python tools/verify.py blocks tools ui --visual. Check all three image sheets, crop heights, Creative selection at three sizes, and hand and pickup meshes. Rerun the crafting checks when combining with the crafting branch.
