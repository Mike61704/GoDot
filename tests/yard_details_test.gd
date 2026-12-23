extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.size = Vector2i(800,450)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 62
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("528dd2")
	sky.sky_horizon_color = Color("cce0f2")
	sky.ground_horizon_color = sky.sky_horizon_color
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e2edff")
	env.ambient_light_energy = .72
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 75
	env.fog_depth_end = 127
	env.fog_light_color = Color("cce0f2")
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-30,0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var sheet := Image.create(1600,1350,false,Image.FORMAT_RGB8)
	var label := Label.new()
	label.position = Vector2(22,400)
	label.add_theme_font_size_override("font_size",22)
	label.add_theme_constant_override("outline_size",7)
	root.add_child(label)
	var w := preload("res://tests/realms_test.gd").Fixture.new()
	root.add_child(w)
	w.setup()
	var region:Dictionary = w.regions[Vector2i.ZERO]
	for z in range(7,11):
		for x in range(7,11):
			var part := MeshInstance3D.new()
			part.mesh = WorldRoot.build_column_geometry(region,x,z).mesh
			root.add_child(part)
	var live := preload("res://scripts/living_world.gd").new()
	w.add_child(live)
	live.set_physics_process(false)
	live.label.hide()
	live.populate(Vector3(128,WorldGen.column_height(region,128,128)+1,128))
	var village = live.homes.values()[0]
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().is_empty():
		await capture(camera,label,sheet,village)
	var counts := {}
	for node in village.get_children():
		if not node is MeshInstance3D: continue
		var pos:Vector3 = node.position
		if pos.x<5 or pos.x>35 or pos.z<5 or pos.z>21 or pos.y>5: continue
		counts[node.mesh] = counts.get(node.mesh,0)+1
		if node.mesh == village.Gear.model(622):
			assert(node.get_child_count()>0)
			assert((node.transform*node.mesh.get_aabb()).position.y>-.02)
	for id in [622,539,625,1157,563,568,526,302,518]:
		var minimum := 2 if id in [622,539,1157,563] else 1
		assert(counts.get(village.Gear.model(id),0)>=minimum,"Missing courtyard fitting %s" % id)
	var pell := village.get_node_or_null("PracticePell") as MeshInstance3D
	assert(pell and pell.mesh.get_aabb().size.y>1.6,"Missing life-sized training pell")
	await physics_frame
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = CapsuleShape3D.new()
	query.shape.radius = .34
	query.shape.height = 1.8
	for route in [Rect2i(11,5,1,15),Rect2i(19,5,1,14),Rect2i(11,16,17,1),Rect2i(27,5,1,17),
		Rect2i(27,21,6,1),Rect2i(8,19,4,1),Rect2i(21,5,3,11)]:
		for x in range(route.position.x,route.end.x):
			for z in range(route.position.y,route.end.y):
				# Match the raised hall threshold; the walking test checks both slopes.
				var step := .36 if x==19 and z==17 else 0.0
				query.transform.origin = village.to_global(Vector3(x,.93+step,z))
				assert(village.get_world_3d().direct_space_state.intersect_shape(query).is_empty(),"Blocked %s" % Vector2i(x,z))
	print("YARD_DETAILS_OK")
	quit()

func capture(camera,label,sheet,village) -> void:
	var index := 0
	for spec in [["Gate road",Vector3(11,1.65,6.8),Vector3(15,1.35,10)],
		["Drill yard",Vector3(27,1.65,14),Vector3(31,1.3,18.5)],
		["Forge",Vector3(12,1.65,18.5),Vector3(6,1.2,18)],
		["Inner court",Vector3(19,21,3),Vector3(19,0,13)],
		["Remount supplies",Vector3(19,1.65,12),Vector3(15.5,1,7.7)],
		["Smith's bench",Vector3(9.7,1.65,16.8),Vector3(7.4,1,19.8)]]:
		camera.position = village.position+spec[1]
		camera.look_at(village.position+spec[2])
		label.text = spec[0]
		for frame in 6:
			await RenderingServer.frame_post_draw
		var view := root.get_texture().get_image()
		view.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(view,Rect2i(0,0,800,450),Vector2i(index%2*800,(index>>1)*450))
		index += 1

	var path := OS.get_cmdline_user_args()[0]
	assert(sheet.save_png(path)==OK)
	print("YARD_CAPTURE_OK ",path)
