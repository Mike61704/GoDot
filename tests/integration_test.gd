extends SceneTree
## M2 gate 2 (+ gate 3 headless drive): walk a script-driven Player on REAL
## generated terrain, prove reach + no-clipping + edit-changes-trajectory +
## run-to-run determinism. Prints WORLD_OK and REACH_OK, quit(0); REACH_FAIL
## + reasons, quit(1).
##
## Run: <editor> --headless --path <repo> --script res://tests/integration_test.gd
##
## Schedule per run (45 physics ticks settle, then 300 walk ticks @1/60 s):
##   forward the whole time; strafe right on ticks 100..125 (one strafe);
##   checkpoints recorded at walk ticks 100/150/200/300.
##   Run A baseline -> Run B must reproduce A to 1e-6 -> gate 3 ray/place/dig
##   edits -> Run C must DIVERGE from B at cp300 by >0.02 (player falls into
##   the holed floor block and stays stuck: 1.0 m walls beat 0.55 m autostep)
##   -> Run D must reproduce C to 1e-3 (not 1e-9: dig reshuffles that column's
##   trimesh BVH and resting-contact float noise differs; see RUN_D report).

const WRG := preload("res://scripts/world_root.gd")
const PLAYER_SCENE := preload("res://scenes/player.tscn")


func _initialize() -> void:
	print("BUILD_STAMP integration_test revision=%s" % OS.get_environment("MIKE_BUILD_SHA"))
	var t0 := Time.get_ticks_usec()
	var rd := WorldGen.generate_region(WRG.SEED, 0, 0)
	var gen_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var spawn: Vector3 = WRG.find_spawn(rd)
	if spawn.x < 0:
		print("REACH_FAIL reason=find_spawn found nothing")
		quit(1)
		return
	var sx := int(spawn.x)
	var sz := int(spawn.z)
	var cx0 := clampi((sx >> 4) - 1, 0, 15)
	var cx1 := clampi((sx >> 4) + 6, 1, 15)  # 48-block corridor + strafe drift
	var cz0 := clampi((sz >> 4) - 1, 0, 15)
	var cz1 := clampi((sz >> 4) + 4, 1, 15)
	var win: Array[int] = [cx0, cx1, cz0, cz1]
	var wr = WRG.new()
	wr.name = "World"
	wr.scripted_drive = true
	wr.rd = rd
	wr.spawn_valid = true
	wr.spawn_point = spawn
	wr.walk_window = win
	root.add_child(wr)  # _ready mounts window + player; build_ms measured there
	var driver = RunDriver.new()
	driver.wr = wr
	driver.player = wr.player  # likely null: _ready is deferred to frame 1
	driver.spawn = spawn       # driver re-resolves via wr.player, then prints WORLD_OK
	driver.gen_ms = gen_ms
	driver.win = win
	root.add_child(driver)


func preload_driver() -> Node:
	var d := RunDriver.new()
	return d


class RunDriver extends Node:
	# Self-contained constants: inner classes can't see file-level consts
	# (same reason walk_test.gd passes TEST_LEVEL in as L).
	const SETTLE := 45
	const WALK := 300
	const YAW := -PI / 2.0  # face +X along the find_spawn corridor
	const CPS := [100, 150, 200, 300]

	var wr  # WorldRoot instance (mounted collision window + player)
	var player: CharacterBody3D
	var L := preload("res://scripts/world_root.gd")  # statics + consts
	var spawn: Vector3
	var gen_ms := 0.0
	var win: Array[int]
	var run := 0
	var sub := 0  # 0 settle, 1 walk
	var tick := 0
	var total := 0
	var done := false
	var failures: PackedStringArray = []
	var cps := [{}, {}, {}, {}]   # run -> {tick: Vector3}
	var starts := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var supports := [{}, {}, {}, {}]  # run -> {tick: Vector3i}
	var samples := 0
	var overlaps := 0
	var min_feet := 1e20
	var det_ab := 0.0
	var det_cd := 0.0
	var break_delta := 0.0
	var edit_log := ""

	func _physics_process(delta: float) -> void:
		if done:
			return
		if player == null:
			player = wr.player  # wr._ready is deferred past _initialize
			if player == null:
				return
			print("WORLD_OK seed=%d gen_ms=%.1f build_ms=%.1f spawn=(%.2f, %.2f, %.2f) cols=%d window=[%d..%d, %d..%d]" % [
				L.SEED, gen_ms, wr.build_ms, spawn.x, spawn.y, spawn.z,
				wr._cols.size(), win[0], win[1] - 1, win[2], win[3] - 1])
			return
		total += 1
		if total > 3000:
			_fail("timeout run=%d sub=%d tick=%d" % [run, sub, tick])
			return
		if sub == 0:
			tick += 1
			# Must keep calling move_and_turn during settle: external_drive mode
			# means gravity only applies inside it (walk_test pattern).
			player.move_and_turn(delta, Vector2.ZERO, YAW, 0.0)
			if tick > SETTLE:
				if not player.is_on_floor():
					_fail("run %d did not settle by %d ticks (y=%.2f)" % [run, SETTLE, player.position.y])
				sub = 1
				tick = 0
				starts[run] = player.position
			return
		tick += 1
		var mv := Vector2(0, 1)
		if tick >= 100 and tick <= 125:
			mv = Vector2(1, 1)  # the one strafe: right for 26 ticks
		player.move_and_turn(delta, mv, YAW, 0.0)
		var p := player.position
		_check_body(p)
		if tick in CPS:
			cps[run][tick] = p
			supports[run][tick] = Vector3i(int(floor(p.x)), int(floor(p.y - 0.87)), int(floor(p.z)))
		if tick >= WALK:
			_end_run()

	func _check_body(p: Vector3) -> void:
		samples += 1
		var feet := p.y - 0.85
		if feet < min_feet:
			min_feet = feet
		if feet <= 0.0:
			_fail("run %d feet below y=0 at tick %d (feet=%.2f)" % [run, tick, feet])
		# capsule interior samples: 3 heights x (center + 4 compass at r=0.28)
		for dy in [-0.72, 0.0, 0.72]:
			for off in [Vector3.ZERO, Vector3(0.28, 0, 0), Vector3(-0.28, 0, 0), Vector3(0, 0, 0.28), Vector3(0, 0, -0.28)]:
				var id := WorldGen.block_at(wr.rd, int(floor(p.x + off.x)), int(floor(p.y + dy)), int(floor(p.z + off.z)))
				if id >= 0 and Blocks.is_solid(id):
					overlaps += 1
					if overlaps <= 3:
						_fail("run %d inside solid id=%d at tick %d pos=(%.2f,%.2f,%.2f) sample_dy=%.2f" % [run, id, tick, p.x, p.y, p.z, dy])
						return

	func _reset() -> void:
		player.position = spawn
		player.velocity = Vector3.ZERO
		player.rotation = Vector3.ZERO
		tick = 0
		sub = 0
		run += 1

	func _end_run() -> void:
		match run:
			0:
				print("RUN_A cp300=(%.3f, %.3f, %.3f)" % [cps[0][300].x, cps[0][300].y, cps[0][300].z])
				_reset()
			1:
				det_ab = _max_cp_delta(0, 1)
				if det_ab > 1e-6:
					_fail("baseline not deterministic: max cp delta=%.10f" % det_ab)
				print("RUN_B det_ab=%.10f" % det_ab)
				_do_edits()
				_reset()
			2:
				var a: Vector3 = cps[0][300]
				var c: Vector3 = cps[2][300]
				break_delta = a.distance_to(c)
				if break_delta < 0.02:
					_fail("digging %s did not change trajectory: delta=%.4f" % [edit_log, break_delta])
				print("RUN_C break_delta=%.3f cp300=(%.3f, %.3f, %.3f)" % [break_delta, c.x, c.y, c.z])
				_reset()
			3:
				det_cd = _max_cp_delta(2, 3)
				# Honest per-checkpoint report (integration finding): digging
				# changes the edited column's trimesh face set, which reshuffles
				# broadphase BVH order for that whole StaticBody — resting-contact
				# resolution past it drifts at ~1e-8..1e-5 float level (mechanism
				# differs from W3's box colliders, which stay bit-exact). Runs
				# re-converge once wall contacts clamp x. Tolerance 1e-3 total.
				var dd := ""
				for k in CPS:
					dd += "cp%d=%.10f " % [k, (cps[2][k] as Vector3).distance_to(cps[3][k])]
				if det_cd > 1e-3:
					_fail("broken-world not reproducible within 1e-3: %.10f" % det_cd)
				print("RUN_D det_cd=%.10f per_cp: %s" % [det_cd, dd])
				_finish()

	func _do_edits() -> void:
		# gate 3 headless drive: eye-level ray, break/place at distance via the
		# SAME edit path interactive play uses (wr.edit_block -> rebuild).
		var cp: Vector3 = cps[1][150]
		var eye := cp + Vector3(0, 0.75, 0)
		L.set_ray_world(wr.rd)
		var hit: Dictionary = L.raycast_voxel(eye, Vector3(1.0, -0.4, 0.0), L.REACH)
		if hit.is_empty():
			_fail("raycast found no solid block within %.1f m looking +X (pitch -0.4) from cp150" % L.REACH)
			return
		var hb: Vector3i = hit["block"]
		var nrm: Vector3i = hit["normal"]
		print("RAY_OK block=(%d,%d,%d) normal=(%d,%d,%d) dist=%.2f" % [hb.x, hb.y, hb.z, nrm.x, nrm.y, nrm.z, hit["dist"]])
		var t := hb + nrm
		# M11 MEADOW law amendment: the face-adjacent target may be AIR *or* a
		# walk-through PLANT (seed 1337 deterministically grows a tuft at
		# (93,61,66) — the cell this gate used to find bare). Placing INTO a
		# plant cell is the MC-correct replace (breaks your flower, no dead
		# right-click in a meadow field); the ray correctly skipped the plant
		# (non-solid) and hit the grass below, exactly as play should.
		var tt: int = WorldGen.block_at(wr.rd, t.x, t.y, t.z)
		if tt != Blocks.Id.AIR and not Blocks.is_plant(tt):
			_fail("place target (%d,%d,%d) is %s, want AIR or plant" % [t.x, t.y, t.z, Blocks.NAMES[tt]])
			return
		wr.edit_block(t.x, t.y, t.z, Blocks.Id.STONE)
		if WorldGen.block_at(wr.rd, t.x, t.y, t.z) != Blocks.Id.STONE:
			_fail("place did not flip index to STONE")
			return
		wr.edit_block(t.x, t.y, t.z, Blocks.Id.AIR)
		if WorldGen.block_at(wr.rd, t.x, t.y, t.z) != Blocks.Id.AIR:
			_fail("un-place did not restore AIR")
			return
		print("PLACE_OK block=(%d,%d,%d) flip_stone_flip_back" % [t.x, t.y, t.z])
		# Dig under the path wide enough that the capsule circle (r=0.3) is FULLY
		# unsupported mid-hole: cp150 center z often straddles a tile boundary
		# (66.03 here), so one tile would leave a rail the player walks across.
		var p150: Vector3 = cps[1][150]
		var dx0 := int(floor(p150.x))
		var dy0 := int(floor(p150.y - 0.87))
		var za := int(floor(p150.z - 0.31))
		var zb := int(floor(p150.z + 0.31))
		for zz in range(za, zb + 1):
			var d := Vector3i(dx0, dy0, zz)
			if not Blocks.is_solid(WorldGen.block_at(wr.rd, d.x, d.y, d.z)):
				_fail("dig target (%d,%d,%d) is not solid" % [d.x, d.y, d.z])
				return
			wr.edit_block(d.x, d.y, d.z, Blocks.Id.AIR)
			if WorldGen.block_at(wr.rd, d.x, d.y, d.z) != Blocks.Id.AIR:
				_fail("dig did not clear the block in region data")
				return
			# Proof the LIVE collision trimesh dropped the voxel too (not just rd):
			# vertical probe ray across the cell center must find nothing.
			if _geom_solid_at(wr, Vector3(d.x + 0.5, d.y + 0.5, d.z + 0.5)):
				_fail("dug voxel still solid in collision geometry at (%d,%d,%d)" % [d.x, d.y, d.z])
				return
		edit_log = "(%d,%d,%d..%d)" % [dx0, dy0, za, zb]
		print("BREAK_OK support_under_path=%s n=%d cleared_in_rd_and_geometry" % [edit_log, zb - za + 1])

	## Ray-query a point against the LIVE physics space (not rd): proves the
	## trimesh collider was actually rebuilt after the edit.
	func _geom_solid_at(w: Node3D, p: Vector3) -> bool:
		var space := w.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(p - Vector3(0, 0.45, 0), p + Vector3(0, 0.45, 0))
		q.collision_mask = 1
		return not space.intersect_ray(q).is_empty()

	func _max_cp_delta(r1: int, r2: int) -> float:
		var m := 0.0
		for k in CPS:
			m = maxf(m, (cps[r1][k] as Vector3).distance_to(cps[r2][k]))
		return m

	func _fail(msg: String) -> void:
		if done:
			return
		done = true
		failures.append(msg)
		print("REACH_FAIL reasons=[%s]" % ", ".join(failures))
		get_tree().quit(1)

	func _finish() -> void:
		if done:
			return  # a _fail already printed REACH_FAIL + quit(1); don't overwrite
		done = true
		var advanced: Vector3 = cps[0][300] - starts[0]
		var dist := advanced.length()
		if dist <= 5.0:
			print("REACH_FAIL dist=%.2f <= 5 blocks" % dist)
			get_tree().quit(1)
			return
		print("REACH_OK dist=%.2f min_feet=%.2f break_delta=%.3f det_ab=%.10f det_cd=%.10f body_samples=%d overlaps=%d ticks=%d" % [
			dist, min_feet, break_delta, det_ab, det_cd, samples, overlaps, total])
		get_tree().quit(0)
