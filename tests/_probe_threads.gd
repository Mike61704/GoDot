extends SceneTree
## Probe: WHY did 8 parallel WorldGen tasks not parallelize? Records
## per-task [start_us, end_us, thread_id] and reports overlap + wall.
## Variants: A = static call via global class (WorldGen.generate_region),
##           B = instance call via WorldGen.new()._generate path.

const S := 4242
const CELLS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var _stamps: Array = []
var _results: Array = []
var _ids_a: Array = []
var _ids_b: Array = []
var _t_wall := 0
var _phase := 0  # 0 = waiting A, 1 = waiting B


func _initialize() -> void:
	# warm: one gen on main so class resolution/noise caches are hot before the probe
	var rd := WorldGen.generate_region(S, 500, 500)
	print("PROBE_WARM done")
	_run_a()


func _run_a() -> void:
	_phase = 0
	_stamps.resize(8)
	_results.resize(8)
	for i in 8:
		_stamps[i] = null
		_results[i] = null
	_t_wall = Time.get_ticks_usec()
	_ids_a.clear()
	for i in 8:
		_ids_a.append(WorkerThreadPool.add_task(_task_a.bind(i), true, "probe_a_%d" % i))


func _task_a(i: int) -> void:
	var t0 := Time.get_ticks_usec()
	var id0 := OS.get_thread_caller_id()
	var rd: Dictionary = WorldGen.generate_region(S, CELLS[i].x, CELLS[i].y)
	var t1 := Time.get_ticks_usec()
	_stamps[i] = [t0, t1, id0]
	_results[i] = rd


# Variant B: instance-style call (script resource preloaded, new() on worker)
func _run_b() -> void:
	_phase = 1
	for i in 8:
		_stamps[i] = null
		_results[i] = null
	_t_wall = Time.get_ticks_usec()
	_ids_b.clear()
	for i in 8:
		_ids_b.append(WorkerThreadPool.add_task(_task_b.bind(i), true, "probe_b_%d" % i))


func _task_b(i: int) -> void:
	var t0 := Time.get_ticks_usec()
	var id0 := OS.get_thread_caller_id()
	var wg = WorldGen.new()
	wg._setup(S)
	var rd: Dictionary = wg._generate(CELLS[i].x, CELLS[i].y)
	var t1 := Time.get_ticks_usec()
	_stamps[i] = [t0, t1, id0]
	_results[i] = rd


func _report(tag: String, ids: Array) -> void:
	var wall := Time.get_ticks_usec() - _t_wall
	var lo := 0
	var hi := 1 << 62
	var serial_sum := 0
	var threads := {}
	var parts: Array[String] = []
	for s in _stamps:
		var st: Array = s
		lo = mini(lo, int(st[0]))
		hi = maxi(hi, int(st[1]))
		serial_sum += int(st[1]) - int(st[0])
		threads[int(st[2])] = true
		parts.append("%d..%d" % [int(st[0]) - _t_wall, int(st[1]) - _t_wall])
	parts.sort()
	for id in ids:
		WorkerThreadPool.wait_for_task_completion(id)
	print("PROBE_%s wall_us=%d span_us=%d serial_sum_us=%d threads=%d" % [
		tag, wall, hi - lo, serial_sum, threads.size()])
	print("PROBE_%s_windows %s" % [tag, " ".join(parts)])


func _process(_dt: float) -> bool:
	if _stamps.count(null) > 0:
		return false
	_report("A" if _phase == 0 else "B", _ids_a if _phase == 0 else _ids_b)
	if _phase == 0:
		_run_b()
		return false
	print("PROBE_DONE")
	return true
