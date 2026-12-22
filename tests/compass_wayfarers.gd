extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280,720)
	var hud := GameHUD.new()
	# Non-visual simulations can free a detached HUD without ever calling _ready.
	assert(hud.get("_compass") == null)
	root.add_child(hud)
	var strip = hud.get_node("Root2D/TopCompass")
	var origin := Vector2(-130, 70)
	var pin := {"id":"camp", "kind":"pin", "pos":origin+Vector2(3,4), "label":"Riverside camp"}
	strip.refresh(0, "Day 1   08:00", origin, [pin], "camp")
	if not strip.get("target"):
		push_error("Tracked camp behind player vanished from compass")
		quit(1)
		return
	assert(strip.target.distance == 5 and strip.target.turn > 90 and strip.target.edge == 1)
	strip.refresh(-PI/2, "", origin, [pin], "camp")
	assert(strip.target.edge == 0 and strip.target.x > strip.sight)
	strip.refresh(PI/2, "", origin, [pin], "camp")
	assert(strip.target.edge == -1 and strip.target.turn < -90)
	pin.pos = origin + Vector2.UP * 10
	strip.refresh(deg_to_rad(1), "", origin, [pin], "camp")
	assert(is_equal_approx(strip.target.turn, 1.0) and strip.target.x > strip.sight)
	strip.refresh(-deg_to_rad(1), "", origin, [pin], "camp")
	assert(is_equal_approx(strip.target.turn, -1.0) and strip.target.x < strip.sight)
	strip.refresh(PI, "", origin, [pin], "camp")
	assert(is_equal_approx(absf(strip.target.turn), 180))
	strip.refresh(PI, "", pin.pos, [pin], "camp")
	assert(strip.target.distance == 0 and strip.target.x == strip.sight)
	strip.refresh(0, "", origin, [], "camp")
	assert(strip.target.is_empty(), "No stale tracking after a disappearing spirit")
	print("COMPASS_WAYFARERS_OK")
	quit()
