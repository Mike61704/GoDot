extends SceneTree
## Real mobile renderer and gameplay in a disposable seed. Launch with -- --touch.
var failures := 0
func _initialize():
	run.call_deferred()

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		print('FAIL ',message)

func run():
	var boot = root.get_node('GraphicsBoot')
	check('--touch' in OS.get_cmdline_user_args() and not quit_on_go_back,'touch launch')
	var w := (load('res://scenes/world.tscn') as PackedScene).instantiate() as WorldRoot
	w.world_seed = 1
	w.save_root = 'user://fold_' + str(Time.get_ticks_usec())
	w.load_radius = 0
	root.add_child(w)
	current_scene = w
	for i in 240:
		await physics_frame
		if w._inv_loaded and w._living.initialized: break
	check(w._inv_loaded,'loaded')
	check(w.has_node('TouchControls'),'touch HUD mounted')
	if DisplayServer.get_name() != 'headless':
		for size in [Vector2i(1280,576),Vector2i(960,860),Vector2i(450,1013),Vector2i(1280,576),Vector2i(960,860)]:
			root.size = size
			for i in 8: await RenderingServer.frame_post_draw
			var logical := root.get_visible_rect().size
			check(logical.x>=899 and logical.y>=449,'logical fit')
			check(absf(logical.aspect()-Vector2(root.size).aspect()) < .01,'aspect ratio')
			var cam := root.get_camera_3d()
			var rightmost := 0.0
			for part in w._arm_view._held.find_children('*','MeshInstance3D',true,false):
				if not part.is_visible_in_tree(): continue
				for point in part.mesh.get_faces():
					rightmost = maxf(rightmost,cam.unproject_position(part.global_transform * point).x)
			print('Pickaxe right edge ',rightmost/logical.x)
			check(rightmost>0 and rightmost < logical.x*.98,'held tool fits')
			var stem := 'fold_cover' if size.x>1000 else 'fold_inner'
			if size.y > size.x: stem = 'fold_portrait'
			var path := 'res://artifacts/'+stem+'.png'
			var saved_png := root.get_texture().get_image().save_png(path) == OK
			check(saved_png,stem)
			if saved_png: print('CAPTURE_OK ',path)
	w.player.position += Vector3(.2,.1,0)
	boot.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var saved := PlayerInventory.read_saved_transform(w._inventory.save_path_override)
	check(not saved.is_empty() and saved.pos.distance_to(w.player.position)<.001,'background save')
	boot.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(current_scene == w and w.is_inside_tree(),'resume')
	for i in 10: await process_frame
	if not failures: print('FOLD_PLAY_OK')
	quit(1 if failures else 0)
