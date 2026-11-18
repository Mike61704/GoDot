# M4 HANDOFF — playable build (mouse-look, HUD, quit-to-save, launcher)

Branch `m4-playable` (head `a7b49b2`, based on `main@9ffc817`). This doc is M5's
API map, same role docs/M3b_HANDOFF.md played for M4.

## HOW TO PLAY (exactly what play.bat does — it was run and verified)

Double-click `play.bat` at repo root (thin stub) or `scripts\play.bat` (real one):

```
set "GODOT=C:\Users\Mike6\Tools\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe"
"%GODOT%" --path "%~dp0.."
```

That boots `scenes/world.tscn`: infinite streamed world, seed 1337, procedural
textures, HUD on. Controls (also in README.md):

- WASD/arrow keys move (named InputMap actions `move_forward/back/left/right/jump`)
- mouse look; **ESC** releases the cursor; a left click re-captures it (first
  click after ESC never edits the world)
- **LMB** break / **RMB** place STONE, 5-block reach (`WorldRoot.REACH`),
  highlight box shows the aimed cell, `PLACE_BLOCK` is a world_root const
- **F3** toggles the debug panel (pos, fps, seed, region anchor, loaded
  regions, cols, dirty count, worst streamer frame, block targeted)
- window X / Alt+F4 → `WorldRoot.save_and_quit()` flushes dirty regions to
  disk first (NOTIFICATION_WM_CLOSE_REQUEST wired)

Saves: `%APPDATA%\Godot\app_userdata\VoxelCraft\saves\seed_1337\r_<rx>_<rz>.gdr`
(GDR1 format, M3b seed-scoped dirs). Note: only the WORLD persists — player
position resets to the seed spawn each launch (M5 candidate).

## WHAT M4 CHANGED

- `scripts/hud.gd` NEW — `GameHUD` CanvasLayer built in code (no assets):
  crosshair (centered, resolution-independent), F3 debug Label, reach
  highlight MeshInstance3D wireframe box. `hud_state() -> Dictionary` is the
  headless assert surface (crosshair/debug/fps/frames/pos/seed/region/
  regions_loaded/cols/dirty/worst_frame_ms/mouse_captured/block_target/
  debug_text). Spawned by WorldRoot only when `show_hud = true`
  (default false → all legacy pins pixel-untouched; world.tscn sets true).
- `scripts/player.gd` — raw KEY_* polling → named actions; ESC toggles mouse
  capture; **capture is an intent flag** (`captured()`, `_want_captured`),
  engine MOUSE_MODE is best-effort synced. Why: the headless dummy display
  server NEVER enters MOUSE_MODE_CAPTURED (play_test proved it), and the
  engine auto-releases on ESC behind a mode-only gate. `captured_engine()`
  reports the conjuncted real-window state (1) vs headless dummy (0).
- `scripts/world_root.gd` — `show_hud` export + HUD spawn; LMB/RMB gated on
  `player.captured()` (first-click-recapture rule); `save_and_quit()` +
  WM_CLOSE handler → `flush_dirty()`; **boot-hold** (see gotchas below):
  `player_held_by_stream` pins the internal-drive player at spawn with
  physics off until a ground ray (excluding own RID) hits under the feet.
- `project.godot` — `[input]` action map; `[display]` 1600x900 window.
- `tests/play_test.gd` NEW headless gate (2 processes; run twice, it
  self-marks in `cache/m4_play_seed`), `tests/hud_capture.gd/.tscn` NEW
  windowed gate, `tests/movie_m4.gd/.tscn` NEW 30 s windowed movie gate.
- README PLAYING section + play.bat launchers.

## GATE RESULTS (verbatim)

Legacy full sweep, m4-playable tree — ALL byte-identical to pins (sweep was
run on `43c1793`; the only later commit `a7b49b2` touched tests/hud_capture.gd,
tests/movie_m4.gd and one .gd.uid sidecar — zero files consumed by the headless
gates, and both window gates were re-run on `a7b49b2` content afterwards):
IMPORT exit 0; SMOKE; WORLDGEN heights 20..61; MESHER tris=78888;
SAVE 8139541d + W4_SAVE_OK; WALK_CROSSED 12/0; WORLD_OK spawn=(77.50,62.45,64.50);
REACH_OK dist=24.41 det_ab=0.0000000000 det_cd=0.0000482525 ticks=1384;
TEXTURE_OK atlas=18f73ade pins=24 grain_sd>=18; PERSIST_SAVE_OK/PERSIST_OK
master=6936b538 x2 procs; STREAM_OK master=6ca94490 x2 procs (run2
disk_regions>=1 gen=11, seam 149/149 doubles=1279, worst frame 279.9–328.3 ms).

New M4 gates (2 processes; run 1 = fresh, run 2 = reload from disk; final
HEAD numbers below are from a RE-RUN on the final tree — fps/worst-frame are
wall-clock and drift run to run, every deterministic field is identical):
```
INPUT_OK seed=4242 yaw_delta=+0.100000 pitch_delta=-0.900000 cam_track=OK walk_dist=1.00 walk_dir_dot=1.0000 dig=(255, 31, 99) grass->AIR esc_flips=2 capture_intent=ARMED engine_captured=0 (dummy headless server: 0 expected, real window: 1)
HUD_OK fps=148.3 frames=83 regions_loaded=9 anchor=[0, 0] seed=4242 cols=211 dirty=0 worst_frame_ms=286.7 pos=(255.49, 32.43, 99.40) crosshair=1 debug=1 debug_text_chars=141 mouse_captured=1
PLAY_FLUSH_OK seed=4242 file=res://cache/m4_play_seed/seed_4242/r_0_0.gdr flushes=1 dirty_after=0 (marker written; run-2 process must reload from disk)
PLAY_RELOAD_OK seed=4242 region(0,0)=disk dug1=(255, 31, 99) confirmed_AIR cross-process (next cell (256, 31, 99) is this run's LMB target)
INPUT_OK seed=4242 yaw_delta=+0.100000 pitch_delta=-0.900000 cam_track=OK walk_dist=1.00 walk_dir_dot=1.0000 dig=(256, 31, 99) grass->AIR esc_flips=2 capture_intent=ARMED engine_captured=0 (dummy headless server: 0 expected, real window: 1)
HUD_OK fps=145.2 frames=91 regions_loaded=9 anchor=[0, 0] seed=4242 cols=211 dirty=0 worst_frame_ms=315.0 pos=(255.49, 32.43, 99.40) crosshair=1 debug=1 debug_text_chars=141 mouse_captured=1
PLAY_SAVE_OK seed=4242 file=res://cache/m4_play_seed/seed_4242/r_1_0.gdr flushes=1 dirty_after=0 reload_proved_in_this_process=PLAY_RELOAD_OK
```
Windowed:
- terrain_capture pin **reproduced byte-identical 3x**: sha256 645ab564…26a46
  (M4 wiring = zero pixel drift on the default-scene render).
- hud_capture REV-2 (orchestrator steer 23:45: close-range + boundary-foolproof
  grain metric). The first hud shot at M3a2's probe distance measured
  uniq=1622 / change=2.38% — magnified NEAREST plateaus (~36 screen px per
  wall texel) fake a "textured" frame, so the pose was wrong for the metric.
  tests/hud_capture.gd is now a 4-pose battery that computes the metric
  IN-ENGINE (unique RGB colors + horizontal adjacent change rate over the
  real render), picks the best PASSING aim-valid pose, re-warms, fires, and
  then grabs a same-run no-HUD reference. Battery output:
  ```
  POSE_METRICS A_base16 uniq=1622 change=2.38% score=0.811 aim_ok=true block=dirt
  POSE_METRICS B_wall3  uniq=1164 change=1.77% score=0.582 aim_ok=true block=stone
  POSE_METRICS C_bank5  uniq=6787 change=27.50% score=3.394 aim_ok=true block=stone
  POSE_METRICS D_wide7  uniq=7026 change=27.32% score=3.513 aim_ok=true block=stone
  POSE_PICK D_wide7 score=3.513
  CAPTURE_OK res://artifacts/hud_capture.png size=2560x1440 bytes=1147805 sha256=4770f4cbec9981c2dc5dfd590dc7fef3018436126780e84f179e545e049fe9bd
  CAPTURE_HUD pose=D_wide7 fps=120.0 regions=9 worst_frame_ms=278.4 highlight_cell=(204,51,41) block=stone crosshair_luma_delta=0.464 debug_chars=141 mouse_captured=true
  CAPTURE_GRAIN uniq=7021 change=27.32% threshold=uniq>2000 or change>10.0 PASS
  NOHUD_OK res://cache/hud_nohud.png bytes=1027894 sha256=3710b8d7cebfdd35a395f32a679de593aed02879179338b6883f697fc355a2ac hud_off=true
  ```
  D_wide7 = eye (204.3, 51.2, 41.4), yaw -93, pitch -12, ~7.4 blocks from the
  bank: wall texel lands at ~8 screen px, which maximizes adjacent-change and
  shows many atlas tiles + several face orientations at once (PASSES BOTH
  legs; the ~7-block range is the sweet spot, not a panorama — grain fully
  legible: you can pick out individual speckles on the bank faces).
  Stdlib-python re-decode of the saved PNG reproduces the metric EXACTLY
  (uniq=7021, change=27.32%). HUD proof vs the same-run no-HUD frame:
  crosshair 13x13 28.4% px changed / panel TL 9.2% / aim-ring 61x61 2.5%
  (16-alpha highlight ink), control zones meandiff 0.00–0.24 (water shimmer
  phase only). Vision self-audit confirmed crosshair+debug-panel present; its
  "flat fills / no highlight / 40px pillarbox bars" claims are the lane's
  habitual confabulation (6th occurrence) — refuted by the 27.3% change
  rate, the aim-ring delta, and edge-column luma 145–149 (bars would be 0).
  NOTE: hud_capture.png is now RGBA8-colortype PNG (larger bytes; the
  gate converts the RGB8 viewport texture deterministically).
- legacy movie pin: `MOVIE_OK ticks=661 walk_frames=600 end_pos=(96.884, 61.851, 66.559)` ✓ —
  millimeter-identical to the M2/M3b pin (AVI pixels change with textures, motion pins hold).
  movie_legacy_m4.avi, 29 MB.
- NEW 30 s streamed movie with HUD on: `MOVIE_M4_CHECK tick=360 settled=1 regions=9 cols=217` then
  `MOVIE_OK ticks=1800 frames_target=900 end_pos=(76.301, 57.851, 64.699) seed=1337 settled=true stream=(regions=9 gen=9 disk=0 worst_frame_ms=252.8 worst_gen_ms=185.5)`
  — walks the streamed corridor with HUD on; player floats ~1 s at boot (boot-hold), then
  settles and the scripted walk descends from the y=62.45 spawn to the y~57.9 corridor.
  movie_m4.avi, 85 MB. NOTE: end_pos here is pose-deterministic but streaming-timing-soft
  (worst_frame drifts run to run); this first HEAD-verified value is the pin M5 should match.
- Movie DELIVERABLES: the raw Godot AVIs (29 + 85 MB) exceed the board's
  25 MB attach cap, so h264 re-encodes ship in `demos/` (crf 19, identical
  frames, voxel content compresses hard): `demos/m4_legacy_walk.mp4` 6.9 MB
  (sha a94f7060…) and `demos/m4_streamed_walk_hud.mp4` 6.1 MB (sha 61044bee…)
  — committed here AND attached to the card (media also carries hud_capture
  png 4770f4cb + nohud png 3710b8d7). The raw Godot AVIs (372ce5e4 / 4a251076)
  exceed the board's cap and were copied to the human drop zone
  `C:/Users/Mike6/source/voxelgodot/demos/movie_legacy_m4.avi` +
  `movie_m4.avi` (alongside m2_walkthrough.avi).

## PIN HOUSEKEEPING (important for M5 sweeps)

- **stream_capture fbe42e57 is STALE** — it predates the M3a2 grain atlas
  (script created at M3b `6ae2437`, atlas swapped in `28e40cd` after; M3a2
  re-pinned terrain only). Current-tree value: sha 3993b8f9… (bytes 1741337);
  a second run produced bb96eeb1 (1741338 bytes) but **exact pixel diff = 2
  channel-bits of 11,059,200 px** — GPU/shader-cache noise, geometry
  identical (audit: zero structural column-diff spikes, stone patch grain
  sd 32.8). Treat ±2 channel-bits as this gate's noise floor; judge by the
  pixel audit, not raw sha. `artifacts/stream_capture.png` in-repo now = 3993b8f9.
- persist gate prints BOTH `PERSIST_SAVE_OK` (run1) and `PERSIST_OK` (run2);
  master 6936b538 unchanged.

## GOTCHAS LEARNED (M4 additions to the skill)

1. **Boot entombment is REAL**: internal-drive player free-falls at 18 m/s²
   while boot regions gen; when the chunk's collision lands around them they
   end up buried inside solid stone (measured y=27.4 under a y=32 floor,
   move_and_slide never resolves). External-drive test drivers never see it
   (they pin velocity themselves). Fix shipped: `player_held_by_stream` +
   `_hold_tick()` in world_root — physics off + position pin at spawn until a
   downward ground ray (mask 1, **exclude own RID** — the capsule shares
   layer 1) hits, then release with zeroed velocity. Shipped game floats 1–2 s
   at boot; verified via `cache/probe_*` throwaways + real-scene boot probe
   (SCENE_BOOT_OK: releases and lands at legacy corridor height 61.85).
2. **set_physics_process(false) before tree entry does not stick** reliably
   around deferred `_ready` — arm the hold inside WorldRoot's own first
   `_physics_process` tick, and pin position each held frame as belt+braces.
3. **Headless cannot MOUSE_MODE_CAPTURED** (dummy driver). Gate game logic on
   the intent flag; assert `captured_engine()==true` only in real windows.
4. **4.7 removed `Window.WINDOW_MODE_*`**: borderless is a MEMBER
   (`win.borderless = true`) — legacy pins already used it; the enum form
   silently parse-errors at RUN load (and a failed scene script leaves an
   empty window that hangs until timeout — always grep window gate logs).
5. **DDA vs physics cell attribution differ at face boundaries**
   (first-enter vs point-in-cell): M3a2's probe says STONE for the bank face
   the HUD DDA says is DIRT. Don't assert specific cell ids on ray results
   across walkers; assert "in GROUND_IDS" + print the name.
6. `Node.is_physics_process()` doesn't exist — it's `is_physics_processing()`.
7. SceneTree `--script` mode: no `add_child` on self (not a Node) — use
   `root.add_child(...)`; `change_scene_to_file` evicts root children (kills
   your driver Tick) — instantiate the scene instead.
8. **Image enum is in the 4.7 rebuild family too**: `Image.FMT_*` is GONE —
   classref says `Image.FORMAT_RGB8 / FORMAT_RGBA8 / ...` (curl the XML, grep
   FORMAT_). And the windowed viewport texture's `get_image()` returns **RGB8
   (3 B/px)** — the first battery attempt died with `Out of bounds get index
   '11059200'` (= 2560*1440*3) on a 4-byte stride math. Fix:
   `img.convert(Image.FORMAT_RGBA8)` before `get_data()` byte loops. Also:
   SCRIPT ERRORs in `_process` do NOT stop the frame loop — a throwing probe
   re-fires every frame and spams the log until the watchdog; grep window
   gate logs for "SCRIPT ERROR" before trusting runtimes.

## WHAT'S LEFT FOR M5

- Player position persistence (world saves; spawn resets — the obvious next
  card: a `player.json`/meta file next to the seed dir, plus bed/spawn block).
- Block selection (1-7 keys / hotbar) — RMB currently hardcodes STONE.
- Pause menu + options (mouse_sensitivity is an @export already; no UI writes it).
- Real export path: install export templates once and ship `--export-release`
  windows exe (~1 GB templates; deliberately skipped in M4 per card).
- Water flow/lava, mining progress (instant break today), audio, day/night,
  achievement-ish objectives; velocity prefetch (M3b stretch, still undone).
- Consider re-rendering the stream_capture pin once, canonically, OR keeping
  the structural pixel audit as the actual gate (it survived a 1-load-frame
  shift; raw sha didn't).
