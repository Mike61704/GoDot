# W0-plumb — PBR atlas ported into the base game (2026-12-18)

Branch `w0-plumb` off `origin/main@8c0b89c`. Ports the proven material system
from `tests/playtest.gd` (v13–v15, Mike: "Wow, it looks great.") into the real
renderer per `docs/TEXTURES_PLAN.md` W0.

## What landed

| Piece | File | Law |
| --- | --- | --- |
| PBR atlas module | `scripts/textures_pbr.gd` | 23 tiles × 256px + 8px gutters BOTH sides (PITCH 272), load()-only access (Android sparse-pck law), gutter-inset uv_rect = playtest v13 math |
| Opaque mesh UVs | `scripts/mesher.gd` | opaque bucket per-face tiles (grass top/side/bottom, log rings) via FACE_UV ring semantics; water/leaf/plants stay on the legacy 16px atlas. UV VALUES only |
| Opaque material | `scripts/world_root.gd::_mat_opaque` | ON: PBR albedo + normal + ORM-G roughness, LINEAR_WITH_MIPMAPS_ANISOTROPIC, vertex palette modulation OFF (v15 verdict). OFF toggle: exact flat PALETTE look |
| Atlas art | `assets/textures/{pbr,atlas_pbr}` | 23 sets; glass woven --sigma 96 (panel-line residual = accepted as intentional panel look, W-series replaces); LICENSES.md provenance section |
| Orientation adjudication | `tests/orient_probe.gd/.tscn` (dev-only) | main's FACE_UV-ring mapping vs playtest k-rule render IDENTICALLY (unshaded A/B probe 12-18) → ring kept, texture_test pins stay valid |

## Gate evidence (this tree)

- worldgen/mesher/save/persist/stream/ghost/integration/inventory/menu/play/walk: all `_OK` markers (battery `logs/w0_gates.log` era; captures re-run post-PITCH-fix in `logs/w0_caps.log`).
- **Geometry masters byte-identical across the port (the plan §3 spine):**
  control run with my code stashed (pristine 8c0b89c):
  persist `9f10edfb…f848` / stream `d68ad4f7…15e5`
  ported tree: same two hashes. (Docs' M5b-era pins 6936b538/6ca94490 predate
  the M10/M13 era; the tests' cross-process equality is the live law.)
- texture_test: `TEXTURE_OK pins=16` (new PBR law: uv_rect corners exact,
  texels in-cell, side image-row pins 8/8 at 256 scale).

## Render pin re-bless (pixels moved BY DESIGN; ancestry = this file + commits)

| Capture | old sha | new sha |
| --- | --- | --- |
| terrain_capture.png | fc164cb9…0aa6 | 7958d025282ddc3fb813fa62b8a5bfcf72aaebd2f38387533c6101390f3c33a4 |
| canopy_capture.png (in-file PIN_SHA) | 316a364c…5bae | 5b47cf943a408ef8b11f0df8ab04bd821e9afca610871c3c6f12be8c43554530 (double-run + verify-run byte-identical; an earlier battery run produced 614107a2 — a pre-reimport shader-warm/streaming state, not the steady state) |
| hud_capture.png | 17989d86…7371 | cc8ae85794b6f3d475e47b62737051c675bb323da82bce87601b35c8e8e827b8 |
| stream_capture.png | 30ce1d27…56b9 | 4227fc947afdda43ab327f41e8d9c90ccaf75e0156fed622795abee5245dcea9 |
| menu_capture.png | d9fbaae9…a246 | feeb55b6ed786fe34f5d7758f8264e7a22c6cd96e916363cad28b032e6afee1b |
| menu_bg.png | 63f0689e…c698 (12-18a) | 093684abb8a3a1b8c2540356b838b83d2109d220b2fc0c6dc0a47227ee28ebae |
| mesher_capture.png | 2f2e8843…cd54 | 10a07e41052c6472847af5c69b958464cb3ef266c54eb04f14269c2bbdc168ec |
| player_capture.png | (doc-era) | 33e0dc6671a354c268ce03f680b84b749b260cf3e5be98713f105bbe20f1677f |
| held/* (8 frames) | — re-rendered | iron_pickaxe 233f19e6… (HELD_CAPTURE_DONE n=8, children=1 each) |

## Quality proof

- terrain old-vs-new zoom composite: `artifacts/w0_terrain_beforeafter.png`
  (top 16px flat, bottom PBR micro-detail, no seams).
- numeric: high-frequency detail 2.26 → 3.20 (+41%), p5 luma 12 → 19
  (less crush), mean 42 → 48.

## Known deltas / debts

1. Cave darkness: PBR path drops the M13 skylight vertex modulation; M12
   shadow carries it now. If unshadowed cave mouths read too bright, that's
   a W-item (plan: bake AO or vertex-light re-add).
2. 256px tiles ship vs plan's 1K target: playtest-proven at distance with
   mips+aniso; upgrading to 1K cells later = atlas-only change (bake script
   parametric, uv_rect scales with texture size automatically).
3. Leaf/water/plants deliberately still 16px-atlas (cutout + shimmer systems
   bolted onto that law); PBR foliage is its own W-series row.
4. glass tile keeps a panel-line (weave-resistant 1-cycle gradient); reads
   as designed glass panels; replace in W-series.
5. `iron_pickaxe.glb` needed a forced re-import on this worktree (stale
   external-palette .scn cache; glb itself embeds the palette). Not a repo
   change — import cache only.
