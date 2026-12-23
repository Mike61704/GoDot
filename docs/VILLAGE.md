# Village & Market

Creative → Village contains 24 static mesh items with held views, pickups and 64 px inventory icons. The square is an art review scene. World placement, generated villages, recipes, NPC behavior, motion, lighting effects, sound and functional stations remain separate work.

| IDs in order | Models |
| --- | --- |
| 610–615 | Market Stall, Dyers Stall, Fruit Display, Cloth Display, Merchant Scales, Coin Chest |
| 616–621 | Village Well, Street Lamp, Road Sign, Notice Board, Stone Fountain, Footbridge |
| 622–627 | Covered Wagon, Stable Bay, Hitching Post, Horse Trough, Hay Rack, Saddle Stand |
| 628–633 | Smithy Hearth, Quench Tub, Hammer Rack, Windmill, Millhouse, Mill Sluice |

## Hermes handoff

Use 32 design units per metre, +Y up and +Z facing the customer. Keep the original IDs and mesh pivots. The stalls have a counter at 29/32 m. Place display trays on the counter separately. The bridge spans three metres along X. See tests/village_square.gd for an assembly using existing waterwheel 537, handcart 538 and anvil 506. The wheel origin is its axle. The windmill sails are part of the static mesh and will need separation before rotation.

Start recipe work with the sign, hitching post and trough. Check recipe collisions, full inventory and persistence. When enabling structures, test rotated footprints, chunk boundaries and clearance around doors and paths. Plan sound cues when enabling interactions.

## Rebuild

Run python tools/village.py using the trades.py dependencies. Existing item records are preserved. Import in Godot, run tests/village_review.gd with -- --icons, then reimport. Run python tools/verify.py blocks tools ui --visual and inspect village.png and village_square.png.
