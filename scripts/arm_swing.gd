class_name ArmSwing
extends RefCounted
## Default punch/mining cycle. Weapons share the same contact and completion edges.
const SWING_DURATION := 0.35
const CONTACT_TIME := .285  # ArmView drive finishes at this point
const COOLDOWN_DURATION := 0.2

# Contact, swing end, cooldown length in 60 Hz frames. The clock runs in seconds.
const WEAPONS := {
	"stab": Vector3i(8, 12, 7), "slash": Vector3i(15, 19, 11),
	"thrust": Vector3i(15, 19, 12), "halberd": Vector3i(21, 26, 16),
	"hammer": Vector3i(24, 30, 19), "axe": Vector3i(20, 25, 15),
	"mace": Vector3i(17, 22, 13), "bow": Vector3i(19, 23, 14),
	"crossbow": Vector3i(11, 15, 29), "staff": Vector3i(16, 20, 13),
	"wand": Vector3i(10, 14, 9),
}
const STYLES := {
	200: "slash", 201: "slash", 202: "slash", 203: "slash", 204: "slash", 582: "slash",
	205: "bow", 571: "crossbow", 562: "thrust", 563: "halberd", 564: "hammer",
	565: "axe", 566: "stab", 567: "mace", 574: "staff", 575: "staff", 576: "staff", 584: "wand",
	661: "axe", 663: "slash", 665: "slash", 666: "slash",
}
var style := ""
var contact := CONTACT_TIME
var duration := SWING_DURATION
var cooldown := COOLDOWN_DURATION
var _id := -1
var _next_id := -1
var struck := false
var _t := 0.0          # seconds elapsed in the current phase
var _phase := "idle"
var _held := false     # M9-polish 4 (Mike 11-20): while held, cooldown
# flows straight back into SWING — the fist punches continuously during a
# hold-to-mine instead of freezing mid-air. Cycle = 0.55 s -> stone (1.2 s)
# gets ~3 swings from first punch to pop, exactly the requested cadence.

func configure(id: int) -> void:
	_next_id = id
	if id == _id or _phase == "cooldown":
		return
	var next_style: String = STYLES.get(id, "")
	# Don't turn an already committed jab into a heavy hit by swapping slots.
	if is_swinging() and _t > 0 and (style != "" or next_style != ""):
		_phase = "cooldown"
		_t = 0.0
		return
	_id = id
	style = next_style
	var frames: Vector3i = WEAPONS.get(style, Vector3i.ZERO)
	contact = frames.x / 60.0 if style else CONTACT_TIME
	duration = frames.y / 60.0 if style else SWING_DURATION
	cooldown = frames.z / 60.0 if style else COOLDOWN_DURATION


func elapsed() -> float:
	return duration + _t if _phase == "cooldown" else (_t if is_swinging() else 0.0)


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
	var previous := _t
	_t += delta
	# Avoid losing a frame to floating-point accumulation at exact frame boundaries.
	if style:
		var edge := cooldown if _phase == "cooldown" else (contact if previous < contact else duration)
		if absf(_t - edge) < 1e-9:
			_t = edge
	struck = is_swinging() and previous < contact and _t >= contact
	match _phase:
		"swing":
			if _t >= duration:
				_phase = "cooldown"
				_t = 0.0
				return true
		"cooldown":
			if _t >= cooldown:
				_phase = "idle"
				_t = 0.0
				configure(_next_id)
				if _held:
					begin_swing()
	return false

func snapshot() -> Dictionary:
	return {"state": _phase, "t": _t, "swing_dur": duration, "cooldown_dur": cooldown, "contact": contact}
