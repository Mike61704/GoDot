class_name ArmSwing
extends RefCounted
## M9 (t_b6f138cb): first-person arm swing state machine.
##
## Contract (shared by tests/arm_test.gd AND WorldRoot._m9_tick — both were
## written against THIS shape; the worker's first draft diverged, orchestrator
## unified them 11-20 14:58):
##
##   IDLE --begin_swing()--> SWING(0.35s) --auto--> COOLDOWN(0.2s) --auto--> IDLE
##
## * state() -> String: "idle" | "swing" | "cooldown" (gate asserts on these).
## * begin_swing(): starts a swing only from IDLE. During SWING and COOLDOWN
##   it is ignored (swing pacing / anti spam-fire).
## * tick(delta): advance the machine by one physics step's delta. Returns
##   true exactly on the tick that SWING -> COOLDOWN happens (completion edge
##   for effects). The host feeds raw deltas; the machine integrates its own
##   clock, so headless (fixed 60Hz) and windowed runs match for identical
##   call sequences.
## * snapshot(): Dictionary for the WorldRoot gate surface (m9_swing_state).
##
## Visual punch (transform tween) is owned by ArmView; this class is pure
## state + timing so headless gates can assert without a camera.

const SWING_DURATION := 0.35
const CONTACT_TIME := .285  # ArmView drive finishes at this point
const COOLDOWN_DURATION := 0.2

var struck := false
var _t := 0.0          # seconds elapsed in the current phase
var _phase := "idle"
var _held := false     # M9-polish 4 (Mike 11-20): while held, cooldown
# flows straight back into SWING — the fist punches continuously during a
# hold-to-mine instead of freezing mid-air. Cycle = 0.55 s -> stone (1.2 s)
# gets ~3 swings from first punch to pop, exactly the requested cadence.

func state() -> String:
	return _phase

func is_swinging() -> bool:
	return _phase == "swing"

## Host declares whether LMB is currently held (press/release edges +
## capture gate). Pure timing: the machine never reads Input itself.
func set_held(h: bool) -> void:
	_held = h

## Start a swing. Returns true iff it actually started (was idle).
func begin_swing() -> bool:
	if _phase != "idle":
		return false
	_phase = "swing"
	_t = 0.0
	return true

## Advance one physics step. True only on the swing-completion edge.
func tick(delta: float) -> bool:
	struck = is_swinging() and _t < CONTACT_TIME and _t + delta >= CONTACT_TIME
	_t += delta
	match _phase:
		"swing":
			if _t >= SWING_DURATION:
				_phase = "cooldown"
				_t = 0.0
				return true
		"cooldown":
			if _t >= COOLDOWN_DURATION:
				if _held:
					_phase = "swing"   # keep punching (M9-polish 4)
					_t = 0.0
				else:
					_phase = "idle"
					_t = 0.0
	return false

## Gate-surface snapshot (WorldRoot.m9_swing_state).
func snapshot() -> Dictionary:
	return {"state": _phase, "t": _t, "swing_dur": SWING_DURATION, "cooldown_dur": COOLDOWN_DURATION}
