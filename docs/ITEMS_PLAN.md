# GoDot Item System — Architecture & Build-Out Plan (M13l+)

Authoritative spec for building out the item inventory. Workers: follow the
**Per-Item Recipe** exactly. I (Mike's agent) am judge-and-jury overnight; every
completed card gets reviewed against this doc before it counts as done.

Reference game for look/feel/behavior: **Minecraft** (Mike 11-24: "reference
minecraft for the tools and swing actions and the like").

---

## 1. Architecture (already built & proven headless — do NOT re-architect)

Two integer id spaces share the inventory (which stores plain ints):

- **Blocks (voxels):** ids `1 .. Blocks.COUNT-1`. Render as cubes, live in the
  region voxel array, have an **atlas tile** (`textures_atlas.gd:_TILES`). Auto-
  registered as items with `category="block"`, icon = atlas tile.
- **Items (non-voxel):** ids `Items.ITEM_BASE (100) ..`. Authored as
  `res://items/<name>.json` + an icon PNG. **No atlas tile, no voxel.**

`scripts/items.gd` is the registry. It loads every `res://items/*.json` at boot
and auto-registers blocks. Public API (all static):
`exists / is_block / is_item / item_name / category / stack_size / props / prop /
model / icon`.

Generic renderers (already wired):
- `hud.gd:_tile_tex(id)` — block ids → atlas tile; item ids → `Items.icon(id)`.
- `arm_view.gd:set_held_item(id)` — torch keeps its dedicated rig; any item whose
  json has a `model` box-list is built on the generic `_held` rig (fist-parented,
  counter-rotated upright, swings with the arm). Tools/weapons get a real swing
  arc (rotate about camera-right through the swing), not just the arm punch.

**Key property:** adding a non-block item touches ONLY new files
(`items/x.json` + `assets/icons/x.png`). It never edits shared code, so parallel
workers don't collide. Keep it that way.

---

## 2. The atlas / re-pin rule (READ THIS BEFORE ADDING A BLOCK)

`textures_atlas.gd: W = Blocks.COUNT * 16`, and every tile's UV is normalized by
`W`. **Adding a voxel block grows W and shifts every tile's sampling → the
`capture_canopy` pixel pin moves → must be re-blessed.** Non-block items do NOT
touch the atlas, so they never move any pin.

Therefore:
- **Non-block items (tools/weapons/armor/materials/food/misc):** free, parallel,
  no re-pin. This is the bulk of the build-out.
- **New voxel blocks (planks, glass, cobblestone, chest, furnace...):** batch them
  into ONE card, add all tiles at once, then re-bless `capture_canopy` ONCE
  (run the capture, copy the printed sha into `PIN_SHA`, note why). Do not add
  blocks one-per-card or you re-pin a dozen times.

---

## 3. Per-Item Recipe (the worker contract)

To add a non-block item `foo`:

1. **Icon** — author `assets/icons/foo.png`, 16x16 RGBA, transparent background,
   crisp pixel-art, NEAREST-friendly. Minecraft-style silhouette. (Use the stdlib
   zlib/struct PNG writer like the existing icons; deterministic.)
2. **Data** — write `res://items/foo.json`:
   ```json
   {
     "id": 150,
     "name": "Stone Pickaxe",
     "category": "tool",
     "icon": "res://assets/icons/stone_pickaxe.png",
     "stack": 1,
     "props": { "tool": { "speed": 4.0, "durability": 131, "target": "pickaxe" } },
     "model": [
       { "pos":[0,0.11,0], "size":[0.035,0.26,0.035], "tex":"wood", "rot":[0,0,12] },
       { "pos":[0,0.245,0], "size":[0.20,0.05,0.05], "color":[0.55,0.55,0.58] },
       { "pos":[-0.095,0.212,0], "size":[0.075,0.045,0.045], "color":[0.55,0.55,0.58], "rot":[0,0,42] },
       { "pos":[0.095,0.212,0], "size":[0.075,0.045,0.045], "color":[0.55,0.55,0.58], "rot":[0,0,-42] }
     ]
   }
   ```
   - `category`: `material | tool | weapon | armor | food | misc | placeable`
   - `stack`: 64 for materials/food, 1 for tools/weapons/armor.
   - `props` by category:
     - tool:   `{"tool":{"speed":float,"durability":int,"target":"pickaxe|axe|shovel|hoe"}}`
     - weapon: `{"weapon":{"damage":float,"durability":int}}`
     - armor:  `{"armor":{"points":int,"slot":"head|chest|legs|feet","durability":int}}`
     - food:   `{"food":{"hunger":int}}`
     - placeable entity: `{"place":{"entity":"torch"}}`
   - `model`: list of held-view boxes. Each box: `pos`[x,y,z], `size`[x,y,z],
     and EITHER `tex` (a named texture: "wood","flame") OR `color`[r,g,b] 0..1.
     Optional `rot`[dx,dy,dz] euler degrees (for angled prongs / diagonal poses).
     Build the model so it reads correctly when held UPRIGHT (+Y up, facing the
     camera). Tools: handle down, working-end up, at a slight tilt.
3. **Verify** — run `godot --headless --path . --script tests/items_probe.gd`
   (extend it to assert your item's name/category/icon/model), then the full
   battery `artifacts/m11g_battery.ps1`. Non-block items must leave ALL masters
   byte-identical (they don't touch worldgen/atlas). If a master moves, you did
   something wrong.
4. **Visual** — the held model + icon must actually look like the item (Mike's
   bar: "get them looking and functioning good"). A pickaxe must read as a
   pickaxe, not a T/sign. Reference the Minecraft sprite.

---

## 4. Comprehensive item list (Minecraft-referenced)

Proven examples already in: `stick` (100, material), `wooden_pickaxe` (101, tool).

### Tools (150-199)
| id | name | tier | speed | target |
|----|------|------|-------|--------|
| 101 | Wooden Pickaxe | wood | 2.0 | pickaxe (DONE) |
| 150 | Stone Pickaxe | stone | 4.0 | pickaxe |
| 151 | Iron Pickaxe | iron | 6.0 | pickaxe |
| 152 | Golden Pickaxe | gold | 12.0 | pickaxe |
| 153 | Diamond Pickaxe | diamond | 8.0 | pickaxe |
| 154 | Wooden Axe | wood | 3.0 | axe |
| 155 | Stone Axe | stone | 5.0 | axe |
| 156 | Iron Axe | iron | 7.0 | axe |
| 157 | Diamond Axe | diamond | 9.0 | axe |
| 158 | Wooden Shovel | wood | 2.5 | shovel |
| 159 | Stone Shovel | stone | 4.5 | shovel |
| 160 | Iron Shovel | iron | 6.5 | shovel |
| 161 | Diamond Shovel | diamond | 8.5 | shovel |
| 162 | Wooden Hoe | wood | - | hoe |
| 163 | Stone Hoe | stone | - | hoe |
| 164 | Iron Hoe | iron | - | hoe |
| 165 | Diamond Hoe | diamond | - | hoe |
| 166 | Shears | - | - | shear |

### Weapons (200-249)
| id | name | tier | damage |
|----|------|------|--------|
| 200 | Wooden Sword | wood | 4 |
| 201 | Stone Sword | stone | 5 |
| 202 | Iron Sword | iron | 6 |
| 203 | Golden Sword | gold | 4 |
| 204 | Diamond Sword | diamond | 7 |
| 205 | Bow | - | (ranged) |
| 206 | Arrow | - | ammo |

### Armor (250-299) — slots head/chest/legs/feet
| id | name | material | points |
|----|------|----------|--------|
| 250 | Leather Cap | leather | 1 |
| 251 | Leather Tunic | leather | 3 |
| 252 | Leather Pants | leather | 2 |
| 253 | Leather Boots | leather | 1 |
| 254 | Iron Helmet | iron | 2 |
| 255 | Iron Chestplate | iron | 6 |
| 256 | Iron Leggings | iron | 5 |
| 257 | Iron Boots | iron | 2 |
| 258 | Golden Helmet | gold | 2 |
| 259 | Golden Chestplate | gold | 5 |
| 260 | Golden Leggings | gold | 3 |
| 261 | Golden Boots | gold | 1 |
| 262 | Diamond Helmet | diamond | 3 |
| 263 | Diamond Chestplate | diamond | 8 |
| 264 | Diamond Leggings | diamond | 6 |
| 265 | Diamond Boots | diamond | 3 |

### Materials (102-149)
102 Coal, 103 Charcoal, 104 Iron Ingot, 105 Gold Ingot, 106 Diamond,
107 Emerald, 108 Copper Ingot, 109 Iron Ore, 110 Gold Ore, 111 Clay,
112 Leather, 113 String, 114 Feather, 115 Bone, 116 Flint, 117 Lapis Lazuli,
118 Redstone, 119 Glowstone Dust, 120 Gunpowder, 121 Slimeball.

### Food (350-399)
350 Apple, 351 Bread, 352 Raw Beef, 353 Cooked Beef, 354 Raw Pork,
355 Cooked Pork, 356 Mushroom Stew, 357 Berries, 358 Egg.

### Misc / utility (400-449)
400 Bucket, 401 Water Bucket, 402 Flint and Steel, 403 Compass, 404 Map,
405 Book, 406 Bone Meal, 407 Dye (set).

### New voxel blocks (atlas-growing — BATCH into one card, then re-pin once)
Planks, Cobblestone, Glass, Brick, Stone Bricks, Sandstone, Gravel, Obsidian,
Iron Block, Gold Block, Diamond Block, Bookshelf, Crafting Table, Furnace,
Chest, Ladder, Fence, Slab, Stairs, Sign, Bed, Door, Barrel.

---

## 5. Behaviors (generic hooks — data-driven, wired centrally, NOT per-item)

These read `Items.props` so any item with the right props "just works." Owned by
me / one card (they touch shared files), NOT the parallel data cards:

- **Mining speed** (`world_root.gd` break logic): if held item is a tool whose
  `target` matches the block's required tool, multiply break speed by
  `props.tool.speed`. (Minecraft: right tool = fast, wrong = slow.)
- **Armor equip** (`player_inventory.gd` + `hud.gd` armor slots): clicking an
  `armor`-category item moves it to its `slot`; equipped points reduce damage
  (damage needs combat — see below).
- **Combat** (future): no mobs yet. Weapons/armor are built now (look + equip);
  damage application lands with a later combat/mobs milestone.

---

## 6. Torch migration (high priority, card #1)

> **DONE (M13l-G, t_897290ff):** shipped as item **id 116** (102 was taken by
> the tool batch). Torch left the block grid entirely; atlas back to 240;
> canopy pin restored to `364a38b4…`; placed torches persist as
> `"torches": [[x,y,z],…]` in `player_save.json` (world-level, per-seed).
> Legacy saves self-heal: region byte 15 → AIR + world cell on region mount,
> inventory slot id 15 → item 116 on load. `tests/torch_probe.gd` covers all
> of it. Details below kept for the historical record.

The torch is currently `Blocks.Id.TORCH` (15) — a fake block (non-solid,
non-opaque, entity-rendered). It forced the atlas to 256 and moved the canopy
pin. Migrating it to an item:
- Remove TORCH from `blocks.gd` (COUNT back to 15), `textures_atlas.gd:_TILES`,
  `mesher.gd` TORCH skip, `world_root.gd` raycast TORCH special-case.
- Add `items/torch.json` (id 102 or a dedicated id, category "placeable",
  `props.place.entity="torch"`, icon `assets/icons/torch.png`, model = the
  existing stick+flame boxes).
- Placed torches: currently voxel id 15 in regions. Move to a world-level entity
  list persisted in `player_save.json` (`"torches": [[x,y,z],...]`), spawned on
  load, saved on place/remove.
- **Bonus:** atlas returns to 240 → re-bless `capture_canopy` back to the prior
  sha `364a38b4...` (restore the committed master).
