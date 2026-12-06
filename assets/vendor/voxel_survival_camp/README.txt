# Voxel Survival Camp - 145 Tools, Resources, Base Building, Farming & Loot Props

**Chop, mine, craft, build, survive.** 145 chunky, game-ready voxel props for survival, crafting and
sandbox games: from the first log you chop and the stone axe you knap, through iron and steel tool
tiers, farms, wells and cooking fires, up to stone and metal bases, watchtowers, rafts, armour and
loot crates. Flat-shaded, one shared palette, and they read clearly even at icon size.

![hero](preview/hero.jpg)

## What's inside

| Group | Models |
|---|---|
| Resources & materials (24) | log, log pile, planks, sticks, rock, iron / copper / gold / coal ore, coal, iron / copper / gold / steel ingot, stone bricks, clay bricks, fiber bundle, hide on a stretching rack, cloth rolls, berry bush, pine tree, chopped stump (axe in it), raw meat, raw fish |
| Tools - stone / iron / steel tiers (20) | axe (3 tiers), pickaxe (3 tiers), shovel (iron, steel), stone hammer, claw hammer, sledgehammer, stone knife, iron knife, sickle, hoe, saw, spear, bow, torch, fishing rod |
| Crafting (6) | workbench, furnace, anvil on stump, campfire (unlit / lit), cooking pot on tripod |
| Food & cooking (11) | cooked meat, grilled fish, bread, stew bowl, mushrooms, tin can, canteen, roasting spit, drying rack, clay oven, frying pan |
| Farming (9) | 2 x 2 m farm plot: tilled, sprouts, wheat, carrots, pumpkins; scarecrow, seed sack, hay bale, watering can |
| Water (5) | rain collector, stone well, water jug, 3-tier water filter, log water trough |
| Shelter (8) | A-frame tent, lean-to, log wall, log wall + window, log wall + doorway, door, palisade, bedroll |
| Building tiers (12) | wood floor, wood roof slope, wood stairs; stone wall / window / doorway, stone floor; metal wall / window / doorway, metal floor, metal door |
| Base defences (7) | palisade gate, spike barricade, watchtower, wood fence, fence gate, stone gatehouse with portcullis, sandbag wall |
| Furniture (9) | bed, table, stool, chair, bench, shelf, hammock, brazier, weapon rack |
| Vehicles (4) | log raft with sail, hand cart, canoe, wheelbarrow |
| Weapons (6) | spiked club, iron sword, steel sword, crossbow, slingshot, quiver |
| Armour (8) | leather and iron helmet / chest piece / boots, wooden round shield, iron heater shield |
| Storage & loot (9) | chest, crate, barrel, backpack, loot crates (common / rare / legendary, open with treasure), supply drop with parachute, loot sack |
| Traps & misc (7) | jaw trap, spike trap, box trap, lantern, rope coil, bucket, signpost |

**Free tier (26, CC0):** log, planks, rock, iron ore, iron ingot, berry bush, axe, pickaxe,
torch, workbench, lit campfire, tent, log wall, chest, lantern, stone axe, stone pickaxe,
cooked meat, wheat plot, rain collector, stone wall, bed, raft, iron sword, iron helmet,
common loot crate.
**Full pack (145):** everything above.

![contact sheet 1](preview/sheet.jpg)
![contact sheet 2](preview/sheet2.jpg)
![contact sheet 3](preview/sheet3.jpg)

## Specs

- Scale: 1 voxel = 0.1 m. Props sit on the ground plane (y = 0), pivot at bottom centre,
  front faces +Z.
- Modular building kit in three tiers (log, stone, metal): walls are exactly 4 m x 3 m x 0.2 m
  (40 x 30 x 2 voxels) with matching window and doorway openings; floors and roof slopes are
  4 m x 4 m; stairs climb one 3 m storey. Everything snaps on a 1 m grid and the 12 x 22 doors
  fit every doorway. Farm plots are 2 m x 2 m.
- Tool tiers share one silhouette per tool so upgrades read instantly: knapped stone with rope
  lashing, iron, and blue-grey steel with leather grips and brass fittings.
- Fire, embers, candles and lantern glass are flagged emissive (see `EMISSIVE` in `builders.py`).
- One 63-colour palette (`palette.json`) shared with the other Voxel packs, so kits mix freely.
- Greedy-meshed, no hidden faces; tri counts per model are in `manifest.json`.

## Formats

`.vox` (MagicaVoxel source), `.glb` (Godot, Blender, web, Roblox), `.fbx` (Unity, Unreal,
Roblox), `.obj` + `.mtl`, plus a `palette.png` texture atlas.

## Licence

- Free tier: **CC0 1.0** - use for anything, no credit needed (credit is appreciated).
- Full pack: standard paid licence - use in unlimited commercial and non-commercial games and
  projects; do not resell or redistribute the assets themselves.

## Tags

voxel, survival, crafting, resources, tools, campfire, base-building, farming, cooking, weapons,
armor, loot, vehicles, low-poly, sandbox, roblox, magicavoxel, game-ready, cc0

---------------------------------------------------------------
This download: FREE tier, 116 models, version 1.0.0
Licence: CC0 1.0 (public domain, no credit needed)

Formats
  GLB/  glTF binary, palette texture embedded (Godot, Blender, Roblox, web)
  FBX/  FBX 7.4 binary, palette texture embedded + FBX/palette.png (Unity, Unreal, Roblox)
  OBJ/  OBJ + MTL, uses OBJ/palette.png
  VOX/  MagicaVoxel source files
  Textures/palette.png  128x128 palette atlas shared by every model (use point filtering)

Scale and orientation
  1 voxel = 0.1 m (small items may use voxel_size_m in manifest.json), Y up (Z up in .vox), front faces +Z,
  pivot at the bottom centre. One material per model; no vertex colours.

Models
  log                                 186 tris  22x10x8 voxels
  log_pile                            924 tris  27x20x26 voxels
  planks                              288 tris  26x11x10 voxels
  rock                                294 tris  20x10x20 voxels
  ore_iron                            706 tris  24x10x25 voxels
  ore_copper                          580 tris  20x10x26 voxels
  ore_gold                            496 tris  20x10x21 voxels
  ingot_iron                           52 tris  10x3x5 voxels
  ingot_copper                         52 tris  10x3x5 voxels
  ingot_gold                           52 tris  10x3x5 voxels
  fiber_bundle                        844 tris  22x8x8 voxels
  berry_bush                         1592 tris  20x15x18 voxels
  meat_raw                            520 tris  20x9x10 voxels
  fish_raw                            406 tris  21x6x13 voxels
  axe                                 176 tris  14x22x4 voxels
  pickaxe                             244 tris  22x24x4 voxels
  shovel                              132 tris  8x29x2 voxels
  hammer                              208 tris  10x19x8 voxels
  spear                               244 tris  8x37x4 voxels
  bow                                 338 tris  15x29x2 voxels
  torch                               304 tris  7x20x6 voxels
  fishing_rod                         282 tris  11x32x4 voxels
  workbench                           422 tris  28x17x17 voxels
  anvil                               364 tris  19x15x12 voxels
  campfire_lit                       1780 tris  25x16x25 voxels
  tent                               2364 tris  36x21x38 voxels
  log_wall                            544 tris  40x30x2 voxels
  log_wall_window                     644 tris  40x30x2 voxels
  log_wall_doorway                    572 tris  40x30x2 voxels
  door                                278 tris  12x22x2 voxels
  bedroll                             296 tris  12x6x24 voxels
  chest                               502 tris  18x14x12 voxels
  crate                               692 tris  14x14x14 voxels
  barrel                              840 tris  14x16x14 voxels
  backpack                            316 tris  15x22x10 voxels
  jaw_trap                            890 tris  30x6x29 voxels
  spike_trap                         1006 tris  20x13x20 voxels
  box_trap                            840 tris  16x15x25 voxels
  lantern                             198 tris  8x18x8 voxels
  signpost                            246 tris  28x26x6 voxels
  axe_stone                           220 tris  12x22x4 voxels
  axe_steel                           232 tris  18x22x4 voxels
  pickaxe_stone                       226 tris  16x23x4 voxels
  pickaxe_steel                       292 tris  24x25x4 voxels
  shovel_steel                        120 tris  8x29x2 voxels
  hammer_claw                         176 tris  16x20x4 voxels
  sledgehammer                        244 tris  16x36x10 voxels
  knife_stone                         178 tris  6x20x2 voxels
  knife_iron                          128 tris  6x19x2 voxels
  sickle                              324 tris  15x26x2 voxels
  hoe                                 136 tris  8x29x6 voxels
  saw                                 214 tris  10x30x2 voxels
  ore_coal                            590 tris  23x12x25 voxels
  coal                                846 tris  18x7x16 voxels
  ingot_steel                          52 tris  10x3x5 voxels
  bricks_stone                        300 tris  20x14x20 voxels
  bricks_clay                         300 tris  20x14x20 voxels
  sticks                              280 tris  26x6x7 voxels
  hide_rack                           794 tris  28x30x8 voxels
  cloth_rolls                         646 tris  23x13x14 voxels
  tree_stump                          788 tris  24x21x19 voxels
  meat_cooked                         662 tris  20x9x10 voxels
  bread                               614 tris  25x8x12 voxels
  mushrooms                           572 tris  15x12x12 voxels
  tin_can                             212 tris  8x13x10 voxels
  canteen                             462 tris  14x20x6 voxels
  frying_pan                          542 tris  25x3x14 voxels
  plot_tilled                         226 tris  20x4x20 voxels
  plot_sprouts                        754 tris  20x5x20 voxels
  plot_wheat                         3658 tris  20x14x20 voxels
  scarecrow                           600 tris  24x35x10 voxels
  seed_sack                           786 tris  15x12x14 voxels
  hay_bale                            390 tris  16x10x12 voxels
  watering_can                        380 tris  20x16x10 voxels
  rain_collector                     2148 tris  26x26x26 voxels
  water_trough                        658 tris  34x8x14 voxels
  wood_floor                          418 tris  40x2x40 voxels
  wood_stairs                         432 tris  20x30x40 voxels
  stone_wall                          708 tris  40x30x2 voxels
  stone_wall_window                   764 tris  40x30x2 voxels
  stone_wall_doorway                  688 tris  40x30x2 voxels
  stone_floor                         230 tris  40x2x40 voxels
  metal_wall                          562 tris  40x30x2 voxels
  metal_wall_window                   810 tris  40x30x2 voxels
  metal_wall_doorway                  464 tris  40x30x2 voxels
  metal_floor                        1024 tris  40x2x40 voxels
  metal_door                           96 tris  12x22x2 voxels
  wood_fence                          216 tris  40x14x4 voxels
  fence_gate                          208 tris  20x14x4 voxels
  sandbag_wall                        876 tris  40x12x10 voxels
  bed                                 252 tris  16x15x28 voxels
  table                               280 tris  26x15x16 voxels
  stool                               212 tris  10x8x10 voxels
  chair                               160 tris  12x24x12 voxels
  bench                               176 tris  28x7x8 voxels
  shelf                               428 tris  20x29x8 voxels
  weapon_rack                         882 tris  36x41x10 voxels
  raft                               1156 tris  35x37x42 voxels
  canoe                               954 tris  12x8x48 voxels
  wheelbarrow                         688 tris  14x13x33 voxels
  club                                488 tris  10x28x9 voxels
  sword_iron                          142 tris  12x32x4 voxels
  sword_steel                         148 tris  12x36x4 voxels
  crossbow                            510 tris  28x5x31 voxels
  slingshot                           310 tris  11x22x3 voxels
  quiver                              474 tris  9x29x8 voxels
  helmet_leather                     1042 tris  16x12x14 voxels
  boots_leather                       200 tris  16x12x13 voxels
  helmet_iron                        1050 tris  16x14x15 voxels
  boots_iron                          260 tris  15x11x12 voxels
  shield_wood                         638 tris  22x21x5 voxels
  shield_iron                         426 tris  20x25x4 voxels
  loot_crate_wood                     178 tris  24x13x15 voxels
  loot_crate_iron                     264 tris  24x13x15 voxels
  loot_crate_gold                     608 tris  24x20x17 voxels
  loot_sack                           914 tris  18x16x16 voxels
