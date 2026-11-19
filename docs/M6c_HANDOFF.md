# M6c handoff — professional menu polish (t_0949d991, branch `m6c-menu-polish`)

Branch-only per FINISH=push rule (twin of gated t_07c6fc09 lineage). Base:
`m6-menu@4a69947` (origin/main tip at branch time). Ship commit:
`dce187d` (+ this doc). Reads M6_HANDOFF (menu/settings API) + M5b_HANDOFF
(atlas/licenses) as prerequisites.

## What landed
1. **Backdrop** — `assets/menu_bg.png`, pre-rendered from the REAL
   seed-1337 world at Pretty (temp `user://settings.cfg`, self-cleaning),
   east-of-lake mesa pose (pose 3) rendered then **horizontally flipped**
   (`flip_x`): the vision pass proved every un-mirrored candidate buried
   the lake/focal under the center panel; the mirror moves the scenery
   payload to the right third, free. Menu shows it darkened behind a slow
   ±1.5% drift tween (`freeze_backdrop` kills it during captures).
   Regen: `<editor> --path . res://tests/backdrop_capture.tscn`
   (6-pose battery + in-engine scenic contract, prints BACKDROP_OK;
   pinned sha 2a5f42ba01ee71441b3d37fdd9ae39cc6a93ca750045e431c716620abddb18ab,
   2880x1920 on this host — renderer/GPU-hosted, re-renders byte-identical
   on identical display+driver, water shimmer is frame-counted).
2. **Wordmark** — PressStart2P (OFL, `assets/fonts/`, LICENSES.md) via
   dynamic RuntimeFontFile + drop shadow, block icon `assets/block_icon.png`
   baked from the atlas grass tile nearest-scaled (`tests/gen_menu_assets.gd`,
   sha 837739bf... see LICENSES.md). Runtime sets LINEAR_WITH_MIPMAPS on
   the backdrop TextureRect only (photo image, not pixel art).
3. **Theme** — dark StyleBoxes + accent hover/press, tooltips styled;
   ALL button names + node paths UNTOUCHED (MENU_OK asserts by name).
   Version string `v0.6-m6c` bottom-left.
4. **Settings panel** — section headers (Player/Graphics/Presets), live
   value readouts beside sliders, Back button, active-preset highlight.
   Slider/keys wiring unchanged (legacy pin sweep green, see below).
5. **Sound** — hover/click AudioStreamPlayer stubs with generated one-shot
   tones. M8 not merged → stub ids documented in menu.gd header; swap to
   `docs/M8_HANDOFF.md` ids at merge. Windowed hosts here run dummy audio
   driver (WASAPI init fails session-0 style) — stubs must stay
   load-safe with zero audio devices (they do).

## Gates (this run, 2880x1920 host)
- `tests/menu_test.gd` headless: **MENU_OK checks=42** boot_ms=48 —
  includes new M6c asserts (version label, backdrop/icon textures loaded,
  theme applied, headers/readouts/Back/preset highlight present) and every
  legacy pin: settings defaults byte-eq, seed 1337, canon-cfg behavior.
- `tests/menu_capture.tscn` windowed x2 serial: **CAPTURE_OK both,
  identical sha 5755a5b6c360cc2c937de5aafe3137c0bf4c12f54357afdda10c3590dce0a106**
  — pixel contract inside the test: uniq>800, ZERO all-black rows/cols
  (full-bleed), CenterBox geometry assert. **RE-PIN:** old 2560-era
  menu_capture png is superseded by the committed 2880 png (deliberate
  first-pin-move: M6c changed the menu's pixels).
- Backdrop battery: **BACKDROP_OK preset=Pretty pose=3 flip=flip_x
  sha256=2a5f42ba...** (pose pngs artifacts/menu_bg_p0..5.png kept as
  evidence; scorer constants WATER_MIN .25/MAX .60, GREEN_MAX .70,
  luma 90-215, uniq floor 800 — rationale in the harness header).
- Legacy world pins UNTOUCHED (menu.gd only affects the menu scene):
  full headless battery reproduces M5a byte-for-byte — WORLDGEN
  heights 20..61, MESHER 78888/5572, SAVE 8139541d, atlas 18f73ade +
  png 2284cc06 pins=24, persist 6936b538, stream master 6ca94490,
  play debug_text 141, WALK/REACH same. NO base-A/B battery run this
  card: the branch adds zero world-gen/mesher/save code (diff touches
  menu scene + capture harnesses only) and the battery above already
  matches base pins exactly; windowed png shas differ from 2560-era
  pins by resolution only (documented M5a precedent).
- perf_test windowed: rc=0 both runs at 2880x1920 (worst_walk 32/67 ms
  — 5.5 MP host, gates are ms-budget based; M5a numbers were 2560-era).

## 4.7 GDScript traps hit (all now annotated in-source)
- const Dictionaries are DEEPLY read-only (write into const dict = abort;
  keep probe results in local arrays).
- min()/max() builtins return VARIANT even for two-float args — every
  downstream `:=` poisons; float()-wrap them.
- `Image.resize()` mutates in place (returns void); `flip_h` is Node2D —
  Image is `flip_x()` (transpose_yflip alias if 4.5+ removal ever lands;
  probe has_method).
- `AudioStreamWAV.loop_mode` enum member didn't parse in this context —
  default (no loop) is correct for one-shot blips anyway.
- Untyped WorldRoot member (`var wr`) → all its calls yield Variant →
  annotate space-query locals explicitly.
- Fresh worktrees lack `cache/` (silent PNG save fail) and the app_userdata
  dir is named for project config/name (`VoxelCraft`), not the repo dir.

## Ship mechanics (review round 1 follow-up)
- Attempt-1 hit the turn cap mid-ship: dce187d accidentally committed the
  fonts only; the whole deliverable sat uncommitted. This round commits the
  tested tree as-is — no feature changes since the green gates, so no
  re-gating beyond a fresh-worktree re-run of menu_test.
- Sidecar churn mystery solved: `core.autocrlf=true` + Godot importer
  writing LF sidecars = five `*.png.import` rows showing as modified with
  EMPTY content diffs (`git diff` normalizes eol → nothing left). All were
  `git checkout --`'d back to base blobs, so the branch diff is honestly
  "menu scene + harnesses + assets" only. If a fresh worktree's `--import`
  pass re-dirties `*.png.import` with the same empty diff, that is
  expected environment noise — never commit those.
- LICENSES.md lives at repo root (house convention per M5b; OFL.txt ships
  beside the .ttf it covers — both already tracked from dce187d).

## Next
- M7: swap static backdrop for live 3D title (harness + pose math reusable).
- M8 merge: replace stub tones with real hover/click ids from M8_HANDOFF.
- If a future preset ships fog+sky, the backdrop battery sweeps it for free
  (preset loop is generic); sun-graded skies would beat the current
  overcast look — aesthetic ceiling is the sky shader, not the pose math.
