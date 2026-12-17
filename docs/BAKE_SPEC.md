# Block Bake Spec — the Blender -> Godot PBR contract (W0)

This is the **contract**. Mike bakes against this; Sam's W0 code consumes it.
Baking anything not matching these rules = re-bake. Read before opening Blender.

Every block ships a **1K PBR map set**: albedo + normal + roughness. Three
files, one per surface variant. Multi-face blocks get one set per face variant.

---

## 1. Resolution & format (hard)

- **1024 x 1024**, square, all maps of a block identical size.
- **PNG, 8-bit.** Ship 1K. Author/bake at 2K or 4K in Blender, then downsample
  to 1K (Mike 12-06: bake high, ship 1K — a 1x1 face is rarely >~128px on screen).
- Every map **tiles seamlessly on all four edges** (voxels repeat forever; a
  non-tileable map shows a grid across the world). Seam-check rule in §6.

---

## 2. Color space (the one that breaks lighting — READ THIS)

| Map | Blender bake pass | Image setting in Godot | Color space |
|---|---|---|---|
| `*_albedo.png` | **DIFFUSE**, Color pass ONLY (disable Direct + Indirect) | sRGB, `albedo_texture` | sRGB |
| `*_normal.png`  | **NORMAL**, tangent space | **Raw / Rgba** (non-color), `normal_texture` | LINEAR |
| `*_rough.png`   | **ROUGHNESS** | **Raw / Rgba** (non-color), `roughness_texture` | LINEAR |

- **Albedo is UNLIT base color.** No shadows, no specular highlights, no
  ambient occlusion baked in — the engine lights it (day/night sun + env). If
  you bake a *rendered/shaded* image it double-lights and looks muddy.
- **Normal maps: OpenGL convention, green-up (+Y).** Godot 4 assumes OpenGL
  tangent-space normals. If you bake Blender "GL" normal (not DirectX), you're
  already correct. Flipped green = dents become bumps under the sun.
- **Roughness: grayscale, in the RED channel** (Godot `roughness_texture_channel`
  defaults to Red — a plain grayscale PNG has R=G=B so it just works).
- **Metalness: no map.** Set per-block constant in the block material table
  (W0): all blocks metal=0, EXCEPT `iron_block`/`gold_block`/`diamond_block`
  = 1 and the 4 ores = ~0.3. If you want a metal *map* later, add
  `*_metal.png` (linear, red channel) and we'll wire it.
- Optional AO: skip for now; `*_ao.png` can fold into a future ORM pack.

---

## 3. File naming (exact — W0's atlas assembler keys on these)

Base dir: `assets/textures/pbr/`

Single-face block (all 6 faces use it), e.g. **dirt**:
```
dirt_albedo.png   dirt_normal.png   dirt_rough.png
```
Multi-face block, per face variant, e.g. **grass**:
```
grass_top_albedo.png    grass_top_normal.png    grass_top_rough.png
grass_side_albedo.png   grass_side_normal.png   grass_side_rough.png
grass_bottom_albedo.png grass_bottom_normal.png grass_bottom_rough.png
```
e.g. **log** (side bark + top/end rings; bottom reuses the end-rings set):
```
log_side_albedo.png  log_side_normal.png  log_side_rough.png
log_top_albedo.png   log_top_normal.png   log_top_rough.png
```

Face tokens: `top`, `side`, `bottom`, `end`. A block with no face token uses
that one set for all faces. Crossed-quad plants (`grass_tuft`, `flower_*`,
`sapling`) are single-face with **alpha in the albedo's alpha channel** (they
still ship normal+rough; normal/rough may be near-flat for thin plants).

---

## 4. Per-block face map (what to bake, and how many sets)

| W | block | face sets to bake |
|---|---|---|
| W1 | dirt | 1 (all faces) |
| W1 | grass | 3 (top / side / bottom) |
| W2 | stone, cobblestone, stone_bricks, gravel | 1 each |
| W3 | sand, sandstone, obsidian | 1 each |
| W4 | coal/iron/gold/diamond ore | 1 each (stone base + mineral specks; reuse W2 stone bake as the base) |
| W5 | log | 2 (side / top) |
| W5 | planks | 1 |
| W6 | brick, glass, iron_block, gold_block, diamond_block | 1 each |
| W7 | leaf | 1 (alpha) |
| W7 | sapling, grass_tuft, flower_red/blue/yellow/pink/orange | 1 each (alpha quads) |
| W8 | water | 1 (animated — hold for W8, we'll decide the animation path there) |

Glass is a **pale opaque pane** in this project (atlas-alpha law: only LEAF and
the plant quads carry alpha). So bake glass as opaque-but-light, not transparent.
`glass_rough` should be low (glossy) if you want it to read glassy.

---

## 5. Blender bake settings (match these so exports are contract-compliant)

1. Build the material procedurally (noise/voronoi/wave etc.) so it's
   resolution-independent. Set the shader's outputs to Principled BSDF.
2. UV-unwrap the bake plane to a **0-1 grid** (a flat quad = one full tile;
   this is what makes it seamless-capable).
3. Bake at 2048 with these passes, in separate bakes:
   - **Diffuse**, check *Color only* (un Direct/Indirect) -> `*_albedo`
   - **Normal**, tangent, *OpenGL* (+Y) -> `*_normal`
   - **Roughness** -> `*_rough`
4. Downsample each to 1024, save PNG.
5. Name per §3, drop in `assets/textures/pbr/`.

---

## 6. Verification before a bake is "done" (the law, not vibes)

Per the visual-eval rule (Mike 11-26 — the model rubber-stamped bad art; Qwen4
eyes are better but still DESCRIBE, we MEASURE, **Mike's eye is final**):

1. **Seam check:** composite the albedo into a 2x2 mirror-tiling grid
   (d2x2). Any visible seam line = not tileable = re-author. Do the same for
   the normal map.
2. **Unlit check:** albedo must have no directional shading baked (no
   consistent light gradient across the tile).
3. **Color-space check:** albedo imported as sRGB, normal + rough as Raw/Linear
   in the `.import` files (W0 sets these, but confirm after import).
4. **In-engine check:** W0 lands first, so drop the bake into a test grid
   (`tests/block_iso.tscn`, built in W0) and **render it** — a 3x3x3 of the
   block, lit by the day/night sun, from 2 angles. Then Mike looks.
   A green pixel-diff never substitutes for Mike seeing it.

Only after all four does a block issue close.

---

## 7. What W0 delivers for you to bake INTO

W0 (Sam, code, first) will land:
- `assets/textures/pbr/` atlas assembly (these filenames -> grid slots)
- albedo + normal + rough **companion atlases** at 1K, LINEAR + mipmaps
- mesher material switched UNSHADED -> **StandardMaterial3D PBR**
- per-face UV lookup (so grass/log multi-face just works)
- a **bake-sanity harness** `tests/block_iso.tscn` that renders any block you
  drop into `pbr/`, so you can eyeball your bake before it ships
- **proof** that region-byte masters (persist/stream) stay byte-identical
  (UV/material are geometry-invisible per the skill's sidecar law)

So the parallel is real: once this spec + W0 land, your dirt bake has somewhere
to render the day you finish it.
