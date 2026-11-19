# M5b handoff ? BLOCKED by remaining source and capture gates

Branch: m5b-codex. Local commits only; no push. Resumes audit 96c18af.

## Implemented

- Replaced procedural atlas noise with explicit PNG sources in TexturesAtlas.SOURCES.
  Preserved texture(), build_image(), uv_of(), raw_sha(), png_sha(), 16px tile size,
  transparent air, 128x16 layout, block-id columns and mesher UV orientation.
- Six verified CC0 originals are now committed unchanged. The unverified water.png
  remains untracked, unused and excluded from redistribution.
- Added 16x16 water_derived.png, an eight-color horizontal ripple design using the
  verified pack palette. See assets/textures/LICENSES.md for its separate derivative
  attribution, source members and SHA-256. No claim it is an original pack tile.
- Cached ImageTexture generates mipmaps; both mesher and world_root material pairs
  use NEAREST_WITH_MIPMAPS. Close-up texels stay nearest sampled. The one-row atlas
  retains its old half-texel UV inset; very coarse mip levels can mix columns.
- Updated texture_test: >=8 unique colors, exact source-to-atlas pixel equality,
  deterministic hashes, transparent air, mipmap base-level equality, UV orientation,
  water bucket and shared material checks. Removed obsolete procedural luma windows.
- capture_view saves the viewport PNG, decodes the saved bytes, then counts unique
  RGBA colors and differing horizontal AND vertical neighboring pairs. Both strict
  thresholds must pass. Patch is fixed at (64,512), size 512x192 for 1024x768,
  inside the visible stone bank, excluding the dirt overhang, grass, sky and UI.
- project.godot, main_scene, autoloads, block palette, mesh colors and geometry unchanged.
  Colored source tiles multiply existing vertex palette/tint, changing rendered colors.

## Fresh worktree proof

Created ../m5b-verify from implementation commit 2006c89 before its first import;
subsequent probe-only changes checked out there through f7cc8b1. Never verified
in the author directory. Godot 4.7.2 .NET, Vulkan Forward+, RTX 5060 Ti.

Import exit 0. smoke, worldgen_test, mesher_test, save_test, walk_test and
integration_test all exit 0 with their success markers, including WORLD_OK,
REACH_OK and W4_SAVE_OK. Geometry/save/walk pins remain unchanged.

texture_test exit 1: TEXTURE_FAILED fails=6. Counts in block-id order:
grass=4, dirt=5, stone=5, sand=4, water=8, log=4, leaf=5.
Every other texture assertion passed. The new floor is enforced honestly.

Windowed command:
`<editor> --path ../m5b-verify --scene res://tests/capture_view.tscn -- --force-serial`
Saved capture prints CAPTURE_OK, but exits 1 on the quality gate:
`CAPTURE_GRAIN_FAIL patch=[P: (64, 512), S: (512, 192)] uniq=139 adjacent_change=13.2243% pairs=195904`
The adjacent-change threshold passes; unique colors do not exceed 2000.
The committed terrain_capture.png is diagnostic failed-gate evidence, not a claim
of visual acceptance. Visually inspected: a large dirt overhang and close stone
bank dominate the image; the patch is confined to the stone bank.

Full selected output: artifacts/m5b_verification.txt.

## Hashes (new diagnostic pins; no acceptance claim)

- Atlas RGBA8 base bytes: d7d7ed7138aa493fcb25cdde3b43ab5a183e46c744dc8d4ae0f57fdf5cd8c9ce
- Atlas Godot PNG buffer: 7068dcab6f913c3a1a2a5e0efa417c13bcb78611162bd008a332420835af1fb8
- terrain_capture.png: cb0d856d37fea36f6309e46a885674c3f71b7bf27036c56516768023a056d73d
  (replaces baseline 645ab564...26a46; expected source-art appearance change).

## Remaining decisions and work

The revised >=8 floor still excludes all six verified terrain tiles. Water-only
permission does not resolve that. Asked whether documented terrain derivatives
are authorized, or the original terrain tiles should use a 4-color floor; no
answer received at handoff. Kept original source files and strict >=8 assertion.

The point-blank nearest-filtered capture also fails the >2000-color condition.
Do not weaken AND to OR, change the patch to include sky/UI, inject noise, or
claim CAPTURE_OK means the quality gate passed. A permitted art/sampling revision
must satisfy both thresholds on actual face pixels before marking DONE.

After a decision, implement the allowed terrain/sampling changes, commit with
M5b: prefix, verify from a fresh worktree (import, seven headless gates, windowed
capture), update evidence and hashes, and finish with a real TEXTURE_OK and
CAPTURE_GRAIN_OK. No push is authorized.
