# M3b — Infinite streaming + real persistence (handoff for M4)

Branch `m3b-streaming`. Adds an infinite, player-centered streamed world with
cross-process persistence, on top of the frozen M2 physics/persistence gates.

**Base & texturing merge:** branched from `main@d2f2255` (M2), then merged
`main@fcf90e3` (M3a procedural-texture atlas) into this branch. mesher.gd +
world_root.gd conflicts resolved: the streaming build path now flows M3a's
`TEX_UV`/atlas materials through unchanged, so every pinned hash below is from
the merged tree (textured capture `adaee9c5…` = byte-identical to M3a on main).
M4 builds on this merged branch, not on either side separately.

## What shipped

1. **WorldConfig** (`scripts/world_config.gd`): single source for the default
   world seed + save root (`WorldConfig.seed = 1337`,
   `WorldConfig.save_root = "user://saves"`). Overridable per WorldRoot via
   `@export` so tests/movies can run isolated worlds.
2. **Seed-scoped save dirs** (fixes the M2-flagged clobber bug):
   `RegionIO.region_path(base, rx, rz, seed)` now returns
   `<base>/seed_<N>/r_<rx>_<rz>.gdr`. GDR1 **file bytes unchanged** — verified
   by `save_test` SAVE_OK hash `8139541d…` (only the path assertion moved) and
   `persist_test` PERSIST_OK master `6936b538…` across processes.
3. **Streamer** (WorldRoot `streaming = true` mode): keeps a (2r+1)² region
   box (default r=1 → 3×3 regions = 768×768 blocks) around the player's
   region; time-slices work in `_physics_process` under a per-tick budget
   (`frame_budget_ms`, default 300) — at most one region gen OR a run of
   column meshes per tick, never starting work that can't fit the budget.
   Distance-sorted queues = natural directional streaming; regions unload
   beyond r+1+`unload_margin` after flushing dirty edits.
4. **Real persistence**: break/place edits mark the touched region dirty;
   dirty regions flush through `RegionIO.save_region` every
   `flush_interval` (20 s) AND before unload. On load, `load_region` BEATS
   `generate_region` when the file exists (proved: `stream_test` run-2
   `region_source(1,0) == "disk"`, dug block AIR in loaded data, and
   `STREAM_RELOAD_MATCH` regen-vs-loaded column hashes identical).
5. **Seam correctness**: `Mesher`/`build_column_geometry` gained an optional
   `nbrs = {west|east|north|south: RegionData}` dict — faces on shared region
   planes are culled against the NEIGHBOR's blocks instead of the old
   "outside chunk = AIR wall" convention. Legacy 4-arg calls are byte-
   identical to M2 (every M2 gate hash held). Proof: `stream_test`
   `STREAM_SEAM_OK plane_quads=149 expected=149 legacy=2707 doubles_removed=1279`
   (analytic + mesh-scan agreement, zero doubled faces at x=256).
6. **Interactive game = streaming world**: `scenes/world.tscn` sets
   `streaming = true`, seed via WorldConfig (1337, `user://saves/seed_1337/`);
   edits auto-flush on interval and on quit. M2's demo plateau still hosts
   spawn (`rd` stays the (0,0) region; `find_spawn` unchanged).

## WorldRoot API (what M4 builds on)

- Config knobs (`@export`): `streaming`, `world_seed` (0 → WorldConfig.seed),
  `save_root` ("" → WorldConfig.save_root), `load_radius` (1),
  `unload_margin` (1), `flush_interval` (20.0 s), `frame_budget_ms` (300),
  `mesh_radius_blocks` (0 = all columns in loaded regions).
- Public methods: `edit_block(x,y,z,id)` (world coords, any loaded region;
  marks dirty + rebuilds affected columns incl. neighbor border columns),
  `get_block_world(x,y,z)`, `flush_dirty() -> int`,
  `streaming_settled(max_blocks = 64) -> bool` (drain check for tests/captures),
  `stream_stats() -> Dictionary` (regions/cols/gen/disk/flushes/dirty/pending
  + `worst_frame_ms`/`worst_gen_ms`/`worst_task_ms`),
  `region_source(rx,rz) -> String` ("gen"|"disk"|""),
  `region_file_path(rx,rz)`.
- Statics: `build_column_geometry(rdata, cx, cz, opts, nbrs = {})`,
  `raycast_voxel` (streams across region boundaries when
  `WorldRoot.set_ray_world(...)`-style registry is populated — the streaming
  build auto-registers the live region dict; legacy single-region mode keeps
  M2 semantics), `find_spawn`, `apply_edit_static`.
- Legacy surface kept intact: `rd` (region (0,0)), `player`, `build_ms`,
  `walk_window` builds when `streaming == false` — all M2 tests run UNCHANGED.

## Performance reality (measured, headless --script runs, budget 300 ms)

- Region gen 60–330 ms (heavy terrain); it is the ONE task allowed to own a
  tick — frame worst observed across 5 gate runs: 319.9–334.5 ms, single
  outlier 541 ms (never reproduced in 3 clean repeats; suspected GC/OS noise;
  `TASK_SLOW` print remains in `_stream_tick` if M4 wants to chase it).
- Column mesh pop 30–165 ms; boot (spawn region sync + first slices) then
  fully async: 3×3 regions + 2304 columns drain in ~75 s headless, ~92 s
  windowed (render-bound).
- Disk reload of a 300 KB gzip region: ~90 ms — cheaper than regen (under
  load), and `worst_gen_ms` (which brackets both paths) stays < 500.

## Gates (rerun anytime from a fresh clone + one `--import`)

```
<editor> --headless --path . --script res://tests/stream_test.gd    # run twice, fresh processes
  # run 1 wipes res://cache/stream_seed4242, ends: STREAM_RUN1_OK master=6ca94490…
  # run 2 ends:     STREAM_OK seed=4242 … mismatches=0 master=6ca94490…
<editor> --path . --scene res://tests/stream_capture.tscn
  # CAPTURE_OK res://artifacts/stream_capture.png … (ridge overlook across x=256)
```

`tests/stream_test.gd` drives the M2 physics-tempo walk (60-tick settle +
160-tick +X) across the x=256 border on seed 4242's probed flat corridor
(z=99, t=31, x=254..269 — no flat corridor exists elsewhere on that border;
probed before authoring). The scripted dig sits at (256,31,96), TWO lanes off
the walk row, so both processes walk identical terrain (determinism lesson
from M2 RUN_D).

## Honest gaps / M4 notes

- **Unload path** (leave-radius flush + neighbor border-wall regrow) is
  implemented and unit-consistent, but the gate walk (13 blocks) never
  strays 3 regions from an anchor, so actual region DELETION was not walked
  end-to-end; an M4 long-walk or teleport test should exercise it.
- Stretch item "velocity-vector prefetch" skipped: distance-sorted queues
  already bias toward the travel direction; re-anchor demand at region
  centers is ~3 min of walking at 5 m/s with 256-wide regions.
- 541 ms single-frame outlier above; budget guard is start-time based, so a
  600 ms monster region gen (extreme terrain) could still overshoot — cap
  via smaller region granularity or split gen if M4 sees it in practice.
- Mouse-look / HUD (M3 backlog siblings) untouched by design.
- `cache/probe_*.gd` are throwaway authoring probes (gitignored), kept on the
  author's disk only.
