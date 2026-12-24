extends SceneTree

const Block=preload('res://scripts/block_model.gd')
func _initialize(): run.call_deferred()
func place(mesh,pos,yaw=0.):
	var obj=MeshInstance3D.new()
	obj.mesh=mesh
	root.add_child(obj)
	obj.position=pos
	obj.rotation.y=yaw
func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		push_error('Pass an existing scratch directory after --')
		quit(1)
		return
	var eave := int(args[1]) if args.size() > 1 else 843
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL

	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color('9bbad4')
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.58
	cam.environment=env
	var sun=DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees=Vector3(-45,35,0)
	sun.light_energy=1.15
	sun.shadow_enabled=true
	var origin=Vector3(61,95,97)
	cam.size=8.5
	var host := preload('res://tests/eave_mount.gd').Shelter.new()
	root.add_child(host)
	host.add_child(host._inventory)
	host._inventory.set_creative(true)
	var decor := preload('res://scripts/furnishings.gd').new()
	host.add_child(decor)

	decor.setup(host,{})
	for x in range(58,64):
		for z in range(94,100):
			var top=98+mini(x-58,63-x)
			for y in range(95,top+1):
				if z not in [94,99] and x not in [58,63] and y!=top: continue
				host.blocks[Vector3i(x,y,z)] = 30
				place(Block.cube(30 if y>=98 else 16 if y==97 else 15), Vector3(x+.5,y+.5,z+.5))
			decor.records[str(Vector3i(x,top+1,z))]=[598,x+.5,top+1,z+.5,0. if x<61 else PI]
	decor.stream(origin)
	for stage in ['before','after']:
		if stage=='after':
			for z in range(94,100):
				for face:Vector3i in [Vector3i.LEFT,Vector3i.RIGHT]:
					var target:=Vector3i(57 if face.x<0 else 64,98,z)
					assert(decor.place(eave,target,-Vector3(face),origin,face))
		for i in 2:
			cam.position=origin+[Vector3(0,3.8,17),Vector3(-11,8,15)][i]
			cam.look_at(origin+Vector3(0,4,0))
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var dest := args[0].path_join('eave_%s%d.png'%[stage,i])
			assert(root.get_texture().get_image().save_png(dest)==OK)
			print(dest)
	quit()
