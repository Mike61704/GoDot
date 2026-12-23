extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.size = Vector2i(512,288)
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
	var sheet := Image.create(2048,2304,false,Image.FORMAT_RGB8)
	for kind in 4:
		for column in 4:
			var stage := Node3D.new()
			root.add_child(stage)
			var s = preload("res://tests/settlement_variety.gd").fixture()
			for x in range(-48,48):
				for z in range(-48,48): s.put(x,0,z,Blocks.Id.GRASS)
			var plan := {"center":s.center,"town":kind in [1,3],"style":0,"keep":kind==3,"hamlet":kind==0}
			var village = preload("res://scripts/village_homes.gd").new()
			stage.add_child(village)
			village.position = Vector3(128.5,101,128.5)
			plan.variety = [38,35,31,30][kind]+[0,0,30,60][column]
			plan.expansion = column>0
			s.build(plan,s.blocks,s.hm)
			match kind:
				0:
					Border.dress_hamlet(village,plan)
				1,3:
					village.build()
					Border.dress_town(village,plan)
			var meadow = s.hm.duplicate()
			meadow.fill(3)
			var region := {"blocks":s.blocks,"heightmap":s.hm,"biomes":meadow,"rx":0,"rz":0,"seed":1}
			for x in range(5,11):
				for z in range(5,11):
					var part := MeshInstance3D.new()
					part.mesh = WorldRoot.build_column_geometry(region,x,z).mesh
					stage.add_child(part)
			for street in [false,true]:
				var eye:Vector3 = [Vector3(-8,16,21),Vector3(-15,26,34),Vector3(19,14,23),Vector3(29,22,36)][kind]
				var aim := Vector3(10,4,9) if kind==3 else Vector3.UP*2
				if street:
					eye = [Vector3(-3,1.7,-1),Vector3(-14,1.7,1),Vector3(17,1.7,0),Vector3(9,1.7,-2)][kind]
					aim = [Vector3(6,2.8,-6),Vector3(-23,3,1),Vector3(-3,3,0),Vector3(11,5,5)][kind]
				camera.position = village.position+eye
				camera.look_at(village.position+aim)
				for frame in 4: await RenderingServer.frame_post_draw
				var view := root.get_texture().get_image()
				view.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(view,Rect2i(0,0,512,288),Vector2i(column*512,(kind*2+int(street))*288))
			stage.free()
	var path := "user://outlands55.png"
	var err := sheet.save_png(path)
	print(ProjectSettings.globalize_path(path))
	quit(err)

const Border = preload("res://scripts/borderlands.gd")
