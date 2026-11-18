# M6 HANDOFF — Main menu + settings (task t_ee253a23, branch `m6-menu`)

Branch base: `origin/main @ 634a5d7`. Commits: `7c5ab54` (M6a menu UI +
SettingsStore + main_scene swap) then `13adc85` (M6b ESC-save-to-menu +
settings consumers + play_test re-pin), then this docs commit. Twin of the
gated card t_07c6fc09 — orchestrator merges ONE; the other rebases.

## WHAT SHIPPED

- **Boot = `res://scenes/menu.tscn`** (`project.godot run/main_scene` — the
  ONE line changed there, AGENTS flag: any branch that assumed world.tscn
  boots by default now boots the menu; every gate passes an explicit scene,
  so pinned runs never felt it. `[autoload]` untouched, zero added.)
- Menu (all UI **built in code**, node names = the headless assert surface,
  see `scripts/menu.gd` header): title `GoDot`, Single Player, Multiplayer
  (**disabled, tooltip "coming later", ZERO networking code** — roadmap
  button only), Settings, Quit.
- Single Player: seed `LineEdit` (default **1337** = `WorldConfig.DEFAULT_SEED`,
  sanitized to int64 digits) + saved-worlds `ItemList` fed by
  `SettingsStore.list_world_saves()` (scans `WorldConfig.save_root` for
  `seed_<N>/` dirs with `.gdr` counts — machine state, `[]` allowed).
  Start -> `WorldConfig.set_world(seed)` -> deferred `change_scene_to_file`
  to world.tscn.
- Settings (persist on release, no Apply button): `user://settings.cfg`
  ConfigFile via **`SettingsStore` statics** (same pattern as WorldConfig —
  deliberate, keeps project.godot stable for parallel branches).
- GRAPHICS cluster: textures ON/OFF (OFF = shared-material `albedo_texture`
  swapped to null -> vertex color alone paints flat `BLOCKS.PALETTE` —
  mesh arrays/collision hashes NEVER change), fog toggle+density, sky
  toggle (OFF = deterministic 1x32 two-color gradient panorama in
  `WorldRoot._flat_sky()`), presets **Fast | Balanced | Pretty** (merge
  graphics/view keys only; window/player untouched).
- **ESC in-game is now TWO-STEP**: captured -> release mouse (pure M4);
  released -> `WorldRoot.return_to_menu()` = flush-save through the
  PROVEN `flush_dirty()` path (same seed-scoped dirs, prints
  `MENU_RETURN_FLUSH`) then scene-switch to the menu. The quit-to-save
  promise survives: WM_CLOSE/Alt+F4 and PREDELETE still flush at real
  quit, and the ESC-to-menu path runs the identical call first.
  Re-arm capture with left click (unchanged). Player mounted bare
  (unit harnesses without a WorldRoot parent) keeps the old M4 ESC flip.
- Settings consumers (player.gd sensitivity/fov, world_root.gd
  view_distance/fog/sky/textures/fullscreen): all gate on
  `SettingsStore.file_loaded()` — **NO settings.cfg present => the whole
  block is skipped and every legacy pin executes pre-M6 code verbatim**
  (verified by full sweep below, host with no file present).

## SEED MECHANISM = THE M7+ / SAVES CONTRACT (stable API)

1. Menu: `WorldConfig.set_world(seed)` (process-global statics, no autoload);
   `world_seed`/`save_root` **exports on WorldRoot still WIN when explicitly
   set** (0/"" = defer) — every existing gate keeps its isolation dirs.
2. World identity resolves once in `WorldRoot._ready`
   (`_cfg_seed`/`_save_base`); RegionIO paths stay `.../seed_<N>/r_x_z.gdr`.
   GDR1 format UNTOUCHED (play run-2 reloaded run-1's file byte-compat, below).
3. M7 loading screen: hook WorldRoot `boot_fill_done` / `stream_progress()`
   (`PERF_BOOT` line already proves first-render ms); the menu hands the seed
   through WorldConfig ONLY — do not add new channels.
4. Return-to-menu flush: `MENU_RETURN_FLUSH flushes=.. seed=.. dirty_left=0`
   is the durable-save proof; `list_world_saves()` is the resume-list helper.

## SETTINGS KEYS (user://settings.cfg — M7/M8 EXTEND, DON'T RENAME)

| key | type | default | consumer |
|---|---|---|---|
| player/mouse_sensitivity | float | 0.0025 | player.gd (export default = same) |
| player/fov | float | 75.0 | player Camera3D (export default = same) |
| player/view_distance_blocks | float | 0.0 (=unlimited) | world_root mesh_radius_blocks (export wins) |
| window/fullscreen | bool | false | DisplayServer (headless early-return) |
| graphics/textures | bool | **true** (= TEXTURE_OK pin) | world_root shared mats |
| graphics/fog | bool | false (legacy env had NO fog = pin) | Environment.fog_* |
| graphics/fog_density | float | 0.004 | Environment.fog_density |
| graphics/sky | bool | true | env.sky (false = _flat_sky) |

Defaults ARE the no-file legacy state on purpose. M8 volume keys: add
`audio/*` rows to `SettingsStore.DEFAULTS` + one `_add_slider_row` call —
no other plumbing needed. `current()` refreshes per process; re-entry
(menu -> world again) re-syncs materials live (`_sync_gfx_materials`).
Pin sweeps must run with **no canonical settings.cfg** (menu_test round-trips
through `user://menu_test_roundtrip.cfg` + deletes it, and asserts
canon-untouched).

## GATE RESULTS (this tree, this host: 2560x1440 session, 5060 Ti display GPU)

NEW M6 gates:
- headless `tests/menu_test.gd`: `MENU_OK checks=28 boot_ms=8 mp_disabled=1
  seed_default=1337 settings_roundtrip=EQ missing_file_empty=1
  boot_budget=500 saves_listed=1 canon_cfg_untouched=0 textures_default_on=1`
  (+ `MENU_BOOT_MS=8`)
- windowed `tests/menu_capture.tscn`: `MENU_BOOT_MS=10` +
  `CAPTURE_OK res://artifacts/menu_capture.png size=2560x1440 bytes=29160
  sha256=7dfd114b117aac52cc0d00e0ace88784e93e5733ca8d55a3b947f03d7b3c26cb`
  (committed with `-f` + sidecar per house convention; pixel-verified
  full-bleed navy #0d0f17 field, title/4 buttons centered, Multiplayer dim,
  zero black rows/cols — a pure-python PNG decode beat eyeballing: the
  "pillarbox bars" a vision pass saw on this png do not exist in its pixels).
  **HARNESS HISTORY (why this gate exists):** the FIRST capture shipped a
  14 KB all-gray frame — empty UI. Root cause: the harness `add_child`'ed
  the menu under a bare Node2D, and a Control whose parent is not a
  Control/Container NEVER gets the engine's viewport auto-resize: anchors
  collapsed to 0x0 and every widget landed at negative (off-screen)
  coords. Headless MENU_OK was green the whole time — asserts cannot see
  paint. Fix = `menu.gd _process` syncs `size` to the viewport rect when
  unparented (safety net for BOTH harness and any host that misses the
  window-resize event; the main-scene boot path was already engine-sized)
  + `menu_capture.gd` now hard-asserts geometry (CenterBox >= 400 px wide,
  button y inside menu rect) BEFORE saving the png, so a collapsed-UI
  regression fails the gate instead of shipping gray paint. The earlier
  259f6f0b… png in e1a1957/2bc93df history is superseded by 7dfd114b.
- `MENU_BOOT_MS <= 500` budget: 7-9 ms observed (menu adds ~0.5 s of slack,
  real work is world boot after Start).

LEGACY PIN SWEEP — every byte-identical pin UNMOVED (no settings.cfg present):
- headless singles: SMOKE_OK 4.7.2-stable; WORLDGEN cols=65536; MESHER
  tris=78888 ratio=14.9x; SAVE_OK hash=8139541d…7a57 + W4 fails=0;
  WALK dx=25.71 ticks=358; REACH det_ab=0.0000000000 det_cd=0.0000482525
  ticks=1384 overlaps=0; TEXTURE atlas=18f73ade…83d5 png=2284cc06…a34a
  pins=24 grain_sd=19.0..33.3  (all = M5a/M4 pinned values EXACT)
- bucket probe: stream master old==new `6ca94490…5043`
- persist x2: master `6936b538…e7d2` both runs, mismatches=0
- stream x2: run1 `STREAM_RUN1_OK master=6ca94490…5043 gen=12 disk=0`,
  run2 `STREAM_OK mismatches=0` same master, gen=11 disk=1 (as M5a)
- terrain capture --force-serial: `645ab564…26a46` = M4 pin = committed
  blob, **byte-identical**
- stream capture: `3993b8f9…28bc1` bytes=1741337 **byte-identical**
- movie_walk: `MOVIE_OK ticks=661 walk_frames=600 end_pos=(96.884, 61.851,
  66.559)` mm-exact; movie_m4: `MOVIE_M4_CHECK tick=360 settled=1 regions=9
  cols=217` + `MOVIE_OK ticks=1800 end_pos=(77.553, 59.419, 64.447)` = M5a
- windowed perf x2 (production threaded, timing fields drift by design):
  run1 `PERF_OK boot_playable_ms=275 worst_walk_frame_ms=12 steady_fps=118`
  end=(102.42,61.85,64.50) (cm-exact); run2 `PERF_OK boot_playable_ms=156
  worst=36 steady=113` + `PERF_OK_DISK_PATH regions=9 gen=0 disk=9` same end.
- hud capture x2: NOHUD `3710b8d7…a2ac` **byte-identical both runs**;
  CAPTURE_HUD metric fields identical every run (highlight_cell=(204,51,41)
  block=stone crosshair_luma_delta=0.464 debug_chars=141 mouse_captured=true).
  **KNOWN-UNSTABLE, NOT AN M6 REGRESSION**: artifacts/hud_capture.png carries
  the live debug panel (fps/worst-frame TEXT) so its png sha moved across two
  back-to-back runs on THIS tree (`e23b14bb…` then `d077b181…`; M5a's
  committed 49a60b7a… was one lucky 120.0 render — M5a's own audit already
  called it "this branch's re-pin"). Working copy restored to the committed
  blob; the byte-identity anchor for HUD pixels = NOHUD + the metric fields.
  The stream_hashes_run*.txt in-repo copies likewise kept as-is: my regen
  differed ONLY in the trailing `run_stats` worst-frame timing field
  (301.0 -> 307.2), all hash rows + master byte-equal.

play_test RE-PIN (honest touch — the ESC recapture leg is REPLACED by the
M6 menu-return leg; diff proof below). Fresh-process pair, cache wiped first:
```
run1: MENU_RETURN_FLUSH flushes=1 seed=4242 dirty_left=0 regions=9
      INPUT_OK seed=4242 yaw_delta=+0.100000 pitch_delta=-0.900000 cam_track=OK
        walk_dist=1.00 walk_dir_dot=1.0000 dig=(255, 31, 99) grass->AIR
        esc_release=1 esc_menu_return=1 capture_intent=RELEASED(menu-return)
        engine_captured=0 (...)
      HUD_OK ... cols=211 pos=(255.49, 32.43, 99.40) debug_text_chars=141
        mouse_captured=0
      PLAY_FLUSH_OK file=res://cache/m4_play_seed/seed_4242/r_0_0.gdr flushes=1
run2: PLAY_RELOAD_OK dug1=(255, 31, 99) confirmed_AIR cross-process
      (OLD GDR1 bytes load fine through the new flush path)
      MENU_RETURN_FLUSH flushes=1 seed=4242 dirty_left=0 regions=9
      PLAY_SAVE_OK file=.../r_1_0.gdr flushes=1
```
OLD vs NEW diff on the touched fields only:
- `esc_flips=2 capture_intent=ARMED`  ->  `esc_release=1 esc_menu_return=1
  capture_intent=RELEASED(menu-return)` (second ESC now saves+menus instead
  of re-capturing; `mouse_captured=1` -> `=0` in HUD_OK, report runs on menu)
- `var n = wr.flush_dirty()` in the report -> reads the MENU_RETURN flush
  counter (phase 9 asserts `flushes>=1 && dirty==0` BEFORE reporting)
- EVERY deterministic field byte-equal to the M5a pins: cols=211,
  pos=(255.49, 32.43, 99.40), debug_text_chars=141, yaw/pitch deltas,
  walk vectors, dig cells (255/256 corridor), seed scoping, PLAY_RELOAD_OK.

## HOW TO RUN (M6 additions; rest unchanged from M5a doc)

```
G=<editor console exe>; cd repo
$G --headless --path . --import
... M5a matrix ...
$G --headless --path . --script res://tests/menu_test.gd    # MENU_OK
$G --path . res://tests/menu_capture.tscn                    # menu CAPTURE_OK + MENU_BOOT_MS
$G --headless --path . --script res://tests/play_test.gd    # x2 (ESC-to-menu flow, wipe cache/m4_play_seed first)
```
No --fixed-fps for perf (wall-clock gate). Windowed pins compare on the
2560x1440 host display — same as all M4/M5a pins were made.

## MERGE NOTES / PARALLELISM

- **M5b-textures (t_fce6fe67)** touches `scripts/mesher.gd` +
  `scripts/textures_atlas.gd`; M6 touches `world_root.gd` material blocks
  (`_mat_opaque/_mat_water` + `_sync_gfx_materials`). TexturesAtlas.texture()
  stays THE atlas call in both, so a merge is line-conflict-level, not
  semantic. If M5b lands first: `_gfx_textures_on()` swap must be re-applied
  to whatever material construction M5b introduces, and
  `texture_test/TEXTURE_OK` atlas hash will move for BOTH branches.
- Menu/settings UI exists ONLY on main scene; in-game pause menu is NOT in
  M6 scope (M9/M10 territory: ESC releases, second ESC leaves to menu — if
  a later milestone wants an in-game settings screen, reuse
  `SettingsPanel` building blocks in `scripts/menu.gd`).
- Fullscreen setting + windowed capture gates: with a settings.cfg that has
  `window/fullscreen=true`, windowed capture scripts still work (borderless
  overrides mode at _ready AFTER apply; pixel = viewport texture) — but pin
  sweeps run no-file anyway. Documented so nobody debugs a ghost.
- Launcher `scripts/play.bat` / `play.bat` unchanged: they run `--path`
  with no scene = main_scene driven = menu now. Human smoke on merge:
  double-click play.bat -> menu -> Start 1337 -> walk 10 s -> ESC -> walk
  again (left click re-arms) -> ESC -> menu -> Single Player shows
  "seed 1337 - 2 region file(s)" -> Settings -> Pretty -> Start; flat
  textures = Fast preset visual; Quit from menu.

## KNOWN GAPS / DELIBERATE NON-GOALS

- Multiplayer button: label only, zero networking (per spec).
- Save RESUME is seed-level only (Start loads whatever .gdr files exist for
  that seed): no player position saved yet — M7 owns player persistence;
  `MENU_START seed=` print + WorldConfig pair is its entry point.
- No settings import/export UI, no key rebinding UI (M8+ candidates).
- `graphics/fog_density` slider range 0.0002..0.012 is UI taste; presets
  own the recommended values.
