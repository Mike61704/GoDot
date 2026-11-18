# M5a HANDOFF — streaming performance: boot-to-playable fast, no 1 fps world-load

Branch `m5a-perf` (base `main@356259a`, M4). NOT merged — orchestrator audits.
Verdict up front: Mike's playtest complaint ("1 fps until the entire world
loaded", worst_frame ~278–351 ms, boot ~2600 ms) is dead. Cold-boot first
rendered gameplay frame **282 ms**, warm (disk) boot **125 ms**, worst walk
frame **17–26 ms** while streaming 350–400 columns/5 s at **113–115 fps**.
All legacy pins byte-identical, including the two masters that briefly
diverged (mechanism found and re-matched exactly — see DETERMINISM).

## ROOT CAUSE (measured, not guessed)

Two independent killers, both fixed:

1. **Boot serial keep-alive**: a pre-M5a serial "build a few columns every
   tick to keep the world alive" loop ran ALONGSIDE the boot hold; with the
   pool full it always fired, stacking 6–7 main-thread column builds per
   tick on top of everything (~230 ms/tick floor). Removed; threaded mode is
   dispatch-only now, with a pool-stall breaker (`TASK_STUCK`, 8 s).
2. **Server-object churn on worker threads**: column tasks built ArrayMesh×5
   + `create_trimesh_shape` INSIDE the worker. Applying those results cost
   96–210 ms per column on the main thread (measured via ASMLEG probes —
   that was the post-boot 1 fps), and RIDs created on dying pool threads
   raced engine teardown → ~50% of windowed runs hung at quit with
   "Unreferenced static string to 0" + PagedAllocator errors.

## THE FIX — pure-data worker protocol (Godot's documented contract)

Workers compute **data only**; ALL RenderingServer/PhysicsServer objects are
created on the main thread inside the assembly budget.

- `mesher.gd`: `build_chunk_arrays()` (pure: verts/normals/colors/uvs/indices
  per bucket) + thin `build_chunk_mesh()` commit wrapper kept byte-identical
  for legacy callers (mesher/texture pins untouched).
- `world_root.gd`: `build_column_arrays(rdata,cx,cz,nbrs)` = pure worker
  entry (`_col_task`); `commit_column_arrays(a)` = main-thread node/mesh/shape
  assembly; `_collide` shape built from faces via `ConcavePolygonShape3D.set_faces`
  (main thread, with the legacy PHYS_FLIP_WINDING sample rule replicated).
- Legacy serial path unchanged in shape: still goes through
  `build_column_geometry()`, now a thin wrapper: arrays → commit → readback.

### Tuning knobs (WorldRoot @export)
| knob | default | note |
|---|---|---|
| `col_worker_cap` | 16 | post-refactor economics: pure tasks are safe to over-dispatch; measured BEST (cap2 = only 215 cols/5 s; 16 = 353–408) |
| `gen_worker_cap` | 8 | region gen parallel |
| `assembly_budget_ms` | 5.0 | main-thread node assembly per tick; budget is checked BEFORE applying (a fat apply never blows the frame) |
| `stream_debug_prints` | false | routes all TEMP perf diagnostics (FLUSH/PHASES/ASM/SPIKE/TASK_STUCK/REG/DP/NOTIF…) through `_dbg()`; flip true mid-run to re-arm the audit trail |
| `--force-serial` (user arg) | — | windowed capture/movie discipline: forces the pre-M5a serial path so M4 pixel/motion pins hold; ALL capture gates must pass it |

## DETERMINISM — the quantization discovery (important for future geometry work)

The persist master `6936b538` pins are hashes of the arrays returned by
`build_column_geometry` — pre-M5a those came from **`surface_get_arrays()` on
committed chunk ArrayMeshes**, and the engine's mesh-commit **lossily
quantizes NORMAL (snorm) and COLOR (8-bit) per element** while VERTEX/INDEX
ride raw (verified: 24-column probe vs `baseline@356259a`, only n/c differ,
same element counts). Pure-array merging therefore diverged in all 24 columns
even though v/i and topology matched.
Fix = the single column-level commit readback reproduces the exact bytes
(quantization is element-wise and order-preserving). Any FUTURE change that
alters merge order, buckets, or readback count WILL move the persist/stream
masters — plan re-pins deliberately.

The legacy **bucket mis-sling** quirk (a water-only chunk's faces merging
into the opaque arrays) is REMOVED on this branch (follow-up card
t_5325e276, `build_column_arrays`: `to_water_bucket = (sf == 1)` always).
Surface 0 == opaque bucket is now an enforced invariant: water always sits
on solid (surface_height >= 1), so chunk 0 carries lake-bed faces and every
water column keeps an opaque surface — no column's water can ride the
opaque slot, the hashed sidecar, or the collision trimesh again. The masters
did NOT move: `tests/_bucket_probe.gd` replays the legacy side byte-exact
(6936b538 + 6ca94490 + all 30 tracked window rows) and shows every row
hashes identical under the clean rule — the mis-slung lakes (seed 1337
region (0,0): 11 columns at chunk bbox (0..14, 8..15); seed 4242: 16 cols
in region (0,0) + 18 in region (1,0)) sit outside both hash windows AND
outside every pinned capture frustum. Run the probe BEFORE touching merge
order, the bucket rule, or the readback shape: it predicts master moves.

## GATE RESULTS (final tree, verbatim)

HEADLESS (after diag-strip commit — full re-run, not inherited):
```
IMPORT exit=0; SMOKE_OK 4.7.2-stable
WORLDGEN_OK cols=65536 seed=1337 total_ms=1436 heights=20..61
MESHER_OK tris=78888 naive=1177044 ratio=14.9x water_tris=5572
SAVE_OK hash=8139541d...; W4_SAVE_OK fails=0
WALK_OK (exit 0)
WORLD_OK spawn=(77.50, 62.45, 64.50) cols=35; REACH_OK dist=24.41 det_ab=0.0000000000 det_cd=0.0000482525 ticks=1384 overlaps=0
TEXTURE_OK atlas=18f73ade... png=2284cc06... pins=24 grain_sd=19.0..33.3
PERSIST x2 procs: PERSIST_SAVE_OK / PERSIST_OK master=6936b53876544bb0f5b6f93312fc76bb7c62176f4ff0ef88ce5e604b66a0e7d2 (byte-identical to M4)
STREAM x2 procs (markers wiped first): RUN1 master=6ca944901959a7bf... gen=12 disk=0 seam 149/149 doubles_removed=1279; run2 STREAM_OK mismatches=0 master=6ca94490... disk_regions=1 gen=11 (same as M4)
PLAY x2 procs: INPUT_OK/PLAY_FLUSH (run1); PLAY_RELOAD_OK dug1=(255,31,99) AIR / PLAY_SAVE_OK / ESC (run2); both HUD_OK cols=211 pos=(255.49,32.43,99.40) debug_chars=141 (all deterministic fields identical to M4)
```
(Headless-serial worst_frame_ms printed inside stream/play lines drifted
279–328 → ~355–368 ms: the serial sidecar path now pays the commit+readback
it always quantized through, slightly heavier per column. Informational
field only, watchdogs unaffected; the PRODUCTION windowed path is threaded
and is the thing Mike felt.)

WINDOWED perf_test (real-time, NO --fixed-fps; two processes, cache wiped
before run1 only):
```
run1 (gen path): PERF run=gen1 thr_resolved=true hold=true patch_col=true
PERF_RING t=49 gen=9 disk=0 (first full boot ring — F3 snapshot)
PERF boot_playable_ms=282.5 worst_walk_frame_ms=17.1 steady_fps=113.5 frames=567 walk_s=5.00 regions=9 gen=9 disk=0 cols=353 worst_task=124.0 worst_gen=659.4 end=(102.42,61.85,64.50)
OVERLAY_OK mid: tick=2 loading=true pct=1 | finish: loading=false hold=false (consistent=1)
PERF_OK boot_playable_ms=282 worst_walk_frame_ms=17 steady_fps=113
run2 (disk path): PERF_RING t=4 gen=0 disk=9 ... end=(102.42,61.85,64.50)
OVERLAY_OK ...
PERF_OK boot_playable_ms=124 worst_walk_frame_ms=25 steady_fps=115
PERF_OK_DISK_PATH regions=9 gen=0 disk=9
```
Earlier A/B evidence pair (cap4/gen4): PERF_OK 312/37/56 (gen1) +
273/82/109 + PERF_OK_DISK_PATH (disk2) — knobs verified; production defaults
shipped at 16/8 (best measured). Exit protocol proof in both final runs:
`PERF_Z quit ... idle=true` within 2–5 drain ticks + `NOTIF_JOINED` at the
same tick — the quit-hang class is dead (data-only tasks never race teardown).

WINDOWED capture battery (all with ` -- --force-serial`):
```
capture_view: CAPTURE_OK terrain_capture.png sha256=645ab56470c20b10ba9f5d665b935a5891b557a5176e94769fbe4e0871b26a46  <-- M4 PIN BYTE-IDENTICAL
hud_capture: POSE_PICK D_wide7 score=3.515; CAPTURE_HUD fps=120.0 regions=9 worst_frame_ms=247.6 highlight_cell=(204,51,41) block=stone crosshair_luma_delta=0.464 debug_chars=141 mouse_captured=true; CAPTURE_GRAIN uniq=7023 change=27.32% PASS; NOHUD_OK sha256=3710b8d7cebfdd35a395f32a679de593aed02879179338b6883f697fc355a2ac <-- M4 EXACT
  hud_capture.png sha 49a60b7afb75ef1727cc6a42450cf72d57783908f2db79b99ade2e4a461b8076 (RE-PIN, see CAPTURES below)
stream_capture: CAPTURE_OK sha256=3993b8f97657cb254241be25ecd31638a1dc58fb1e218123058a8e3ef1528bc1 bytes=1741337 <-- M4 audited value EXACT
movie_walk (legacy asserting pin): MOVIE_OK ticks=661 walk_frames=600 end_pos=(96.884, 61.851, 66.559) <-- mm-identical to M4/M2
movie_m4: MOVIE_M4_CHECK tick=360 settled=1 regions=9 cols=217; MOVIE_OK ticks=1800 frames_target=900 end_pos=(77.553, 59.419, 64.447) seed=1337 settled=true  <-- end_pos MOVED (see DRIFT)
```

## DRIFT REPORT (what moved, what didn't, proof)

1. **terrain_capture 645ab564…26a46 — UNMOVED, byte-identical.**
2. **PERSIST 6936b538 / STREAM 6ca94490 masters — UNMOVED** after the
   quantization readback fix (git-ancestry: both trees descend
   `main@356259a`; per-column SHA probe showed 0 diffs in all 4 keys ×
   24 columns vs baseline before shipping).
3. **hud_capture.png RE-PINNED** 4770f4cb → 49a60b7a: ImageChops diff vs
   M4's attachment = ONE bbox (122,148)–(154,160) = 32×12 px — the F3
   debug panel's live "worst frame: NN.N ms" field (247.6 vs 278.4 —
   inherently timing-noisy; M4 itself could not re-reproduce its own
   sha there). World pixels, crosshair, vignette, HUD widgets, pose and
   aim ring: pixel-identical; nohud reference sha 3710b8d7 EXACT match.
   New png attached to this card per body clause.
4. **movie_m4 end_pos moved** (76.301,57.851,64.699) → (77.553,59.419,64.447):
   legitimate behavior change — two-phase boot alters which collision
   exists under the scripted walker when (streamed slice order changed).
   movie_m4 asserts motion sanity + settled, not exact pose (the ASSERTING
   legacy pin is movie_walk, mm-identical). Annotated here; re-pinned value
   = this run's (77.553, 59.419, 64.447).
5. headless-serial worst_frame_ms fields drift +~30 ms (informational, above).
6. Everything else: byte-identical or exact-match numbers.

## CAPTURE DISCIPLINE (M5a additions — read before touching captures)

- Windowed gameplay = THREADED (production). Windowed capture/movie gates =
  `--force-serial` (M4 serial ordering). Forgetting the flag makes capture
  pixel audits flaky (threaded apply order isn't deterministic run-to-run;
  world GEOMETRY is, mesh-apply TIMING isn't).
- hud_capture.png is a RUN-SOFT snapshot: the live F3 digits (fps,
  worst_frame) move every run — four runs across two trees produced four
  different hud shas, and the pixel diff is always confined to the debug
  text bbox (t_5325e276 measured: all delta>32 px inside (100,18)-(152,159)
  = fps line + worst-frame line). Cross-run assertions are the CAPTURE_HUD
  structural fields (pose D_wide7, highlight cell/block, debug_chars=141,
  crosshair luma, grain uniq/change PASS) plus the NOHUD world control
  3710b8d7…a2ac, which reproduces BYTE-EXACT on warm runs (t_5325e276: the
  FIRST run after --import drifted 5 px by ±1/255 = cold-rasterizer jitter;
  base-tree AND fixed-tree warm reruns both hit 3710b8d7 exactly — rerun
  warm before calling any hud/nohud drift a regression).
- perf_test samples boot via hold flags; the first 3 walk frames
  (PERF_GRACE) are boot catch-up debt (already counted in
  boot_playable_ms) and are excluded from worst_walk_frame_ms — printed,
  never silent. `_walk_done` freezes frame accounting so the driver's own
  flush/marker frames never poison the verdict.
- run2 disk proof is sampled at FIRST FULL RING (`PERF_RING t=4 gen=0
  disk=9` = M3b "F3 numbers at boot" semantics). End-of-walk outer-region
  generations (gen=0 at snapshot, gen=N later) are correct streaming.
- Two-run marker discipline: stream/play/persist keep marker files; the
  stream marker is TRACKED in the repo (`artifacts/stream_hashes_run1.txt`)
  — `rm` both run-files before a fresh 2-run pair or run-1 exits
  "run2 without run1's save file".

## BOOT UX (M5a scope items 1+2, as shipped)

- Two-phase boot: spawn-region column built synchronously in `_ready`
  (player never entombed), boot hold released when that's queryable
  (~tick 3, wall ~124–155 ms), surrounding ring = pure streaming after.
- Loading veil: ColorRect + "Generating world… NN%" built in code (HUD),
  driven from stream progress (cols applied / pending), fully hidden once
  `streaming_settled`. `OVERLAY_OK` assertion inside perf_test proves
  mid-boot loading=true AND finish loading=false in the same process —
  the veil can never appear in CAPTURE_OK frames (they run settled; and
  terrain/hud/stream captures are byte-identical to M4 anyway).
- F3 panel keys added/kept: worst_task_ms, worst_gen_ms, total_work_ms,
  plus restored `flushes`+`dirty` (their absence once watchdoged
  stream_test phase 3 — 4000 SCRIPT ERROR prints ≈ slow; if a legacy
  test watchdogs, GREP THE LOG FOR SCRIPT ERRORS BEFORE BLAMING PERF).

## INDEPENDENT RE-VERIFICATION + REPO HYGIENE (second worker, 11-18 ~12:25)

A fresh session re-ran the whole verdict on this tree with zero code changes —
the numbers below are ITS OWN measurements, not inherited from the tables above:

- WINDOWED perf_test x2 (cache/perf_seed* wiped before run1, both exit 0, no
  SCRIPT ERROR lines): run1 gen path
  `PERF_OK boot_playable_ms=348 worst_walk_frame_ms=16 steady_fps=117`
  (PERF_RING t=90 gen=9 disk=0, OVERLAY_OK mid tick=2 + finish loading=false,
  PERF_Z quit drain_ticks=1 idle=true, end=(102.42,61.85,64.50)); run2 disk path
  `PERF_OK boot_playable_ms=132 worst_walk_frame_ms=25 steady_fps=111` +
  `PERF_OK_DISK_PATH regions=9 gen=0 disk=9` (PERF_RING t=4, drain_ticks=4).
  Gate budgets (<=3000 / <=100 ms / >=30 fps) pass with a wide margin; the two
  boots also agreed on the walk end position to the centimetre.
- HEADLESS sweep all exit 0, pins byte-identical to the table above: WORLDGEN
  heights 20..61, MESHER tris=78888 ratio=14.9x, SAVE 8139541d + W4 fails=0,
  WALK ticks=358, WORLD_OK spawn=(77.50,62.45,64.50) + REACH_OK det_ab=0.0
  det_cd=0.0000482525 ticks=1384 overlaps=0, TEXTURE atlas 18f73ade pins=24
  grain_sd 19.0..33.3, PERSIST master 6936b538 x2 procs, STREAM master 6ca94490
  x2 procs (run1 gen=12 disk=0 / run2 gen=11 disk=1 mismatches=0), PLAY x2
  (cols=211 pos=(255.49,32.43,99.40) debug_text_chars=141 + PLAY_RELOAD_OK
  cross-process). Headless-serial worst_frame_ms read 302/338 ms this session
  (informational field; timing drifts run-to-run, budget unaffected).
- CAPTURE SHA AUDIT (sha256sum over the files run 18 rendered on this tree, not
  prose): terrain 645ab564…26a46 = M4 pin AND = main's committed blob; stream
  3993b8f9…28bc1 = same; hud 49a60b7a…8076 = this branch's re-pin AND = card
  attachment 16 byte-for-byte; nohud 3710b8d7…a2ac = M4 reference.
- REPO HYGIENE FIX (this commit): 30905fc silently deleted the pinned capture
  PNGs from artifacts/ (terrain/stream/mesher/player + their .import sidecars +
  .gitkeep) — against AGENTS.md "commit the PNG into artifacts/"; the pins then
  existed only as prose + untracked working files. Restored main's EXACT blobs
  (sha-verified identical to the M5a regenerations above). Net: artifacts/ on
  this branch == main except hud_capture.png (the sanctioned 49a60b7a re-pin)
  and the two tracked stream marker files.

## BUCKET CLEANUP (t_5325e276, branch `water-buckets`) — FULL SWEEP RE-VERIFICATION (11-18 ~14:35)

Base `main/m5a-perf @ 3a46eb0 + hygiene 6ac76b4`; the fix is one rule line
(`to_water_bucket = (sf == 1)`) + comments; probe `tests/_bucket_probe.gd`.
THE CARD ASKED FOR THREE DELIBERATE RE-PINS — ALL THREE TURNED OUT TO SURVIVE
INTACT (structural diff proof, two independent ways each: probe pre-sweep
prediction + live gate reproduction):

- **PERSIST 6936b538 — UNMOVED.** Probe: 24/24 window rows old==new.
  Live: `PERSIST_SAVE_OK cols=24 master=6936b538…e7d2` + 2nd proc
  `PERSIST_OK … mismatches=0` same master.
- **STREAM 6ca94490 — UNMOVED.** Probe: 6/6 rows (incl. in-world seam
  equivalences) old==new and the legacy side reproduces the tracked
  run1/run2 file rows + master EXACTLY. Live: run1 `STREAM_RUN1_OK
  master=6ca94490…5043` gen=12 disk=0, run2 `STREAM_OK … mismatches=0`
  same master, gen=11 disk=1; `STREAM_RELOAD_MATCH west3=5ef436b2…a14c`
  in both procs; run2 marker file byte-identical to main's at HEAD
  (run1 file: only the run_stats timing line moved, 361.6→301.0).
- **terrain_capture 645ab564 — UNMOVED BYTE-EXACT** (`CAPTURE_OK` on the
  fixed tree; attribution: probe full-region scans show the 11 mis-slung
  columns of seed 1337 region (0,0) sit at chunk bbox (0..14, 8..15) =
  world z>=128, entirely outside the STAND-frustum ground window).
  stream_capture 3993b8f9 likewise BYTE-EXACT (region (1,0)'s lakes
  empirically contribute zero pixels). hud 49a60b7a: see CAPTURE
  DISCIPLINE — digits-only drift by design; NOHUD world control hit
  3710b8d7 BYTE-EXACT twice on the fixed tree (warm), and a base-tree
  control run in the same session also hit 3710b8d7 — the split moved
  ZERO world pixels in every pinned frame.
- Headless battery all byte-identical (SMOKE 4.7.2, WORLDGEN 20..61,
  MESHER 78888/14.9x/water 5572, SAVE 8139541d/302212B, W4 fails=0,
  WALK 358, WORLD/REACH/TEXTURE pins equal, det_cd=0.0000482525).
- PLAY x2: cols=211 pos=(255.49, 32.43, 99.40) chars=141 + PLAY_RELOAD_OK.
- WINDOWED perf x2 (threaded production): run1 `PERF_OK 307/14/115`
  end=(102.42,61.85,64.50) cm-exact; run2 `PERF_OK 139/33/111` +
  PERF_OK_DISK_PATH. Nuance this card adds to the M5a claim: the run2
  walk-end agreed to the cm THERE but is SOFT (~40 cm drift measured here)
  — threaded apply order, gen-path end remains the asserted one.
  OVERLAY_OK mid+finish both runs; boot hold + drain verified (PERF_Z).
- MOVIES (`--force-serial`): movie_walk `MOVIE_OK ticks=661
  end_pos=(96.884, 61.851, 66.559)` (mm-exact legacy assert); movie_m4
  `MOVIE_OK ticks=1800 end_pos=(77.553, 59.419, 64.447)` = M5a value.

Semantic wins post-split (invariant, not just "usually"): lake surfaces get
the water material + shimmer, are non-collidable, and never pollute the
hashed opaque sidecar or the collision trimesh. Water columns always carry
an opaque surface 0 (chunk 0 lake-bed faces), so the sidecar readback stays
unambiguous. The keeper probe now runs first in the sweep matrix.

## FOLLOW-UPS (cards)

- `m5a-legacy-bucket-missling` — LANDED (t_5325e276, this branch): clean
  opaque/water bucket split; every pin survived, NO re-pin was required
  (see BUCKET CLEANUP section below). Water-only chunks now render with the
  water material + shimmer, are never collidable, and stay out of the
  hashed opaque sidecar. The lakes sit outside all pinned frustums, so the
  change is human-visible only in windowed play near a lake (seed 1337
  region (0,0): 11 columns, world x <= 239, z >= 128; seed 4242: region
  (0,0) x 160..255 / z 48..255, region (1,0) anywhere x 256..511 / z
  0..255 — nearest affected columns: x 208..223 z 48..63 (west of the
  4242 spawn) and x 480..511 z 0..31 (far east)).
- M5b (CC0 textures) backlog unchanged, sits behind this milestone.

## HOW TO RUN EVERYTHING (exact)

```
G=<editor console exe>; cd repo
$G --headless --path . --import                                  # IMPORT
# REAL FILENAMES (run 22 caught this: only smoke.gd lacks the _test suffix, so
# the old "$t.gd" loop died 7x with "Can't load script: res://tests/worldgen.gd"):
for t in smoke worldgen_test mesher_test save_test walk_test integration_test texture_test; do
  $G --headless --path . --script res://tests/$t.gd; done
# Bucket-rule keeper (NOT a gate; informational): predicts whether a merge/
# bucket/readback change will move the persist+stream masters BEFORE you
# sweep. Expected on a clean tree: every window row SAME, both masters
# printed old==new (6936b538..e7d2 / 6ca94490..5043). See DETERMINISM.
$G --headless --path . --script res://tests/_bucket_probe.gd
# 2-proc gates = run TWICE; wipe markers between PAIRS only (never between 1 and 2):
$G --headless --path . --script res://tests/persist_test.gd   # x2; first rm -r artifacts/persist artifacts/persist_hashes_run{1,2}.txt
$G --headless --path . --script res://tests/stream_test.gd    # x2; first rm artifacts/stream_hashes_run{1,2}.txt AND rm -r cache/seed_4242 (run1=gen path, run2=disk path)
$G --headless --path . --script res://tests/play_test.gd      # x2; first rm -r cache/m4_play_seed
$G --path . res://tests/perf_test.tscn                           # run1 gen (wipe cache/perf_seed* first)
$G --path . res://tests/perf_test.tscn                           # run2 disk
$G --path . res://tests/capture_view.tscn   -- --force-serial
$G --path . res://tests/hud_capture.tscn    -- --force-serial
$G --path . res://tests/stream_capture.tscn -- --force-serial
$G --path . res://tests/movie_walk.tscn     -- --force-serial
$G --path . res://tests/movie_m4.tscn       -- --force-serial
```
Never pass --fixed-fps to perf_test (real-time wall-clock gate).
