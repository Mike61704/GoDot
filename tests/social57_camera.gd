extends SceneTree
# Run rendered with -- <existing capture directory> under disposable APPDATA.
func _initialize(): run.call_deferred()

func run():
	root.size = Vector2i(1280,720)
	var w = preload('res://scenes/world.tscn').instantiate()
	w.world_seed = 1337
	w.save_root = 'user://social57_' + str(Time.get_ticks_usec())
	w.load_radius = 0
	root.add_child(w)
	var live = w._living
	for frame in 300:
		await physics_frame
		if live.sites.has(Vector2i.ZERO): break
	var base := Vector3(live.sites[Vector2i.ZERO].center)+Vector3(.5,1,.5)
	w.player.global_position = base+Vector3(0,.85,8)
	w._time = .4
	for frame in 100: await physics_frame
	var cam:Camera3D = w.player.camera()
	cam.look_at(base+Vector3.UP)
	for frame in 6: await RenderingServer.frame_post_draw
	var visible := 0
	for a in live.actors.values():
		if not a.has('household') or not a.node.visible: continue
		var chest:Vector3 = a.node.position+Vector3.UP*.75
		if cam.is_position_in_frustum(chest) and live.unobstructed(cam.global_position,chest): visible += 1
	var path := OS.get_cmdline_user_args()[0].path_join('market.png')
	var saved := root.get_texture().get_image().save_png(path)
	print('SOCIAL57_CAMERA eye=',cam.global_position,' actors=',live.actors.size(),' family in view=',visible,' ',path)
	var runner:Dictionary = live.actors['(0, 0)/family/4']
	var start:Vector3 = runner.node.position
	var travel := 0.0
	for frame in 120:
		await physics_frame
		travel += start.distance_to(runner.node.position)
		start = runner.node.position
	await RenderingServer.frame_post_draw
	var motion := OS.get_cmdline_user_args()[0].path_join('tag.png')
	var second := root.get_texture().get_image().save_png(motion)
	print('SOCIAL57_TAG travel=',travel,' action=',runner.activity,' ',motion)
	await create_timer(1.5).timeout
	quit(0 if visible >= 4 and saved==OK and second==OK and travel>1 else 1)
