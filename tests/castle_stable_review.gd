extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	root.size = Vector2i(1152,648)
	var w := preload('res://tests/settlement_variety.gd').RegionWorld.new()
	root.add_child(w)
	w.setup()
	var live = preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	live.set_physics_process(false)
	var base := Vector3(live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	var p := base+Vector3(24.2,0,10.6)
	w.player.position = p+Vector3.UP*.85
	live.populate(p)
	var stable = live.castle_stable
	stable.tick(live,p)
	print('STALL ',stable.stall,' ',live.homes[stable.HOME].modern)
	for x in range(8,11):
		for z in range(7,10):
			var mesh := MeshInstance3D.new()
			mesh.mesh = WorldRoot.build_column_geometry(w.regions[Vector2i.ZERO],x,z).mesh
			w.add_child(mesh)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_SKY
	cam.environment.sky = Sky.new()
	cam.environment.sky.sky_material = ProceduralSkyMaterial.new()
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color('e2edff')
	cam.environment.ambient_light_energy = .72
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-51,-32,0)
	sun.shadow_enabled = true
	root.add_child(sun)
	for i in 2:
		cam.position = base+[Vector3(25.15,1.63,13.25),Vector3(21,10,17)][i]
		cam.look_at(base+Vector3(26,1.91,8.8))
		for j in 5: await RenderingServer.frame_post_draw
		var path := 'user://stable%d.png'%i
		print(ProjectSettings.globalize_path(path))
		root.get_texture().get_image().save_png(path)
	print('CASTLE_STABLE_REVIEW_OK')
	w.free()
	quit()