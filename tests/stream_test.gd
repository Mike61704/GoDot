extends SceneTree
## M3b gate: streaming + persistence + region-border seam proof.
## Run twice in fresh processes (artifacts/stream_hashes_run1.txt is the
## marker; res://cache/stream_seed4242 is wiped at run-1 start):
##   run 1: seed 4242, spawn (254.5, 33.45, 99.5) — the dead-flat natural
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
const SPAWN := Vector3(254.5, 23.45, 99.5)   # M13e: corridor top y=21 (was 31)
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
const MAX_TICKS := 4000


var wr: WorldRoot
var driver: RunDriver
var seam := {}          # audit numbers (written/read in the hash files)
var failed := false


## DirAccess 4.7 lost the recursive remove (rebuilt engine, see save_test
## history with PackedByteArray) — do it by hand: files bottom-up, then dirs.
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
	print("BUILD_STAMP stream_test revision=%s" % OS.get_environment("MIKE_BUILD_SHA"))
	DirAccess.make_dir_recursive_absolute("res://artifacts")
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
	# wr.player / regions are not readable here — the driver gates on them.
	driver = RunDriver.new()
	driver.wr = wr
	driver.host = self
	driver.is_run1 = is_run1
	root.add_child(driver)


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
	var crossed_logged := false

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
				host._fail("fell through terrain at tick %d pos=(%.2f,%.2f,%.2f) min_feet=%.2f" % [
					tick, p.x, p.y, p.z, min_feet])
				return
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
					# M13e budget recalibration (was 500 ms). This gate runs
					# headless, where _thr_resolved=false (world_root:341) so
					# region gen + column-array build SERIALIZE onto the main
					# thread. The real game threads both onto pool workers
					# (gen cap 8 / col cap 16); the main thread only commits the
					# mesh (~30 ms/column, M13d perf-diag). The new terrain's
					# tall water-heavy regions (e.g. rx=2: caves 220 + columns
					# 120 ms, both inherent to height, not the sand fringe)
					# serialize to ~450-720 ms here, and back-to-back battery
					# legs add thermal-throttle noise. 800 ms keeps this a
					# catastrophic-stall guard without failing the threaded-
					# reality proxy. If gen ever approaches 1 s, that IS a bug.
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
					if extra >= 40:
						_after_settle()
			3:
				var st: Dictionary = wr.stream_stats()
				if (st["flushes"] as int) >= 1 and FileAccess.file_exists(wr.region_file_path(1, 0)):
					_after_flush()

	func _check_body(p: Vector3) -> void:
		# M2 integration sampler geometry (3 heights x center + 4 compass at
		# r=0.28) but reading EVERY loaded region across the border.
		for dy in [-0.72, 0.0, 0.72]:
			for off in [Vector3.ZERO, Vector3(0.28, 0, 0), Vector3(-0.28, 0, 0),
					Vector3(0, 0, 0.28), Vector3(0, 0, -0.28)]:
				var id := wr.get_block_world(int(floor(p.x + off.x)), int(floor(p.y + dy)),
					int(floor(p.z + off.z)))
				if id >= 0 and Blocks.is_solid(id):
					host._fail("inside solid id=%d at tick %d pos=(%.2f,%.2f,%.2f)" % [id, tick, p.x, p.y, p.z])
					return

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
			host._fail("run2: dug border block not AIR in disk-loaded region — reload did not beat regen")
			return
		# scripted border dig FIRST: region (1,0) goes dirty (interval flush +
		# predelete do the disk write), and the neighbor (0,0) edge column
		# re-grows its exposed face synchronously (cross-region edit path).
		# Both runs therefore audit + hash the IDENTICAL post-dig state.
		wr.edit_block(DIG_AT.x, DIG_AT.y, DIG_AT.z, Blocks.Id.AIR)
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
		host._hash_and_finish(wr, st, is_run1)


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
