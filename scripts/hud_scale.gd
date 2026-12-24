extends RefCounted
## Preferences are independent of constraints: never write a temporary fit back
## to SettingsStore when a window is resized or a phone changes orientation.
static func factor(key: String, viewport: Vector2) -> float:
	var percent: int = SettingsStore.current().get(key, 0)
	if percent > 0:
		return percent / 100.0
	return clampf(minf(viewport.x / 1280.0, viewport.y / 720.0), 1.0, 2.0)

const BAR_WIDTH := 464.0 # nine 48 px slots with eight 4 px gaps

static func hotbar_width(viewport: Vector2) -> float:
	var room := viewport.x - 24.0
	if SettingsStore.touch_enabled():
		# Keep the selection frame and tap slop clear of either thumb cluster.
		var unit := minf(viewport.x / 18, viewport.y / 9) * float(SettingsStore.current().get("touch/size", 100)) / 100
		room = viewport.x - 2 * (40 + 3.28 * unit)
	var requested := factor("hud/hotbar", viewport)
	return minf(maxf(1, room), BAR_WIDTH * minf(requested, viewport.y / 320.0))

# The centre enemy bar takes 120 logical pixels on either side of the
# crosshair. Keep even the recovery-pack row inside the right wing.
static func stats(view: Vector2) -> float:
	var room := minf((view.x * .5 - 22) / (254 + 120), view.y / 360)
	return minf(factor("hud/stats", view), maxf(.1, room))

static func compass_span(view: Vector2) -> float:
	if view.x < 760: return view.x * .5 - 12 # stats dock below the clock
	return view.x * .5 - 22 - 254 * stats(view)

static func compass(view: Vector2) -> float:
	var room := minf(compass_span(view) / 120, view.y / 335)
	return minf(factor("hud/compass", view), maxf(.1, room))

static func status_top(view: Vector2) -> float:
	return 5 + 65 * compass(view) + 8
