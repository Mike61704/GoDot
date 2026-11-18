extends SceneTree
## M5a profiling bench (card: "profile before buying threads"). Measures,
## headless, on the real code paths WorldRoot streaming uses after boot:
##   - WorldGen.generate_region cost (whole region, main thread)
##   - build_column_geometry cost distribution (mesh merge + collision shape)
##   - node assembly + add_child cost per column (what stays main-thread)
##   - RegionIO save/load cost (disk boot path + flush_all_loaded cost)
##   - WorkerThreadPool parallel gen: wall time + byte-identical determinism
## Run: <editor> --headless --path <repo> --script res://tests/perf_bench.gd
## Prints BENCH_* lines; no pins, no failures asserted here (decision tool).

const L := preload("res://scripts/world_root.gd")
const S := 4242
const BENCH_DIR := "res://cache/bench_perf"

var _rd: Dictionary = {}          # region (0,0) for col/mount/io phases
var _gen_serial_us := 0           # reference serial gen cost
var _results: Array = []          # worker gen slots
var _task_ids: Array = []
var _t_wall := 0


func _initialize() -> void:
	print("BENCH_CORES n=%d name=%s" % [OS.get_processor_count(), OS.get_processor_name()])
	var t := Time.get_ticks_usec()
	_rd = WorldGen.generate_region(S, 0, 0)
	var gen_us := Time.get_ticks_usec() - t
	_gen_serial_us = gen_us
	print("BENCH_GEN main_us=%d" % gen_us)
	# second + third region (fresh instances, warm caches)
	t = Time.get_ticks_usec()
	var rd1 := WorldGen.generate_region(S, 1, 0)
	print("BENCH_GEN2 main_us=%d" % (Time.get_ticks_usec() - t))
	t = Time.get_ticks_usec()
	var rd2 := WorldGen.generate_region(S, -3, 5)
	print("BENCH_GEN3 main_us=%d" % (Time.get_ticks_usec() - t))
	rd1 = {}
	rd2 = {}
	_cols_phase()
	_mount_phase()
	_io_phase()
	_pool_phase()


# ---- column geometry cost --------------------------------------------------
func _cols_phase() -> void:
	var times: Array[int] = []
	var tris := 0
	for cz in 4:
		for cx in 8:
			var tc := Time.get_ticks_usec()
			var g: Dictionary = L.build_column_geometry(_rd, cx, cz, {})
			var us: int = Time.get_ticks_usec() - tc
			times.append(us)
			tris += int(g["indices"].size()) / 3
	var mn: int = times.min()
	var mx: int = times.max()
	var sum := 0
	for x in times:
		sum += x
	var sorted := times.duplicate()
	sorted.sort()
	print("BENCH_COLS n=%d avg_us=%d min_us=%d p50_us=%d p90_us=%d max_us=%d tris_sampled=%d" % [
		times.size(), sum / times.size(), mn, sorted[sorted.size() / 2],
		sorted[int(sorted.size() * 0.9)], mx, tris])
	# second band (different terrain mix, y-chunk 1)
	var times2: Array[int] = []
	for cz in range(4, 8):
		for cx in range(8, 16):
			var tc := Time.get_ticks_usec()
			var g: Dictionary = L.build_column_geometry(_rd, cx, cz, {})
			var us: int = Time.get_ticks_usec() - tc
			times2.append(us)
	var s2 := 0
	for x in times2:
		s2 += x
	var mx2: int = times2.max()
	print("BENCH_COLS2 n=%d avg_us=%d max_us=%d" % [times2.size(), s2 / times2.size(), mx2])


# ---- node assembly + add_child (the main-thread residual cost) -------------
func _mount_phase() -> void:
	var host := Node3D.new()
	host.name = "BenchHost"
	root.add_child(host)
	var times_geo: Array[int] = []
	var times_all: Array[int] = []
	for cz in 4:
		for cx in 4:
			var tc := Time.get_ticks_usec()
			var g: Dictionary = L.build_column_geometry(_rd, cx, cz, {})
			var tmid: int = Time.get_ticks_usec()
			var node := Node3D.new()
			var mesh: ArrayMesh = g["mesh"]
			if mesh.get_surface_count() > 0:
				var mi := MeshInstance3D.new()
				mi.mesh = mesh
				node.add_child(mi)
			if g["shape"] != null:
				var body := StaticBody3D.new()
				body.collision_layer = 1
				body.collision_mask = 1
				var cs := CollisionShape3D.new()
				cs.shape = g["shape"]
				body.add_child(cs)
				node.add_child(body)
			host.add_child(node)
			var tend: int = Time.get_ticks_usec()
			times_geo.append(tmid - tc)
			times_all.append(tend - tc)
	var sa := 0
	var sg := 0
	for x in times_all:
		sa += x
	for x in times_geo:
		sg += x
	var mxa: int = times_all.max()
	var mxg: int = times_geo.max()
	print("BENCH_MOUNT n=%d geo_avg_us=%d geo_max_us=%d full_avg_us=%d full_max_us=%d (full = geo + nodes + add_child)" % [
		times_all.size(), sg / times_geo.size(), mxg, sa / times_all.size(), mxa])
	root.remove_child(host)
	host.free()


# ---- region io ---------------------------------------------------------------
func _io_phase() -> void:
	DirAccess.make_dir_recursive_absolute(BENCH_DIR.path_join("seed_%d" % S))
	var p := RegionIO.region_path(BENCH_DIR, S, 9, 9)
	var t := Time.get_ticks_usec()
	var err := RegionIO.save_region(p, _rd)
	var save_us := Time.get_ticks_usec() - t
	var bytes := FileAccess.get_file_as_bytes(p)
	t = Time.get_ticks_usec()
	var got: Dictionary = RegionIO.load_region(p)
	var load_us := Time.get_ticks_usec() - t
	var ok: bool = not got.is_empty() and got["blocks"] == _rd["blocks"]
	print("BENCH_IO err=%d bytes=%d save_us=%d load_us=%d reload_identical=%s" % [
		err, bytes.size(), save_us, load_us, str(ok)])


# ---- worker pool parallel gen ------------------------------------------------
func _pool_phase() -> void:
	_results.resize(8)
	var cells := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	_t_wall = Time.get_ticks_usec()
	for i in 8:
		var c: Vector2i = cells[i]
		_task_ids.append(WorkerThreadPool.add_task(
			_gen_task.bind(i, c.x, c.y), true, "bench_gen_%d" % i))


func _gen_task(i: int, rx: int, rz: int) -> void:
	# Pure data: no scene-tree, no rendering; writes one pre-sized Array slot.
	_results[i] = WorldGen.generate_region(S, rx, rz)


func _process(_dt: float) -> bool:
	if _results.size() < 8 or _results.count(null) > 0:
		return false
	var wall := Time.get_ticks_usec() - _t_wall
	# determinism: worker results must be byte-identical to the same main-gen calls
	var det: bool = true
	var ref0 := WorldGen.generate_region(S, 1, 0)
	if (ref0["blocks"] as PackedByteArray) != (_results[0]["blocks"] as PackedByteArray):
		det = false
	if (ref0["heightmap"] as PackedByteArray) != (_results[0]["heightmap"] as PackedByteArray):
		det = false
	var ref7 := WorldGen.generate_region(S, -1, -1)
	if (ref7["blocks"] as PackedByteArray) != (_results[7]["blocks"] as PackedByteArray):
		det = false
	for id in _task_ids:
		WorkerThreadPool.wait_for_task_completion(id)
	print("BENCH_POOL n=8 wall_us=%d serial_equiv_us=%d speedup=%.2fx det=%s" % [
		wall, 8 * (_gen_serial_us if _gen_serial_us > 0 else 1),
		(8.0 * (_gen_serial_us if _gen_serial_us > 0 else 1)) / float(wall), str(det)])
	DirAccess.remove_absolute(BENCH_DIR.path_join("seed_%d" % S).path_join("r_9_9.gdr"))
	DirAccess.remove_absolute(BENCH_DIR.path_join("seed_%d" % S))
	DirAccess.remove_absolute(BENCH_DIR)
	print("BENCH_DONE")
	return true  # quit (SceneTree _process returning true ends the run)
