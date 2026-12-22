extends RefCounted

const XP_CURVE := 2

# Preserve raw allocations in saves. Apply the old Strength curve to every
# build, with a ceiling where 48 points first yield 18 effective points.
const ATTRIBUTE_LIMIT := 48

static func effective(points:int) -> int:
	if points <= 6: return points
	return 5 + floori(2 * sqrt(mini(points,ATTRIBUTE_LIMIT) - 5))

# XP is local to the current level. Each successive step costs 10 more
# than the last increase, rather than the old flat 25 XP increase.
static func threshold(level:int) -> int:
	var n := level - 1
	return 200 + 60*n + 5*n*n

# Before 5.13 the denominator was implicit. Keep the earned fraction,
# not just the raw XP, and never replay level-up effects on load.
static func restore_xp(state:Dictionary, level:int) -> int:
	var target := threshold(level)
	var raw = state.get('xp',0)
	if not (raw is int or raw is float) or not is_finite(raw): return 0
	var version = state.get('xp_curve')
	if (version is int or version is float) and version == XP_CURVE:
		return clampi(int(raw), 0, target - 1)
	var previous := 100 + 25 * (level - 1)
	var xp := clampi(int(raw), 0, previous - 1)
	# Exact ceil(xp * target / previous) without overflowing the product.
	@warning_ignore("integer_division")
	var whole := xp * (target / previous)
	@warning_ignore("integer_division")
	return whole + (xp * (target % previous) + previous - 1) / previous

# The encounter's spawn rank is fixed. Use its site, not the player's
# location at the killing blow (a patrol can follow you underground).
static func reward(actor:Dictionary) -> int:
	if actor.group == 'animal': return 1
	var steps := clampi(actor.get('rank',1),1,5) - 1
	if actor.group == 'boss': return 120 + 35*steps
	if actor.key.begins_with('vault/'): return 25 + 10*steps
	return (16 if actor.kind in ['troll','dark_knight','chimejaw'] else 10) + 2*steps
