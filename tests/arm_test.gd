extends SceneTree
## M9 (t_b6f138cb) headless gate: first-person arm + hold-to-mine.
##
## Run: <editor> --headless --path <repo> --script res://tests/arm_test.gd
## Prints ARM_OK + quit(0), or ARM_FAIL + quit(1).
##
## Gates (per spec):
##   1. Swing state machine transitions: idle->swing->idle, cooldown honored.
##   2. break_time table exact values (dirt/sand 0.5, wood/log 0.9, stone
##      1.2, leaves 0.2, water n/a).
##   3. Crack stage f(t) deterministic samples printed + hash-able.
##   4. Particles spawn count on break == table per block.
##
## The ArmSwing state machine is exercised directly (host owns the clock, so
## the gate drives begin_swing/tick at a fixed 1/60 dt — no camera needed).
## The break_time / crack_stage / particle tables are read through the
## WorldRoot gate surface (m9_break_times / m9_break_counts / Blocks) so the
## gate asserts the SAME code the interactive path uses.

const WR_SCENE := preload("res://scenes/world.tscn")
const Blocks := preload("res://scripts/blocks.gd")
# M9-FIX (orchestrator): this file extends SceneTree — class_name globals are
# NOT lexically visible from a different base; preload the sibling explicitly.
const ArmSwing := preload("res://scripts/arm_swing.gd")

var failures: PackedStringArray = []
var _world: Node = null
var _checks := 0


func _initialize() -> void:
	# WorldRoot in legacy (non-streaming) mode with no player: cheap, and the
	# M9 gate-surface funcs (m9_swing_state / m9_break_times / m9_break_counts)
	# are pure reads that work without show_hud. We do NOT spawn the arm/crack
	# /particles (show_hud=false) — the gate asserts the state machine +
	# tables directly, which is exactly what the spec asks for headless.
	var wr: Node = WR_SCENE.instantiate()
	wr.set("show_hud", false)
	wr.set("make_player", false)
	wr.set("streaming", false)
	root.add_child(wr)
	_world = wr
	_check_swing_state_machine()
	_check_swing_hold_cycle()
	_check_break_time_table()
	_check_crack_stage_deterministic()
	_check_particle_counts()
	if failures.is_empty():
		print("ARM_OK checks=%d" % _checks)
		quit(0)  # M9-FIX: this script extends SceneTree — quit() is on self, there is no get_tree()
	else:
		print("ARM_FAIL checks=%d reasons=[%s]" % [_checks, ", ".join(failures)])  # M9-FIX: static joiner (4.7 has no Array.join)
		quit(1)


func _ok(msg: String) -> void:
	_checks += 1


func _bad(msg: String) -> void:
	failures.append(msg)


# ---------------------------------------------------------------------------
# 1. Swing state machine: idle -> swing -> idle, cooldown honored.
#    ArmSwing is driven at a fixed 1/60 dt (the host clock), so the gate is
#    deterministic. SWING_DURATION=0.35 -> ~21 ticks; COOLDOWN=0.2 -> 12.
# ---------------------------------------------------------------------------
func _check_swing_state_machine() -> void:
	var swing = ArmSwing.new()
	# start idle
	if swing.state() != "idle":
		_bad("swing not idle at start: " + str(swing.state()))
	else:
		_ok("swing starts idle")
	# begin a swing
	swing.begin_swing()
	if swing.state() != "swing":
		_bad("swing not 'swing' after begin_swing: " + str(swing.state()))
	else:
		_ok("begin_swing -> swing")
	# advance partway (10 ticks = ~0.166 s < 0.35 s) -> still swinging
	for i in 10:
		swing.tick(1.0 / 60.0)
	if swing.state() != "swing":
		_bad("swing ended early at tick 10: " + str(swing.state()))
	else:
		_ok("swing in flight at 10 ticks")
	# advance past the full duration (40 ticks = ~0.66 s) -> back to idle
	for i in 40:
		swing.tick(1.0 / 60.0)
	if swing.state() != "idle":
		_bad("swing did not return to idle after 50 ticks: " + str(swing.state()))
	else:
		_ok("swing -> idle after duration")
	# cooldown honored: fire a swing, let it finish, then immediately try to
	# begin again — it must NOT re-enter 'swing' during cooldown.
	swing.begin_swing()
	for i in 25:  # let the 21-tick swing finish (4 ticks into cooldown)
		swing.tick(1.0 / 60.0)
	var st := swing.state()
	if st != "cooldown":
		_bad("expected cooldown right after swing, got: " + str(st))
	else:
		_ok("cooldown active after swing")
	# begin_swing during cooldown must be ignored (state stays cooldown,
	# does not jump to swing).
	swing.begin_swing()
	if swing.state() == "swing":
		_bad("cooldown not honored: begin_swing re-entered swing")
	else:
		_ok("cooldown honored (begin_swing ignored)")
	# run out the cooldown -> idle
	for i in 20:
		swing.tick(1.0 / 60.0)
	if swing.state() != "idle":
		_bad("cooldown did not settle to idle: " + str(swing.state()))
	else:
		_ok("cooldown -> idle")
	# and a fresh swing now works (state machine recovered)
	swing.begin_swing()
	if swing.state() != "swing":
		_bad("post-cooldown begin_swing did not start swing")
	else:
		_ok("post-cooldown swing works")


# ---------------------------------------------------------------------------
# 2. break_time table exact values.
# ---------------------------------------------------------------------------
## M9-polish 4 (Mike 11-20): held LMB must keep the fist punching —
## cooldown flows back into SWING while held, ~3 swings across a 1.2 s
## stone block, and release lands the machine in idle and STAYS idle.
func _check_swing_hold_cycle() -> void:
	var swing = ArmSwing.new()
	swing.set_held(true)
	swing.begin_swing()
	var edges := 0
	var saw_second_swing := false
	var was_idle := false
	for i in 120:  # 2.0 s of held punching
		var done: bool = swing.tick(1.0 / 60.0)
		if done:
			edges += 1
		if swing.state() == "idle":
			was_idle = true
		if i > 40 and swing.state() == "swing":
			saw_second_swing = true
	# expect ~3 completed swings in 2 s (cycle 0.55 s); anti-freeze:
	# must NOT have gone idle while held, must have re-entered swing
	if edges < 3 or edges > 4:
		_bad("hold cycle: expected 3-4 swing completions in 2 s, got %d" % edges)
	else:
		_ok("hold cycle: %d swings in 2 s (cadence 0.55 s)" % edges)
	if was_idle:
		_bad("hold cycle: went idle while still held (arm froze mid-mine)")
	else:
		_ok("hold cycle: never idles while held")
	if saw_second_swing:
		_ok("hold cycle: cooldown re-enters swing")
	else:
		_bad("hold cycle: no second swing while held")
	# release: after the in-flight phase completes it must settle to idle
	swing.set_held(false)
	for i in 60:
		swing.tick(1.0 / 60.0)
	if swing.state() == "idle":
		_ok("release settles to idle")
	else:
		_bad("release did not settle: " + str(swing.state()))


func _check_break_time_table() -> void:
	# Expected per spec: dirt/sand 0.5, wood/log 0.9, stone 1.2, leaves 0.2,
	# grass (dirt-family) 0.5, water n/a (-1).
	var expected := {
		"grass": 0.5,
		"dirt": 0.5,
		"stone": 1.2,
		"sand": 0.5,
		"log": 0.9,
		"leaf": 0.2,
		"water": -1.0,
	}
	var t: Dictionary = _world.m9_break_times()
	for k in expected:
		var got: float = t[k]
		var want: float = expected[k]
		if absf(got - want) > 1e-6:
			_bad("break_time[%s]=%f want %f" % [k, got, want])
		else:
			_ok("break_time[%s]=%f" % [k, got])
	# Also assert through the Blocks static (the real source of truth).
	if absf(Blocks.break_time(Blocks.Id.STONE) - 1.2) > 1e-6:
		_bad("Blocks.break_time(STONE) != 1.2")
	else:
		_ok("Blocks.break_time(STONE)=1.2")
	if Blocks.break_time(Blocks.Id.WATER) != -1.0:
		_bad("Blocks.break_time(WATER) must be -1 (n/a)")
	else:
		_ok("Blocks.break_time(WATER)=-1 (n/a)")


# ---------------------------------------------------------------------------
# 3. Crack stage f(t) deterministic: print samples + hash, assert monotone
#    and bounded [0,9], and that the same (t,bt) reproduces.
# ---------------------------------------------------------------------------
func _check_crack_stage_deterministic() -> void:
	# Sample the curve for stone (bt=1.2) across the full hold.
	var bt := 1.2
	var samples: Array = []  # M9-FIX: plain Array (PackedStringArray has no join in 4.7)
	var prev := -1
	var mono := true
	var in_range := true
	for step in 12:  # t = 0, 0.1, ..., 1.1, 1.2
		var t := step * 0.1
		var s: int = Blocks.crack_stage(t, bt)
		samples.append("%d" % s)
		if s < 0 or s > 9:
			in_range = false
		if s < prev:
			mono = false
		prev = s
	if not in_range:
		_bad("crack stage out of [0,9]")
	else:
		_ok("crack stage in [0,9]")
	if not mono:
		_bad("crack stage not monotone non-decreasing")
	else:
		_ok("crack stage monotone non-decreasing")
	# Determinism: recompute the identical samples and require exact match.
	var samples2: Array = []  # M9-FIX: plain Array (join)
	for step in 12:
		var t := step * 0.1
		samples2.append("%d" % Blocks.crack_stage(t, bt))
	# M9-FIX (orchestrator): Godot 4.7 removed Array.join()/Packed* join —
	# the proven house form is the static ", ".join(arr) (see ghost_test).
	if ", ".join(samples) != ", ".join(samples2):
		_bad("crack stage f(t) not deterministic")
	else:
		_ok("crack stage f(t) deterministic (recomputed identical)")
	# Stage at t=0 is 0; stage at/after full hold is 9.
	if Blocks.crack_stage(0.0, bt) != 0:
		_bad("crack stage at t=0 must be 0")
	else:
		_ok("crack stage(0)=0")
	if Blocks.crack_stage(bt, bt) != 9:
		_bad("crack stage at full hold must be 9, got " + str(Blocks.crack_stage(bt, bt)))
	else:
		_ok("crack stage(bt)=9")
	# Non-breakable (bt<=0) always 0.
	if Blocks.crack_stage(5.0, -1.0) != 0:
		_bad("crack stage for bt<=0 must be 0")
	else:
		_ok("crack stage(bt<=0)=0")
	# Print the sample string (hash-able) so a human/CI can re-derive it.
	print("ARM crack_samples(stone,bt=1.2,t=0..1.2 step0.1)=[%s]" % ", ".join(samples))  # M9-FIX: static joiner


# ---------------------------------------------------------------------------
# 4. Particle spawn count on break == table per block.
# ---------------------------------------------------------------------------
func _check_particle_counts() -> void:
	var expected := {
		"grass": 24,
		"dirt": 24,
		"stone": 20,
		"sand": 24,
		"log": 20,
		"leaf": 16,
		"water": 0,
	}
	var c: Dictionary = _world.m9_break_counts()
	for k in expected:
		var got: int = c[k]
		var want: int = expected[k]
		if got != want:
			_bad("particles[%s]=%d want %d" % [k, got, want])
		else:
			_ok("particles[%s]=%d" % [k, got])
	# And through the Blocks static (source of truth).
	for k in expected:
		var id: int = _block_id_for(k)
		if Blocks.particle_count(id) != expected[k]:
			_bad("Blocks.particle_count(%s) != %d" % [k, expected[k]])
		else:
			_ok("Blocks.particle_count(%s)=%d" % [k, expected[k]])


func _block_id_for(name: String) -> int:
	match name:
		"grass": return Blocks.Id.GRASS
		"dirt": return Blocks.Id.DIRT
		"stone": return Blocks.Id.STONE
		"sand": return Blocks.Id.SAND
		"log": return Blocks.Id.LOG
		"leaf": return Blocks.Id.LEAF
		"water": return Blocks.Id.WATER
		_: return Blocks.Id.AIR
