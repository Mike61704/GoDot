extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var world := WorldRoot.new()
	world.streaming = true
	world.threaded_streaming = false
	world.make_player = false
	world.scripted_drive = true
	world.load_radius = 0
	world.unload_margin = 0
	world.mesh_radius_blocks = 38
	world.save_root = "user://landscape_stream"
	root.add_child(world)
	for x in [40,168,280,-40,40]:
		world.position = Vector3(x,120,120)
		var key := Vector2i(x>>4,7)
		for frame in 80:
			await physics_frame
			if world._cols.has(key):
				break
		if not world._cols.has(key) or world.regions.size()!=1:
			push_error("Missing ground at "+str(key))
			quit(1)
			return
		for wk in world._cols:
			if world._col_d2(wk)>70*70:
				push_error("Stale geometry at "+str(wk))
				quit(1)
				return
	print("LANDSTREAM_OK")
	world.free()
	quit()
