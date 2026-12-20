extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var w := (load("res://scenes/world.tscn") as PackedScene).instantiate() as WorldRoot
	w.world_seed = 1337
	w.save_root = "user://live_check_"+str(Time.get_ticks_usec())
	w.load_radius = 0
	root.add_child(w)
	for frame in 180:
		await physics_frame
		if w._living.initialized and not w._living.actors.is_empty(): break
	assert(w._living.initialized)
	var live = w._living
	var site:Dictionary = live.sites[Vector2i.ZERO]
	w.player.global_position = Vector3(site.center)+Vector3(.5,1.85,.5)
	for frame in 50: await physics_frame
	assert(live.actors.has("(0, 0)/merchant"))
	print("REALMBOOT_OK actors=",live.actors.size()," feet=",w.player.global_position)
	quit()
