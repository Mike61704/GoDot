# M5b handoff - run 3

Branch: `m5b-codex`. Local commits only; no push. Supersedes the BLOCKED report.

## Implementation

- Atlas uses six verified CC0 pack originals and the separately attributed
  project-authored `water_derived.png`. Grass top, stone and log remain authentic
  pack tiles. No terrain derivatives were necessary. The unverified `water.png`
  remains untracked, unused and excluded from redistribution.
- `TexturesAtlas` retains its public API, 16px tiles, transparent air, block-id
  columns, 128x16 layout and mesher UV orientation. Source pixels are copied
  exactly, without procedural noise. Cached `ImageTexture` generates mipmaps;
  mesher and world-root opaque/water materials use NEAREST_WITH_MIPMAPS.
- `texture_test.gd` enforces the orchestrator's NON-FLAT floor (>=2 colors),
  source-to-atlas pixel equality, determinism, transparent air, mipmap presence
  and base equality, UV pins, water bucket and shared material wiring.
- `capture_view.tscn` saves and decodes the whole 1024x768 viewport; the gate
  requires BOTH >750 unique RGBA colors AND >5% differing adjacent pixels.
  Each horizontal and vertical neighboring pair is counted once (1,571,072 pairs).
- The original point-blank pose was measured first: 516 colors, 6.3940% changes,
  FAIL. Its dirt overhang dominated the frame. The final pose uses the already
  established `hud_capture` D_wide7 bank view: eye (204.3,51.2,41.4), yaw -93,
  pitch -12. This exposes genuine textured terrain without changing art, lights,
  geometry, materials or thresholds to manufacture a pass.
- `project.godot`, main_scene, autoloads, block palette, vertex colors, worldgen,
  mesh geometry, saves and movement are unchanged. Source albedo multiplies the
  existing vertex tint, so rendered colors and image pins intentionally change.
- Known inherited atlas limitation: the one-row atlas keeps half-texel UV insets;
  very coarse mip levels can mix neighboring tile columns.

## Fresh worktree verification

All engine runs were performed in the newly created `../m5b-run3-verify`,
initially at `76ee23b`, after a successful first `--headless --import` (exit 0).
The capture-only change from `2dc6c50` was then checked out into that worktree.
Godot 4.7.2 .NET, Forward+, Vulkan, RTX 5060 Ti. Captures and movies use
`-- --force-serial`; performance runs use production threading and real time.

Headless success markers (exit 0): SMOKE_OK, WORLDGEN_OK, MESHER_OK, SAVE_OK,
W4_SAVE_OK, WALK_OK, WORLD_OK, RAY_OK, PLACE_OK, BREAK_OK, REACH_OK, TEXTURE_OK,
MENU_OK, PERSIST_SAVE_OK/PERSIST_OK, STREAM_RUN1_OK/STREAM_OK, and
PLAY_FLUSH_OK/PLAY_RELOAD_OK/PLAY_SAVE_OK with INPUT_OK and HUD_OK.

`W4_SAVE_OK fails=0 seed=4242 rx=3 rz=-2` passed immediately after import.
Save-test corruption diagnostics are intentional negative tests. One initial
stream process exited -1 after its engine banner with no diagnostic or marker;
retry completed run 1, followed by a separate run-2 process. Raw output retained.

Texture result: `tiles=7 size=128x16 stone_uv=24 water_uv=36 pins=24
unique_colors=4,5,5,4,8,4,5 mats=OK`.

Final terrain capture: `CAPTURE_OK` and `CAPTURE_GRAIN_OK`, 8,604 unique colors,
40.6694% adjacent changes. The saved PNG was visually inspected: distinct stone
texels, grass, dirt and foliage are visible in the eroded bank scene.

Full headless and windowed output: `artifacts/m5b_verification.txt`.

## Pins

| Pin | SHA-256 |
| --- | --- |
| Atlas base RGBA8 | `d7d7ed7138aa493fcb25cdde3b43ab5a183e46c744dc8d4ae0f57fdf5cd8c9ce` |
| Atlas Godot PNG buffer | `7068dcab6f913c3a1a2a5e0efa417c13bcb78611162bd008a332420835af1fb8` |
| terrain_capture.png | `fc164cb9207c39e1c5868dab3a33c963d5c254df37163bb1e64ed87cda0e0aa6` |
| PERSIST master (unchanged) | `6936b53876544bb0f5b6f93312fc76bb7c62176f4ff0ef88ce5e604b66a0e7d2` |
| STREAM master (unchanged) | `6ca944901959a7bfedbc3f8dfc5c0453abc73a64e81a59bde0bfaae342235043` |
| SAVE voxel payload (unchanged) | `8139541d252cdef26cb161b06fd96d53ea05566da2e523bd123ceceec59f7a57` |

Terrain replaces the failed-pose `cb0d856d...56d73d` diagnostic and the pre-pack
`645ab564...b26a46` baseline. Both the source art and the documented camera pose
changed; this is an intentional visual re-pin. Geometry/persistence pins remain
unchanged. Other capture pins and performance/movie results follow below.

| Other committed capture | SHA-256 |
| --- | --- |
| hud_capture.png | `17989d866678c7bf427640d34de578d149bb0ee4f054127a57a182b5963a7371` |
| stream_capture.png | `30ce1d279898a7559a3385d6b9445128b8ecf94e68a51b255f983f7a150156b9` |
| menu_capture.png | `d9fbaae9bf0a531bf95414a87ed74d7bad44cad01d6df95b9af65a43f32ca246` |
| mesher_capture.png | `2f2e8843d6af2d3557a765abd6e64427879277c0a6d4edc468d5bc01ad23cd54` |
| player_capture.png | `c58bfe91bbfb7f5516f6271eae33bc95a2386cc6a48fc4ba7a9757634e7793b7` |

HUD no-HUD control SHA: `5408db259d8d83ad8376ffb4be72b80516d8e32d87cd6ddf7b027db5655c4e7c`.
HUD pose D_wide7, highlight (204,51,41) stone, crosshair delta 0.534, grain
4,149 colors / 38.40% PASS. HUD digits and debug-text length vary with live FPS
(142 chars in this run). Stream capture drained all 9 regions / 2,304 columns.
All these captures were visually inspected. Menu capture is 1024x768 on this
session display; its resolution differs from the earlier host's reference.

Legacy movie drivers (windowed, fixed 30 FPS, no AVI encoding requested):
`MOVIE_OK ticks=661 walk_frames=600 end_pos=(96.884,61.851,66.559)` reproduces
the strict legacy pose. `MOVIE_M4_CHECK tick=360 settled=1 regions=9 cols=217`;
`MOVIE_OK ticks=1800 frames_target=900 end_pos=(77.553,58.600,64.447)`.
The M4 driver's streamed endpoint is timing-sensitive; Y differs from the prior
M5a report's 59.419. Its settled and movement gates pass; the strict movie_walk
pose and all geometry/save masters above remain unchanged.

Threaded performance (no fixed FPS):
- Generated boot: `PERF_OK boot_playable_ms=273 worst_walk_frame_ms=18 steady_fps=306`.
- Disk boot: `PERF_OK boot_playable_ms=120 worst_walk_frame_ms=16 steady_fps=265`.
- `PERF_OK_DISK_PATH regions=9 gen=0 disk=9`; both runs print OVERLAY_OK and
  drain the worker pool before exit. Both exit 0.

Final resource import after regenerating all six captures also exited 0.
The runtime atlas generates its own mipmaps from decoded PNG bytes; source
PNG importer defaults do not control those mipmaps.

## Reproduction

Use the editor path from AGENTS.md and a fresh worktree. Import first:
`<editor> --headless --path <worktree> --import`.
Run each named headless test using `--headless --path <worktree> --script
res://tests/<name>.gd`: smoke, worldgen_test, mesher_test, save_test, walk_test,
integration_test, texture_test, menu_test; persist_test, stream_test, play_test
in two successive processes each. Before the pairs, remove the two persist
and two stream hash marker files from artifacts; a fresh worktree has no play
or performance cache markers.

Windowed: `--path <worktree> --scene res://tests/<name>.tscn -- --force-serial`
for capture_view, hud_capture, stream_capture, menu_capture, mesher_render,
capture_w3. For movie_walk/movie_m4 add `--fixed-fps 30` before `--`.
Run perf_test twice windowed without force-serial or fixed FPS.

DONE. No push or merge performed.
