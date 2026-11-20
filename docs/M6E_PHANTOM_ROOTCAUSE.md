# M6E phantom wall: reproduced, root cause established

Base: c201f6da7deb1752e04dce850f2df4388e42e9a2 (ebd95e1 plus eye telemetry).
Fresh worktree: C:/Users/Mike6/source/phantomwall-review, branch codex-phantomwall-review.

## Deliverable 1: disease in a bottle

`tests/mike_repro.gd` loads menu.tscn, injects actual mouse button events on
Single Player and Start, retains world.tscn's HUD, internal-drive player,
boot-hold and worker streaming, walks three meters with injected W key events,
aims with injected mouse motion, then breaks five consecutive forward voxels
through Input.parse_input_event and the production unhandled-input/raycast gate.
No direct edit_block calls, external drive, terrain fixture, or teleport.
The additional `--late` condition waits for the entire boot queue to drain.
It is essential: near-player streaming_settled(48) alone is insufficient.

Baseline early stage passed five pixel checks before the full queue drained.
That exploratory run used the player's existing save root; the final harness
isolates saves using a second Start.pressed connection, after the menu selects
the seed and before the deferred world scene starts. The decisive late run
generated all nine regions fresh (disk=0), and reported:

```
MIKE_OWNERSHIP errors=1280
MIKE_REPRO pixels_changed=0 break=1 stage=late_unfixed block=(83, 60, 64) data=0 edit_delta=1 pass=false
MIKE_REPRO pixels_changed=0 break=2 stage=late_unfixed block=(84, 60, 64) data=0 edit_delta=1 pass=false
MIKE_REPRO pixels_changed=0 break=3 stage=late_unfixed block=(84, 59, 64) data=0 edit_delta=1 pass=false
MIKE_REPRO pixels_changed=0 break=4 stage=late_unfixed block=(85, 59, 64) data=0 edit_delta=1 pass=false
MIKE_REPRO pixels_changed=0 break=5 stage=late_unfixed block=(86, 59, 64) data=0 edit_delta=1 pass=false
MIKE_REPRO_FAIL stage=late_unfixed breaks=5 failures=5 flushes=1
```

Process RC=1. Receipts: artifacts/mike_late_unfixed.log; captures include
artifacts/mike_late_unfixed_1_before.png and mike_late_unfixed_1_after.png.
Native before/after shots preserve HUD; additional pairs hide only HUD and
reach highlight during capture, so overlay animation cannot produce a false
pixel pass. Diff is exact per-pixel comparison in the central 240x180 area.
The installed settings resize the requested 1280x800 window to 1028x749;
the diff uses the actual viewport center. This is recorded, not attributed
as the cause. The same configuration is retained for the fix comparison.

## Deliverable 2: file, line, mechanism

**scripts/world_root.gd:1349, _dispatch_work:**
`var cell2 := Vector2i(wk.x >> 8, wk.y >> 8)`.
`wk` is already a world CHUNK-column key, not a voxel coordinate. One region
contains 16 chunk columns on each axis, so the conversion must shift by FOUR.
For example, wk=(16,4) belongs to region (1,0), but the pool dispatch binds
region (0,0)'s data and records cell=(0,0) in its completion entry.

_apply_col (1271 onward) trusts that cell; _assemble_col (1452 onward) uses
wk & 15 for local mesh identity and parents the result under _rmeta[cell].node.
Different world keys therefore instantiate coincident copies of region (0,0)
terrain at the same transform. _cols keeps separate keys, concealing the
overlap from its normal dictionary census. _rebuild_col (1494 onward) updates
only the entry addressed by the edited key, while the other meshes continue
to draw the original faces. For wrong-owner entries it also rebuilds from
entry.cell rather than the edited region. Data, intended geometry deltas,
and the real click tracer can all be correct while visible pixels stay put.

This is one WorldRoot and one camera, with incorrectly owned COLUMN nodes;
it does not resurrect the already-disproved second-world-tree theory.
The delayed arrival of farther positive-region columns explains why an early
robot can pass, then later clicks leave blocks apparently intact. No disk
reload, unknown writer, or collider relink is required.

## D1-D5 audit and why previous witnesses missed it

* D1: production breaking reaches edit_block synchronously and marks input
  handled afterward; capsule intersection applies only to placement. HUD
  controls ignore mouse input. The late run proves five edits with correct
  AIR bytes and edit_delta=1. Capture rearm was exercised before walking;
  its forward ray missed, so this run does not certify capture-only-click
  semantics for an occupied target.
* D2: menu Start defers change_scene_to_file(world.tscn). The repro uses it
  and captures root's current viewport camera. No capture_view fixture is
  instantiated. The established single-world exhibit remains consistent.
* D3: _nbrs_for (858) reads registered neighbor dictionaries. The dispatch
  is handed the WRONG owning dictionary and wrong neighbors before the
  worker even starts. _build_or_rebuild (1425) already uses the correct >>4.
  The synchronous path and threaded path disagree on the coordinate unit.
* D4: _pop_nearest_col erases _colq_set on dispatch; _apply_col's stamp and
  global edit veto return without requeue in this actual checkout. That is
  a separate starvation risk, not this observed double painting: the late
  failure happens after pending_cols=0 and before any edits. No async apply
  needs to race an edit. This patch deliberately confines itself to the
  demonstrated ownership error.
* D5: _dispatch_work loads absent cells through _load_valid_region and
  _register_region; the gen completion uses the same register path.
  _flush_cell writes registered data and clears dirty, without replacing
  block bytes. There is no DiskTask class in this checkout. The decisive
  run started with disk=0 and still failed, ruling out a reload requirement.

Headless streaming takes the serial path, which uses _build_or_rebuild's
correct >>4 conversion. Persist/integration gates exercise legacy geometry
or regenerated data, not a fully drained threaded scene's actual pixel output.
The ghost gate primarily probes physics during its walk and hashes freshly
generated/loaded data. Its station-neighborhood collision sampling is skipped
after digging; its node-name census does not establish unique world ownership.
The original direct-edit robot and the early human-path stage both miss the
late overlap because they do not require the complete ring to finish mounting.

## Deliverables 3 and 4

Minimal runtime fix: change that single shift pair to >>4. The new harness
pins a fully drained human boot, actual input edits, terrain pixel response,
and every mounted column's owning region. No project main_scene/autoload or
generation/persistence formats change. Deliverable 4's cannot-reproduce
fallback is not needed: the symptom has been reproduced with five zero-pixel
breaks. Final fixed/gate receipts are recorded in artifacts/gate_receipts.txt.

### Ghost-gate boundary correction (test code, separate from runtime fix)

The first run of the unchanged ghost probe on the fixed world exited 1 at
tick 84: AIR voxel (256,32,99), hit=(256.5,32,99.5), normal=(0,1,0).
This is the intact floor's top face; the solid side is voxel (256,31,99),
which the same receipt reports as solid id=1. The 12 cm probe segment crosses
the voxel boundary, so its starting voxel cannot classify the hit face.
The probe now samples hit.position - hit.normal * 0.001 and permits only
currently solid or WATER face owners. It still rejects surfaces owned by
AIR. This replaces the previous cold-generation water exception (which only
printed a skip and did not actually skip) with current-data face ownership.
`--ghost-control` deliberately adds a collider in known AIR at y=50.72:
the corrected probe exits 1 at tick 2 with GHOST COLLISION. The ordinary
windowed corrected gate exits 0. Both the initial failure and negative
control receipts are retained; the original test is not claimed green.

Re-run the complete verification on a fresh checkout with
`powershell -File tests/run_phantom_review.ps1`. It clears the worktree's
.godot cache and the relevant test .uid before each test's first import,
stamps the checked-out commit, runs the windowed repro and ghost witness,
requires the negative control to fail, then runs persist and stream in two
fresh processes each and integration headless. Cache cleanup paths are
checked against that worktree root. Baseline late captures/logs are retained
alongside the fixed captures for audit.

## Final fresh-worktree audit

Verified implementation commit: `7df293821b6f2e4bb1cdcbe53026b25535aae17f`,
checked out fresh at C:/Users/Mike6/source/phantomwall-verify. All five
per-test cache-cleared imports exited 0. The human-path repro exited 0,
with ownership errors=0 and per-break changed pixels 10076, 10537, 2148,
1529, 1666. It ended `MIKE_REPRO_OK stage=verified breaks=5 failures=0 flushes=1`.
Screenshots: artifacts/mike_verified_1_before.png through
mike_verified_5_after.png; native shots retain the production HUD.

Windowed ghost exited 0 with stable 13064 vertices in every watch sample,
one watched column node each, master 0241754be9756ab600923f0f573d36c4573c3bda73a9ce2fbfa4cd96bcbe7c7a.
The negative control exited 1 with the expected actual AIR-collider hit.
Both persist processes and both headless stream processes exited 0, matching
the supplied 6936b538...e7d2 / 6ca94490 / 5ef436b2 / seam 149/149 / doubles=1279
pins. Integration exited 0 with REACH_OK, overlaps=0, det_ab=0 and
det_cd=0.0000482525. The suite ended PHANTOM_GATES_OK.

Full exact printed hashes, MIKE stage results, and import/process return
codes are in artifacts/gate_receipts.txt and artifacts/verify_*.log.
The final evidence commit adds these captures/receipts and this audit note;
its only runner change makes the initial status-file encoding agree with
PowerShell 5's Tee-Object appends. All gameplay and GDScript test sources
remain byte-identical to the audited implementation commit. Nothing was
pushed or merged, and project.godot was not changed.
