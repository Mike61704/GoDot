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

## 12-18 seam-weave art pass (sand + 12 natural tiles) — capture sha registry
Woven (albedo+normal+rough, tools/seam_weave.py default band/sigma; .preweave.png
backups for all 13): sand, sandstone, gravel, cobblestone, stone, obsidian, log,
log_top, leaf, ore_coal, ore_iron, ore_gold, ore_diamond. Artificial tiles
(brick, planks, stone_bricks, iron/gold/diamond_block) intentionally untouched
(patterns are authored, not baked light). Atlas rebuilt: atlas_albedo sha
7007990959099d0a (was d99c96e0). Geometry masters re-proven identical same
commit: persist 9f10edfb, TEXTURE_OK pins=16 (atlas_raw 052721a3 unchanged).
Fresh-cache battery consensus (double-run byte-identical; nohud/metrics stable):
- terrain_capture 1024x768  cc3b1eb0bfc02bdc63bc681636efe41dc47e5c224214106abe0bf8396a542c4b (was 7e58420e; 12-18 cave-dark PBR round: COLOR=light-only shifts every shaded pixel)
- stream_capture 2880x1920  527b9420d3a4dfb02f62be60b487a3fce925d8a6fc459dc0573c78bf89ed61d2 (was 9a6ff496)
- menu_capture 2880x1920    078ce291cf71f436b35952556535070d123514039cff950da19bbefaf1201bf1 (was cddfb594)
- backdrop (menu_bg.png)    320a64d063e5f318d005a7fad0728ff85ca01e6c47ba2e85a61a2182e0072056 (was 1049c6da)
- hud_nohud (hotbar geom)   db731ce91005348cb4307d09d3bbfb875e77d7b69ec4d0cdbb47e7cfcea244d4 (was fd2f64f4; world-behind-HUD darkened)
- canopy_capture 1024x768   a24073e019a0b7715ee943a7c26963343e35626fbdb5ab39e53075386ab0511c (QUAD-run byte-identical 691459 B; blessed in-file 12-18 darkness round; was 83feea6f)
- hud_capture WITH-HUD layer cannot reach byte consensus (day-clock text + hand
  bob; treat CAPTURE_OK only, anchor on nohud twin).
ALSO this commit: RDP playability fixes (Mike desktop testing 12-18): arrow-key
camera fallback via Home/End/PageUp/PageDown (pointer lock never granted over
RDP; player.gd LOOK_KEY_RATE) + hotbar rebuild on viewport size_changed
(centered-once-at-build bug when RDP rescales session post-launch).
IMPORT-CACHE LAW (new): after re-baking atlas_pbr PNGs you MUST run
`--headless --path . --import` before any launch/capture/export — plain
--path launches use stale .godot/imported ctex silently (bit Mike: "nothing
changed" + one wasted battery round). Gate: .godot/imported/atlas_*.md5
source_md5 == md5 of source PNG.

## RDP fake-lock mouse steering (12-18, Mike remote play, bug #3)
RDP pointer lock is CLAIMED-BUT-FAKE: Input.mouse_mode reports CAPTURED,
relative deltas arrive as 0 (camera frozen), yet the OS cursor roams (his
screenshots). captured()-gated fallbacks never fire. Detection = forensic
EMWA of event.global displacement while "captured": real lock keeps global
pinned (warp-to-center), RDP sweeps the window. _lock_abs_drift > 25 px
enables cursor-proportional steering (offset vs viewport center, dead
zone 0.10, RDP_LOOK_RATE 2.6 rad/s full deflection). Headless play_test
injects relative-only (no global motion) -> drift stays 0 -> shipped gates
proven unregressed (PLAY_FLUSH_OK/PLAY_SAVE_OK pair, clean state).
PITFALLS burned today: (a) `var g := event.global_position` type-infer
parse error PASSES --check-only but kills the script at real load —
run at least one real-load gate after script edits; (b) --export-release
silently leaves GoDotW0.tmp when the target exe is RUNNING (Windows
rename-lock) and the shipped exe stays stale — kill instances + verify
exe mtime/size changed before zipping/uploading.

## v3 software pointer-lock emulation (12-18, CONFIRMED WORKING by Mike over RDP)
Final RDP mouse model: per-physics-tick cursor SAMPLE delta fed through native
look math + Input.warp_mouse(center) each tick (stop moving = stop turning;
parked-cursor deflection models drift forever — Mike's v2 report). Detection:
drift EMWA while "captured"; latched (_rdp_fake) across dig clicks (mode
already captured = no re-arm); cleared only on _ready/ESC-flip. Event
relative path guarded off while latched. Field law: fake-lock paths are
headless-invisible — the ONLY real test is Mike's own RDP session; never
ship one on headless green alone.

## Cave darkness restored under PBR (12-18, CONFIRMED by Mike: "torch makes it feel alive")
Root cause chain (Mike: "mining was as bright as above ground"): M13 baked
skylight into vertex COLOR; the v13-v15 PBR verdict set
_opa.vertex_color_use_as_albedo=false to stop PALETTE mudding -> the DARKNESS
rode out too (leaf/water mats stayed vc=true, so cave feel only appeared near
trees). NOT a lighting-model bug: probes proved shaft/tunnel levels bake
correctly (column model: shaft sunlit = physical, tunnel under roof = dark).
Fix: mesher gray_col branch (textures ON => COLOR = pure light gray,
palette+face-tints out; textures OFF => legacy bytes exact) + opaque PBR mat
vc=true. Bonus: TINT_* face multipliers gone under PBR = the c0ff7cb "blocky
frame" (double-shaded sides) goes too. law: any material flag that drops a
vertex channel must be audited against EVERY baked channel (color carries
BOTH palette and light in this mesh format).
