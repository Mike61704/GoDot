class_name ArmSwing
## M9 (t_b6f138cb): first-person arm swing state machine.
##
## Deterministic on a tick clock: the host accumulates the physics delta
## into a monotone clock and passes it to tick() every physics step, so
## headless (fixed 60 Hz physics) and windowed runs take the same
## transitions for the same call sequence.
##
##   IDLE --try_start_swing()--> SWING --after SWING_DURATION tick--> IDLE
##
## try_start_swing() during SWING returns false (cooldown honored): no
## re-trigger until the swing finishes and the machine is IDLE again.
## The visual punch (transform tween) is owned by the host (player.gd);
## this class only tracks the state + timing so gates can assert the
## machine without a rendered camera.

const SWING_DURATION := 0.35
const IDLE := 0
const SWING := 1

var state := IDLE
var _end := 0.0

## Returns true iff a swing actually STARTED (IDLE -> SWING).
func try_start_swing(now: float) -> bool:
	if state == SWING:
		return false
	state = SWING
	_end = now + SWING_DURATION
	return true

## Advance the machine; returns true iff a transition to IDLE happened
## THIS tick (host can use the true edge for completion effects).
func tick(now: float) -> bool:
	if state != SWING:
		return false
	if now >= _end:
		state = IDLE
		return true
	return false

func is_swinging() -> bool:
	return state == SWING
