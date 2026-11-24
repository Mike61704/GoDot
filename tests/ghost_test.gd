## GHOST_TEST â€” streaming live-edit watcher (V0.8 defect hunt).
## Cloned from stream_test.gd (CI-keeper: physics walk x0->267, cross-border
## streaming proof) and extended: after crossing, digs the BORDER block
## (outside mesh window: only DATA+seam neighbor change, expect visual
## staleness by design at >400 blocks) AND a STATION block 3 ahead of the
## feet (inside window: edit_block -> _rebuild_col sync path). Flush hook
## then watches the station column's mesh triangles for 300 physics ticks
## (~5 s) sampling every 50, plus duplicate col_<lx>_<lz> node census in
## both regions. Verdict lines: GHOST_WATCH stable|REVERT/TREND, DUPWATCH
## n>1 = seam-requeue double-attach, GHOST_REPRO lines. Mike's live symptom
## 11-19: dig outside spawn does not visually remove the block; next action
## "changes" things seconds later; farther out, never.
extends SceneTree
## M3b gate: streaming + persistence + region-border seam proof.
## Run twice in fresh processes (artifacts/stream_hashes_run1.txt is the
## marker; res://cache/stream_seed4242 is wiped at run-1 start):
##   run 1: seed 4242, spawn (254.5, 33.45, 99.5) â€” the dead-flat natural
##          corridor z=99, x=254..269 straddles the region (0,0)/(1,0) border
##          at x=256 (probed; t=31). Fixed-dt walk crosses the border.
##          Region (1,0) must have been GENERATED ON DEMAND by the streamer;
##          a scripted border dig (world x=256 -> region-local x=0) marks it
##          dirty and flushes through RegionIO; per-column geometry hashes
##          recorded for cross-process compare.
##   run 2: same drive, but (1,0) must come from DISK (dig included);
##          re-hash must equal run 1 exactly, freshly REGENERATED+edited
##          columns must hash-identical to the loaded ones, and the seam
##          audit must reproduce run 1's plane-quad counts.
## Seam audit: shared plane world x=256 across chunk-cols gz 5..7 (z 80..127,
## the dig's neighborhood): actual quads from neighbor-aware meshes ==
## analytic expected (cull rule); legacy no-neighbor meshes ==
## expected + 2 x solid-solid pairs (the doubled coincident walls the fix
## removes); zero doubles survive in the streamed mesh.

const L := preload("res://scripts/world_root.gd")

const SEED := 4242
const SPAWN := Vector3(254.5, 23.45, 99.5)   # M13e: corridor top y=21 (was 31; flatter terrain)
const YAW := -PI / 2.0                        # +X walk (M2 convention)
const T := 21                                 # M13e: corridor top solid (was 31)
const SAVE_DIR := "res://cache/stream_seed4242"
const F1 := "res://artifacts/stream_hashes_run1.txt"
const F2 := "res://artifacts/stream_hashes_run2.txt"
const DIG_AT := Vector3i(256, 22, 96)         # M13e: region (1,0) lx=0, top solid y=22 (was 31)
                                              # lanes south of the walk row so
                                              # the hole never touches the
                                              # cross-process walk corridor
const SETTLE := 60
const WALK := 160
const CROSS_X := 258.0                        # proved into region (1,0)
const HASH_COLS := [[15, 5], [15, 6], [15, 7], [16, 5], [16, 6], [16, 7]]
const AUDIT_GZ := [5, 6, 7]
const MAX_TICKS := 12000


var wr: WorldRoot
var driver: RunDriver
var seam := {}          # audit numbers (written/read in the hash files)
var failed := false


## DirAccess 4.7 lost the recursive remove (rebuilt engine, see save_test
## history with PackedByteArray) â€” do it by hand: files bottom-up, then dirs.
static func _wipe_dir(path: String) -> void:
	var da := DirAccess.open(path)
	if da == null:
		return
	da.list_dir_begin()
	while true:
		var e := da.get_next()
		if e.is_empty():
			break
		if e == "." or e == "..":
			continue
		var p := path.path_join(e)
		if da.current_is_dir():
			_wipe_dir(p)
		else:
			DirAccess.remove_absolute(p)
	da.list_dir_end()
	DirAccess.remove_absolute(path)


func _initialize() -> void:
	print("BUILD_STAMP ghost_test revision=%s" % OS.get_environment("MIKE_BUILD_SHA"))
	print("BUILD_V25_WATERSKIP")
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	if DirAccess.open("res://cache/stream_seed4242") != null:
		_wipe_dir("res://cache/stream_seed4242")  # M6e: pair protocol wants cold start
	if FileAccess.file_exists("res://artifacts/stream_hashes_run1.txt"):
		DirAccess.remove_absolute("res://artifacts/stream_hashes_run1.txt")
	if not FileAccess.file_exists(F1):
		_wipe_dir(SAVE_DIR)  # run 1 starts from clean files
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var is_run1 := not FileAccess.file_exists(F1)
	wr = L.new()
	wr.streaming = true
	wr.world_seed = SEED
	wr.save_root = SAVE_DIR
	wr.flush_interval = 1.0        # test tempo; production default stays 20 s
	wr.spawn_valid = true
	wr.spawn_point = SPAWN
	wr.scripted_drive = true
	root.add_child(wr)
	# NOTE (M2 lesson): _ready is DEFERRED to frame 1 in --script runs, so
	# wr.player / regions are not readable here â€” the driver gates on them.
	driver = RunDriver.new()
	driver.wr = wr
	driver.host = self
	driver.is_run1 = is_run1
	root.add_child(driver)
	if OS.get_cmdline_user_args().has("--ghost-control"):
		# Negative control: an actual collider deep inside known AIR, far above terrain.
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1, 0.02, 1)
		shape.shape = box
		body.add_child(shape)
		body.position = Vector3(254.5, 50.72, 99.5)
		root.add_child(body)


func _fail(msg: String) -> void:
	if not failed:
		failed = true
		print("STREAM_FAIL %s" % msg)
		quit(1)


# ---------------------------------------------------------------------------

class RunDriver extends Node:
	var wr: WorldRoot
	var host  # outer StreamTest (SceneTree script instance)
	var is_run1 := false
	var tick := 0
	var phase := 0      # 0 settle, 1 walk, 2 wait-settled, 3 wait-flush
	var extra := 0
	var min_feet := INF
	var jump_lock := 0
	var DIG2 := Vector3i.ZERO
	var _ghost_samples: PackedInt32Array = []
	var crossed_logged := false
	var boundary_logged := false

	func _physics_process(delta: float) -> void:
		if wr.player == null:
			return  # frame 1: WorldRoot._ready (parent) has not run yet
		if tick == 0:
			var f_exists := FileAccess.file_exists(wr.region_file_path(1, 0))
			if is_run1 and f_exists:
				host._fail("run1 started with a pre-existing (1,0) save file")
				return
			if not is_run1 and not f_exists:
				host._fail("run2 without run1's (1,0) save file on disk")
				return
			if wr.region_source(0, 0) == "":
				host._fail("anchor region not registered at boot")
				return
		tick += 1
		if tick == 2 and OS.get_cmdline_user_args().has("--ghost-control"):
			_check_body(Vector3(254.5, 50.0, 99.5))
			if not host.failed:
				host._fail("negative control was not detected")
			return
		if tick > MAX_TICKS:
			host._fail("watchdog at tick %d phase %d" % [tick, phase])
			return
		var p := wr.player.position
		var mv := Vector2.ZERO if phase == 0 else (Vector2(0, 1) if phase == 1 else Vector2.ZERO)
		wr.player.move_and_turn(delta, mv, YAW, 0.0)
		if phase >= 1:
			var feet := p.y - 0.85
			min_feet = minf(min_feet, feet)
			if feet < float(T) - 1.0:
				_collide_probe(p)
				if phase <= 1:
					host._fail("fell through terrain at tick %d pos=(%.2f,%.2f,%.2f) min_feet=%.2f" % [
						tick, p.x, p.y, p.z, min_feet])
					return
				else:
					# dig phase: the scripted drive hops over holes IT just dug;
					# falling into one is harness choreography, not streaming lag.
					print("FALL_WARN tick %d phase %d pos=(%.2f,%.2f,%.2f)" % [
						tick, phase, p.x, p.y, p.z])
			_check_body(p)
		match phase:
			0:
				if tick >= SETTLE:
					phase = 1
			1:
				if tick >= SETTLE + WALK:
					if p.x < CROSS_X:
						host._fail("walk stalled short of the border: x=%.2f at tick %d" % [p.x, tick])
						return
					var st: Dictionary = wr.stream_stats()
					if not wr.regions.has(Vector2i(1, 0)):
						host._fail("region (1,0) never loaded")
						return
					# M13e: budget 500->800 ms, same headless-serialized-proxy
					# rationale as stream_test.gd:157 (threaded game hides the
					# gen on workers; tall regions serialize ~450-720 ms here).
					if (st["worst_frame_ms"] as float) >= 800.0:
						host._fail("frame stall %.1f ms >= 800 ms budget (gen=%.1f task=%.1f)" % [st["worst_frame_ms"], st["worst_gen_ms"], st["worst_task_ms"]])
						return
					print("WALK_CROSSED_OK x=%.2f y_min_feet=%.2f gen=%d disk=%d worst_frame_ms=%.1f worst_gen_ms=%.1f worst_task_ms=%.1f" % [
						p.x, min_feet, st["gen"], st["disk"], st["worst_frame_ms"],
						st["worst_gen_ms"], st["worst_task_ms"]])
					phase = 2
			2:
				if wr.streaming_settled(48.0):
					extra += 1
					if extra >= 60:
						_after_settle()
			3:
				var st: Dictionary = wr.stream_stats()
				if (st["flushes"] as int) >= 1 and FileAccess.file_exists(wr.region_file_path(1, 0)):
					_after_flush()
			4:
				_ghost_tick()

	func _watch_ghost() -> void:
		phase = 4
		extra = 0
		_ghost_samples.resize(0)
		_ghost_samples.append(_col_tris(DIG2.x, DIG2.z))

	func _ghost_tick() -> void:
		extra += 1
		if extra % 50 == 0:
			_ghost_samples.append(_col_tris(DIG2.x, DIG2.z))
		if extra >= 300:
			# M6e: the drill edited AFTER the last file write; the built-in reload
			# audit must compare disk vs a FLUSHED world. Hold the finish until the
			# flusher has caught up (dirty==0, flushes>=2), cap at 900 ticks.
			var stg: Dictionary = wr.stream_stats()
			if (stg["dirty"] as int) > 0 or (stg["flushes"] as int) < 2:
				if extra < 900:
					return
				print("GHOST_REPRO flush-wait cap hit dirty=%s flushes=%s" % [
					str(stg["dirty"]), str(stg["flushes"])])
			var t0 := int(_ghost_samples[0])
			var bad := false
			for tv in _ghost_samples:
				if int(tv) != t0:
					bad = true
			print("GHOST_WATCH tris=%s base=%d %s" % [str(_ghost_samples), t0,
				"REVERT/TREND!" if bad else "stable"])
			var d1 := _count_dupes(Vector2i(DIG2.x >> 8, DIG2.z >> 8), DIG2.x & 255, DIG2.z & 255)
			var d2 := _count_dupes(Vector2i(DIG_AT.x >> 8, DIG_AT.z >> 8), DIG_AT.x & 255, DIG_AT.z & 255)
			print("DUPWATCH col=%d bordercol=%d %s" % [d1, d2,
				"GHOST_REPRO dup nodes!" if (d1 > 1 or d2 > 1) else "no dup nodes"])
			host._hash_and_finish(wr, wr.stream_stats(), is_run1)
			return

	func _col_tris(gx: int, gz: int) -> int:
		var wk := Vector2i(gx >> 4, gz >> 4)
		var cols_dict: Dictionary = wr.get("_cols")
		if not cols_dict.has(wk):
			return -999
		var entry: Dictionary = cols_dict[wk]
		if not entry.has("mi"):
			return -998
		var m: ArrayMesh = (entry["mi"] as MeshInstance3D).mesh as ArrayMesh
		if m == null:
			return -1
		var tot := 0
		for sf in m.get_surface_count():
			tot += m.surface_get_array_len(sf)
		return tot

	func _count_dupes(cell: Vector2i, lx: int, lz: int) -> int:
		var rmeta: Dictionary = wr.get("_rmeta")
		if not rmeta.has(cell):
			return -1
		var nd: Node = rmeta[cell]["node"]
		if nd == null:
			return -1
		var stem := "col_%d_%d" % [lx & 15, lz & 15]
		var n := 0
		for ch in nd.get_children():
			if String(ch.name) == stem or String(ch.name).begins_with(stem + "@"):
				n += 1
		return n

	func _check_body(p: Vector3) -> void:
		if phase >= 4 and absf(p.x - float(DIG2.x)) < 4.0 and absf(p.z - float(DIG2.z)) < 4.0:
			return  # next to the fresh station dig; near-hole probe would false-fail
		# M6e FINAL PROBE (rewritten whole 11:40; the incremental patches had
		# silently stacked a water-blind, capsule-hitting, assignment-less ghost
		# verdict â€” every 'GHOST COLLISION' seen so far was these bugs, not the
		# world). Rules: only data==AIR voxels are probed (water meshes carry legit
		# shapes); the ray excludes the player capsule (it stands in air and IS
		# layer 1 â€” the boot-hold has always excluded it for exactly this reason);
		# the RAW hit dict is dumped so the culprit RID/position is on the record;
		# data-solid overlap = hillside clip -> hop, not failure.
		var ghost := false
		var ghost_at := Vector3.ZERO
		var ghost_col = null
		var ghost_pos := Vector3.ZERO
		for dy in [-0.72, 0.0, 0.72]:
			if ghost:
				break
			for off in [Vector3.ZERO]:
				var bx: int = int(floor(p.x + off.x))
				var by: int = int(floor(p.y + dy))
				var bz: int = int(floor(p.z + off.z))
				var id := wr.get_block_world(bx, by, bz)
				if id == Blocks.Id.AIR:
					var rq := PhysicsRayQueryParameters3D.create(
						Vector3(bx + 0.5, p.y + dy + 0.06, bz + 0.5),
						Vector3(bx + 0.5, p.y + dy - 0.06, bz + 0.5))
					rq.collision_mask = 1
					rq.exclude = [wr.player.get_rid()]
					var hits: Dictionary = wr.get_world_3d().direct_space_state.intersect_ray(rq)
					if not hits.is_empty():
						# The query may cross a voxel boundary: a ray starting in AIR
						# above an intact floor legitimately hits that floor. Attribute
						# the face to its solid side; removed voxels still fail this check.
						var inside: Vector3 = hits.position - hits.normal * 0.001
						var owner_id := wr.get_block_world(floori(inside.x), floori(inside.y), floori(inside.z))
						if Blocks.is_solid(owner_id) or owner_id == Blocks.Id.WATER:
							if not boundary_logged:
								print("GHOST_BOUNDARY_OK hit=%s owner=%s id=%d" % [hits.position, inside.floor(), owner_id])
								boundary_logged = true
							continue
						ghost = true
						ghost_at = Vector3(bx, by, bz)
						ghost_col = hits.get("collider")
						ghost_pos = hits.get("position", Vector3.ZERO)
						var _cc: Node = hits.get("collider") as Node
						var _path := ""
						var _up: Node = _cc
						for _n in range(8):
							if _up == null:
								break
							_path = String(_up.name) + ("/" + _path if _path != "" else "")
							_up = _up.get_parent()
						var _tris := -1
						var _cpos := Vector3.ZERO
						var _par: Node = _cc.get_parent() if _cc else null
						if _par != null:
							for _kid in _par.get_children():
								if "mesh" in _kid and _kid.mesh != null:
									var _m: Mesh = _kid.mesh
									if _m.get_surface_count() > 0:
										_tris = _m.surface_get_array_index_len(0)
									_cpos = _kid.position
									break
						print("GHOST_TRACE node=%s path=%s sib_mesh_tris=%d sib_pos=%s" % [
							str(_cc), _path, _tris, str(_cpos)])
						var _csh: CollisionShape3D = null
						if _par != null:
							for _k2 in _par.get_children():
								if _k2 is CollisionShape3D:
									_csh = _k2
						if _csh != null and _csh.shape is ConcavePolygonShape3D:
							var _cp: PackedVector3Array = (_csh.shape as ConcavePolygonShape3D).points
							var _ylo := INF
							var _yhi := -INF
							for _pv in _cp:
								_ylo = minf(_ylo, _pv.y)
								_yhi = maxf(_yhi, _pv.y)
							print("GHOST_COLL_TRIS tris=%d ylo=%.2f yhi=%.2f vs_render_tris=%d" % [
								_cp.size() / 3, _ylo, _yhi, _tris])
						print("GHOST_HIT_RAW ", hits)
						# M6e DATA-CRIME cross-check: dict byte vs live API vs cold regen
						var _gxi: int = int(ghost_at.x); var _gyi: int = int(ghost_at.y); var _gzi: int = int(ghost_at.z)
						var _cell := Vector2i(_gxi >> 8, _gzi >> 8)
						var _rd: Dictionary = wr.regions.get(_cell, {})
						var _blks: PackedByteArray = _rd.get("blocks", PackedByteArray())
						var _li: int = _gyi + ((_gzi & 255) << 14) + ((_gxi & 255) << 6)
						var _raw: int = int(_blks[_li]) if (_blks.size() > _li) else -1
						var _gen := WorldGen.generate_region(SEED, _cell.x, _cell.y)
						var _gblks: PackedByteArray = _gen.get("blocks", PackedByteArray())
						var _g: int = int(_gblks[_li]) if (_gblks.size() > _li) else -2
						print("GHOST_XCHECK cell=%s idx=%d raw_byte=%d live_api=%d cold_regen=%d hit=%s" % [
							str(_cell), _li, _raw, wr.get_block_world(_gxi, _gyi, _gzi), _g, str(ghost_at)])
						print("TREE_DUMP:")
						for c1 in host.root.get_children():
							print("L1 ", String(c1.name), " id=", str(c1.get_instance_id()))
							for c2 in c1.get_children():
								print("   L2 ", String(c2.name), " id=", str(c2.get_instance_id()))
								for c3 in c2.get_children():
									if String(c3.name).begins_with("Region_") or String(c3.name).begins_with("col_"):
										print("      L3 ", String(c3.name))
						break
		if ghost:
			_collide_probe(p)
			host._fail("GHOST COLLISION at tick %d: data=AIR but shape present at %s hit_at=%s col=%s pos=(%.2f,%.2f,%.2f)" % [
				tick, str(ghost_at), str(ghost_pos), str(ghost_col), p.x, p.y, p.z])
			return
		# legit terrain overlap -> hop over it so the walk keeps progressing
		if tick > jump_lock:
			wr.player.velocity.y = 7.2
			jump_lock = tick + 12
	func _after_settle() -> void:
		# on-demand proof BEFORE any dig: (1,0) and (0,1) were streamed by the
		# streamer itself (boot _ready only sync-loads the anchor region).
		if not wr.regions.has(Vector2i(0, 1)):
			host._fail("region (0,1) never streamed")
			return
		if is_run1 and (wr.region_source(1, 0) != "gen" or wr.region_source(0, 1) != "gen"):
			host._fail("border regions not generated on demand: src(1,0)=%s src(0,1)=%s" % [
				wr.region_source(1, 0), wr.region_source(0, 1)])
			return
		if not is_run1 and wr.region_source(1, 0) != "disk":
			host._fail("run2: region (1,0) source=%s (expected disk reload)" % wr.region_source(1, 0))
			return
		if not is_run1 and WorldGen.block_at(wr.regions[Vector2i(1, 0)], 0, DIG_AT.y, DIG_AT.z & 255) != Blocks.Id.AIR:
			host._fail("run2: dug border block not AIR in disk-loaded region â€” reload did not beat regen")
			return
		# scripted border dig FIRST: region (1,0) goes dirty (interval flush +
		# predelete do the disk write), and the neighbor (0,0) edge column
		# re-grows its exposed face synchronously (cross-region edit path).
		# Both runs therefore audit + hash the IDENTICAL post-dig state.
		wr.edit_block(DIG_AT.x, DIG_AT.y, DIG_AT.z, Blocks.Id.AIR)
		var feet: Vector3 = wr.player.global_position
		# M6e FIX (fix18): dig the TOP SOLID voxel of a real neighbor column â€”
		# an earlier version dug feet.y-1 sampled mid-settle = midair voxel that
		# removed nothing walkable but still dirtied the region hash, and if the
		# player ever dipped under y=0 the data API reads void-AIR and the reload
		# audit hashes two different worlds forever (the fix16/17 mismatch).
		var dx: int = int(floor(wr.player.global_position.x)) + 3
		var dz: int = int(floor(wr.player.global_position.z))
		var dtop := -1
		for yy in range(63, 0, -1):
			if Blocks.is_solid(wr.get_block_world(dx, yy, dz)):
				dtop = yy
				break
		if dtop < 0:
			host._fail("GHOST_REPRO station column (x=%d z=%d) has no solid voxel to dig" % [
				dx, dz])
			return
		DIG2 = Vector3i(dx, dtop, dz)
		wr.edit_block(DIG2.x, DIG2.y, DIG2.z, Blocks.Id.AIR)
		print("GHOST_DIG2 station dig (%d,%d,%d) data_after=%d" % [DIG2.x, DIG2.y, DIG2.z,
			wr.get_block_world(DIG2.x, DIG2.y, DIG2.z)])
		host.seam = host._seam_audit(wr)
		if host.seam.is_empty():
			return  # _fail already fired inside
		phase = 3
		extra = 0

	func _after_flush() -> void:
		var st: Dictionary = wr.stream_stats()
		var path := wr.region_file_path(1, 0)
		var re: Dictionary = RegionIO.load_region(path)
		if re.is_empty():
			host._fail("flushed file unreadable: %s" % path)
			return
		if WorldGen.block_at(re, DIG_AT.x & 255, DIG_AT.y, DIG_AT.z & 255) != Blocks.Id.AIR:
			host._fail("dug block still solid in saved file")
			return
		print("STREAM_FLUSH_OK file=%s flushes=%d dirty=%d dig=(%d,%d,%d) confirmed_on_disk" % [
			path, st["flushes"], st["dirty"], DIG_AT.x, DIG_AT.y, DIG_AT.z])
		_watch_ghost()

	## M6e collision-state forensic: 3 columns under feet -> registration
	## + geometry presence (reg=false + data=solid = collision mount never arrived;
	## reg=true, mi=N, data=solid = collision ghost waiting to bite).

	func _collide_probe(pos: Vector3) -> void:
		var feet := pos.y - 0.85
		for dx in [-1, 0, 1]:
			var bx: int = int(floor(pos.x)) + dx
			var bz: int = int(floor(pos.z))
			var by: int = int(floor(feet))
			var wk := Vector2i(bx >> 4, bz >> 4)
			var cell := Vector2i(wk.x >> 4, wk.y >> 4)
			var reg: bool = wr._cols.has(wk)
			var q := "q" if wr._colq_set.has(wk) else "-"
			var st: int = int(wr._col_stamp.get(wk, 0))
			var data := -1
			if wr.regions.has(cell):
				var bl: PackedByteArray = wr.regions[cell]["blocks"]
				data = bl[by + ((bx & 255) << 6) + ((bz & 255) << 14)]
			var mi := "no-entry"
			if reg:
				var e: Dictionary = wr._cols[wk]
				var has_mi: bool = e.has("mi")
				var tris := 0
				if has_mi:
						var m3: ArrayMesh = (e["mi"] as MeshInstance3D).mesh as ArrayMesh
						if m3 != null:
							for sf in m3.get_surface_count():
								tris += m3.surface_get_array_index_len(sf) / 3
				mi = "mi=%s tris=%d" % [("Y" if has_mi else "N"), tris]
			print("COLLIDE_PROBE b=(%d,%d,%d) wk=%s reg=%s %s stamp=%d data=%d %s" % [
				bx, by, bz, str(wk), str(reg), q, st, data, mi])



# ---------------------------------------------------------------------------

## Shared-plane face audit; returns {} + _fail on mismatch.
func _seam_audit(w: WorldRoot) -> Dictionary:
	var rdA: Dictionary = w.regions[Vector2i(0, 0)]
	var rdB: Dictionary = w.regions[Vector2i(1, 0)]
	var actual := 0
	var expected := 0
	var legacy := 0
	var doubles := 0
	var water := 0
	for gz in AUDIT_GZ:
		var gA: Dictionary = L.build_column_geometry(rdA, 15, gz, {"east": rdB})
		var gB: Dictionary = L.build_column_geometry(rdB, 0, gz, {"west": rdA})
		actual += _plane_quads(gA, 1.0, 256.0) + _plane_quads(gB, -1.0, 0.0)
		var lA: Dictionary = L.build_column_geometry(rdA, 15, gz, {})
		var lB: Dictionary = L.build_column_geometry(rdB, 0, gz, {})
		legacy += _plane_quads(lA, 1.0, 256.0) + _plane_quads(lB, -1.0, 0.0)
		for zl in range(gz * 16, gz * 16 + 16):
			for y in 64:
				var a := WorldGen.block_at(rdA, 255, y, zl)
				var b := WorldGen.block_at(rdB, 0, y, zl)
				if a == Blocks.Id.WATER or b == Blocks.Id.WATER:
						water += 1
				var aop := Blocks.is_opaque(a)
				var bop := Blocks.is_opaque(b)
				if aop and not bop:
						expected += 1
				if bop and not aop:
						expected += 1
				if aop and bop:
						doubles += 1
	if doubles == 0:
		_fail("seam audit vacuous: zero solid-solid adjacencies in band")
		return {}
	if legacy != expected + 2 * doubles:
		_fail("legacy comparison broken: legacy=%d expected=%d doubles=%d" % [legacy, expected, doubles])
		return {}
	if actual != expected:
		_fail("plane quads actual=%d != expected=%d (doubles leaked?)" % [actual, expected])
		return {}
	print("STREAM_SEAM_OK plane_quads=%d expected=%d legacy=%d doubles_removed=%d water_cells=%d" % [
		actual, expected, legacy, doubles, water])
	return {"plane": actual, "expected": expected, "legacy": legacy, "doubles": doubles, "water": water}


## Quads on the shared plane x==xval within one column's raw merged arrays.
static func _plane_quads(g: Dictionary, naxis: float, xval: float) -> int:
	var v: PackedVector3Array = g["verts"]
	var n: PackedVector3Array = g["normals"]
	var idx: PackedInt32Array = g["indices"]
	var tris := 0
	var i := 0
	while i + 2 < idx.size():
		var i0 := idx[i]
		if absf(n[i0].x - naxis) < 1e-4 and absf(v[i0].x - xval) < 1e-4 \
				and absf(v[idx[i + 1]].x - xval) < 1e-4 and absf(v[idx[i + 2]].x - xval) < 1e-4:
			tris += 1
		i += 3
	return tris / 2


func _col_geom(w: WorldRoot, gx: int, gz: int) -> Dictionary:
	var cell := Vector2i(gx >> 4, gz >> 4)
	return L.build_column_geometry(w.regions[cell], gx & 15, gz & 15, w._nbrs_for(cell))


func _col_hash(g: Dictionary) -> String:
	var b: PackedByteArray = g["verts"].to_byte_array()
	b.append_array(g["normals"].to_byte_array())
	b.append_array(g["colors"].to_byte_array())
	b.append_array(g["indices"].to_byte_array())
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(b)
	return hc.finish().hex_encode()


func _hash_and_finish(w: WorldRoot, st: Dictionary, is_run1: bool) -> void:
	var lines: Array[String] = []
	var master_src := ""
	for hc2 in HASH_COLS:
		var gx: int = hc2[0]
		var gz: int = hc2[1]
		var sha := _col_hash(_col_geom(w, gx, gz))
		lines.append("%d,%d,%s" % [gx, gz, sha])
		master_src += sha
	var mhc := HashingContext.new()
	mhc.start(HashingContext.HASH_SHA256)
	mhc.update(master_src.to_utf8_buffer())
	var master := mhc.finish().hex_encode()

	# regen-vs-load proof: freshly regenerated (1,0) + same dig must hash the
	# same west-edge columns as the disk-loaded ones.
	var rdA2: Dictionary = WorldGen.generate_region(SEED, 0, 0)
	var rdB2: Dictionary = WorldGen.generate_region(SEED, 1, 0)
	WorldGen.set_block(rdB2, DIG_AT.x & 255, DIG_AT.y, DIG_AT.z & 255, Blocks.Id.AIR)
	WorldGen.set_block(rdB2, driver.DIG2.x & 255, driver.DIG2.y, driver.DIG2.z & 255, Blocks.Id.AIR)
	# (the station dig is deterministic from spawn; mirror it into regen
	#  or the audit compares a one-edit world to a two-edit world)
	var regen_src := ""
	for gz in AUDIT_GZ:
		regen_src += _col_hash(L.build_column_geometry(rdB2, 0, gz, {"west": rdA2}))
	var rhc := HashingContext.new()
	rhc.start(HashingContext.HASH_SHA256)
	rhc.update(regen_src.to_utf8_buffer())
	var regen_master := rhc.finish().hex_encode()
	# same three columns from the LOADED/gdr-backed region side of the run
	var load_src := ""
	for gz in AUDIT_GZ:
		load_src += _col_hash(_col_geom(w, 16, gz))
	var lhc := HashingContext.new()
	lhc.start(HashingContext.HASH_SHA256)
	lhc.update(load_src.to_utf8_buffer())
	var load_master := lhc.finish().hex_encode()
	if regen_master != load_master:
		_fail("STREAM_RELOAD_MISMATCH regen=%s loaded=%s" % [regen_master, load_master])
		return
	print("STREAM_RELOAD_MATCH west3=regen==loaded master=%s" % load_master)

	if is_run1:
		var f := FileAccess.open(F1, FileAccess.WRITE)
		for s in lines:
			f.store_line(s)
		f.store_line("master,%s" % master)
		for k in ["plane", "expected", "legacy", "doubles", "water"]:
			f.store_line("seam_%s,%d" % [k, seam[k]])
		f.store_line("run_stats,%d,%d,%d,%.1f" % [st["gen"], st["disk"], st["flushes"], st["worst_frame_ms"]])
		f.close()
		print("STREAM_RUN1_OK master=%s gen=%d disk=%d flushes=%d worst_frame_ms=%.1f cols=%d" % [
			master, st["gen"], st["disk"], st["flushes"], st["worst_frame_ms"], st["cols"]])
		quit(0)
		return

	# run 2: cross-process compare of columns + seam numbers
	var expected_lines := {}
	var f2 := FileAccess.open(F1, FileAccess.READ)
	while not f2.eof_reached():
		var parts := f2.get_line().split(",")
		if parts.size() == 3:
			expected_lines["%s,%s" % [parts[0], parts[1]]] = parts[2]
		elif parts.size() == 2 and parts[0] == "master":
			expected_lines["master"] = parts[1]
		elif parts.size() == 2 and parts[0].begins_with("seam_"):
			expected_lines[parts[0]] = parts[1]
	f2.close()
	var mismatches := 0
	for s in lines:
		var parts := s.split(",")
		if expected_lines.get("%s,%s" % [parts[0], parts[1]], "") != parts[2]:
			mismatches += 1
	if expected_lines.get("master", "") != master:
		mismatches += 1
	for k in ["plane", "doubles"]:
		if expected_lines.get("seam_" + k, "") != str(seam[k]):
			mismatches += 1
	if mismatches > 0:
		_fail("run2 cross-process mismatch: master1=%s master2=%s seam_run1_plane=%s" % [
			str(expected_lines.get("master", "?")), master, str(expected_lines.get("seam_plane", "?"))])
		return
	var fw := FileAccess.open(F2, FileAccess.WRITE)
	for s in lines:
		fw.store_line(s)
	fw.store_line("master,%s" % master)
	fw.close()
	print("STREAM_OK seed=%d worst_frame_ms=%.1f worst_gen_ms=%.1f worst_task_ms=%.1f gen_regions=%d disk_regions=%d flushes=%d cols=%d mismatches=0 master=%s" % [
		SEED, st["worst_frame_ms"], st["worst_gen_ms"], st["worst_task_ms"],
		st["gen"], st["disk"], st["flushes"], st["cols"], master])
	quit(0)
