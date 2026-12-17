# GoDot Block Asset Redo — Plan (W0–W8)

Authoritative spec for the **block-texture redo**. Mike 12-06: unhappy with the
player hand, hand/tool movement, and assets. Decision: **start over from the
blocks and work back up** — blocks → items → hand/viewmodel.

Status: **DRAFT v2 — scope confirmed (Mike 12-06): PBR maps ON, multi-face ON,
new ore blocks ON, blocks-first ON.** The earlier version under-read the scope
pick (the UI looked single-choice but is multi-select).

---

## 1. Locked decisions (Mike, 12-06)

| Decision | Choice |
|---|---|
| Asset source | **Blender procedural materials**, baked out (not CC0-import, not Higgsfield) |
| Resolution | **1K (1024²) PBR** per block face — author/bake at 4K, ship 1K |
| Multi-face | **YES** — grass/log get distinct top/side/bottom, not one tile |
| PBR maps | **YES** — every block ships albedo + normal + roughness, lit by day/night sun/env |
| New ore blocks | **YES** — coal/iron/gold/diamond ore become real world voxels (new ids) |
| Build order | Blocks first (W1→W8), items + hand/tools deferred to Phase 2/3 |

Why 1K not 4K: Mike's own call after seeing the tradeoff — a 1×1 block face is
rarely >~128px on screen at normal render distance, and 4K × ~40 faces × 3 PBR
maps is a heavy VRAM load for no visible gain. Bake at 4K, downsample to 1K.

---

## 2. The REAL scope: "realistic" is three coupled changes, not one

Resolution is the *smallest* of these. This is the part to understand before we
commit to W-milestones:

1. **Source tiles 16px → 1K material sets.** Already half-done: M5b vendored a
   CC0 16px tile pack into `assets/textures/*.png`. The "no binary art, fully
   procedural" premise was relaxed then; this redo finishes the move to real
   image-based art. Blender procedural node graphs baked to maps.
2. **Atlas re-plumb.** Today `textures_atlas.gd` builds **one 416×16 row** (26
   tiles × 16px), sampled by UV against a **single shared unshaded material**.
   1K per-face maps can't live in that one-row atlas — the atlas must become a
   1K-tile grid, and grow normal + roughness **companion atlases**.
3. **Shading: UNSHADED → PBR.** Every block is `SHADING_MODE_UNSHADED` with a
   flat albedo tint (`world_root.gd:_materials`). A 1K dirt *albedo* on a flat
   unlit quad still reads as wallpaper. Realism = **normal + roughness maps lit
   by the sun/env we already have for the day/night cycle** (§12). This is the
   actual lever; Godot Forward+ does PBR natively, so it's plumbing not fighting.

> **[CONFIRMED — PBR ON] §2.3 normal + roughness maps are IN.** A Blender
> procedural material bakes albedo + normal + rough as one set essentially for
> free, and albedo-only at 1K does not look "realistic" — so the bump/roughness
> is the whole point. Every block ships a 3-map PBR set, lit by the day/night
> sun + env. (Mike's first scope pick only showed "multi-face" because the
> multi-select UI looked single-choice.)

---

## 3. What breaks vs what survives (the testing backbone)

Swapping textures does **not** touch region bytes — worldgen still emits block
ids 1..7. Therefore:

- **SURVIVES untouched:** the determinism core — `persist`, `stream`, `ghost`
  and `save` **geometry** masters (region bytes, mesh index buffers). These are
  byte-identical across the whole redo.
- **DIES / re-bless:** the **render-pixel** pins only — `capture_canopy`,
  `hud_capture`, `capture_view` masters. Once the atlas/UVs/shading change, the
  blessed PNGs are no longer comparable and must be re-captured (or dropped).

This is the good news: we can go fully PBR without nuking the byte-determinism
spine the whole project was built to protect.

---

## 4. Block roster — the full list, grouped into W milestones

All 26 ids in `blocks.gd`. AIR(0) is excluded. New ore blocks are **deferred**
(Mike did not tick them; kept here so nothing is lost).

### W0 — Engine / pipeline prerequisite  (do FIRST; nothing renders without it)
Not an asset. Land the plumbing so every W1+ asset just drops in:
- Convert `textures_atlas.gd` from one 416×16 row → **1K-tile grid atlas**
  (+ normal atlas + roughness atlas companions).
- `mesher.gd`: switch the shared material from UNSHADED → **StandardMaterial3D
  PBR** (albedo/normal/rough textures), driven by the existing sun + env light.
- Add **per-face UV mapping** so grass/log can sample different faces.
- Keep the `PALETTE` value as the day/night albedo multiplier (or fold into
  lighting) — do NOT change what worldgen emits.
- Drop/re-bless the render-pixel masters; keep the region-byte masters.
- **Gate:** W0 changes only shading/UV/atlas, region bytes + geometry masters
  stay byte-identical (proves we didn't alter the world, only its look).

### W1 — Grass & earth  (establishes the bake workflow end-to-end)
| id | block | faces | notes |
|----|-------|-------|-------|
| 1 | grass | top / side / bottom | top grass, side dirt+grass fringe, bottom dirt |
| 2 | dirt | single | base earth; also reused as grass bottom |

### W2 — Stone family
| id | block | faces | notes |
|----|-------|-------|-------|
| 3 | stone | single | the archetype; do it first in this group |
| 16 | cobblestone | single | |
| 19 | stone_bricks | single | masonry pattern, tileable |
| 21 | gravel | single | |

### W3 — Sedimentary / volcanic
| id | block | faces | notes |
|----|-------|-------|-------|
| 4 | sand | single | |
| 20 | sandstone | single | |
| 22 | obsidian | single | glassy, high-gloss roughness |

### W4 — Ores  (new world blocks — IN SCOPE)
| id | block | faces | notes |
|----|-------|-------|-------|
| new 26 | coal_ore | single | new voxel: stone base + coal specks |
| new 27 | iron_ore | single | |
| new 28 | gold_ore | single | |
| new 29 | diamond_ore | single | |
> Ores are currently inventory *items* only, not world blocks. Adding them =
> new block ids (26–29), atlas growth, and worldgen emit (ore-in-stone veins).
> This is a real content add, not a retexture — schedule it after the base stone
> family (W2) so the ore = stone base texture + mineral specks reuses that bake.

### W5 — Wood
| id | block | faces | notes |
|----|-------|-------|-------|
| 6 | log | side / top | side bark, top growth rings |
| 15 | planks | single | |

### W6 — Built / manufactured blocks
| id | block | faces | notes |
|----|-------|-------|-------|
| 18 | brick | single | |
| 17 | glass | single | opaque pale pane (atlas-alpha law: only LEAF has alpha) |
| 23 | iron_block | single | brushed metal, low roughness |
| 24 | gold_block | single | |
| 25 | diamond_block | single | |

### W7 — Vegetation (crossed-quad plants + alpha)
| id | block | faces | notes |
|----|-------|-------|-------|
| 8 | leaf | cube, alpha | cutout leaves (Mike 11-23: solid block, alpha is only look) |
| 9 | sapling | quad | |
| 10 | grass_tuft | quad | |
| 11–14 | flower_red/blue/yellow/pink/orange | quad | |

### W8 — Water  (last: animated/transparent is the trickiest)
| id | block | faces | notes |
|----|-------|-------|-------|
| 5 | water | single, animated | currently UNSHADED shimmer — keep unlit or move to translucent PBR? decide in W8 |

---

## 5. Per-block recipe (the Blender workflow, one block at a time)

> Authoritative bake rules (resolution, color space, filenames, seam check)
> live in **`docs/BAKE_SPEC.md`** — that is the Blender->Godot contract.
> Start **W1 with dirt** (single face) as the first full pipeline round-trip;
> grass (3 faces) is the second proof. Reordered from the original doc.

1. **Author** a procedural node material in Blender for the block (e.g. stone:
   noise voronoi + bump). Procedural = resolution-independent.
2. **Bake** to maps: base-color, normal, roughness. Bake at 4K, downsample to
   1K for the repo. Each face variant (grass top/side/bottom) is its own bake.
3. **Verify tiling** — the seam check. Drop the texture on a tiled plane and
   inspect for visible seams; a non-tileable texture shows a grid on the world.
4. **Visual verify (Qwen4 eyes + pixel math, not vibes).** Load the render in
   `model3d_capture`-style harness, run vision on it, and pair with objective
   checks (histogram/tile-match). Per the banked rule: vision DESCRIBES, we
   MEASURE, **Mike is the final judge** of every rendered block before it lands.
5. **Commit** the 1K maps under `assets/textures/pbr/<block>_{albedo,normal,rough}.png`,
   wire the atlas row, re-run the battery (region-byte masters must stay put).
6. Ship it, THEN start the next block. One block, reviewed, before the next.

---

## 6. Verification law (updated for the "better eyes" era)

Mike 12-06: "we do have Qwen4 as the vision model now so we should have better
eyes." Good — but the hard rule from the last saga still holds:
- Ask the vision model to **describe** (what's on the block, seams, flatness),
  not to verdict "looks realistic."
- Pair with **objective checks**: tile-seam diff, albedo histogram vs reference
  photo, normal-map depth sanity.
- **Every rendered block ships to Mike for his eye before it's called done.**
  A green pixel-diff or a confident vision "pass" is provisional, not final.

---

## 7. Phase 2 & 3 (after blocks) — the stuff Mike's actually unhappy about

- **Phase 2 — Items:** re-texture / re-model the held items, one at a time,
  same bake→verify→ship cadence. Extend the CC0 GLB pattern (the pickaxe pilot
  at `assets/models/iron_pickaxe.glb`) to axe/shovel/sword/etc.
- **Phase 3 — Hand & viewmodel:** rebuild the player hand mesh + redo the
  swing so the hand↔tool relationship reads right (the mid-air-spring / grip
  issues). This is where the redo was really aimed; it comes last so the
  *assets* it displays are already good.
