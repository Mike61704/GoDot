extends SceneTree
# Render the same road and approach in each settlement, using generated columns
# and the gameplay streaming path (including resident furniture and signage).
const RegionWorld=preload('res://tests/settlement_variety.gd').RegionWorld
const Live=preload('res://scripts/living_world.gd')
const Sites=preload('res://scripts/realm_sites.gd')
const SIZE=Vector2i(800,450)
const CELLS=[Vector2i(-3,-2),Vector2i(2,-3),Vector2i(8,-7),Vector2i(1,-9)]

func _initialize(): run.call_deferred()

func run():
	root.size=SIZE
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.fov=67
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=ProceduralSkyMaterial.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color('d6e4ff')
	env.ambient_light_energy=.79
	cam.environment=env
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-44,24,0)
	sun.shadow_enabled=true
	root.add_child(sun)
	var sheet:=Image.create(SIZE.x*2,SIZE.y*3,false,Image.FORMAT_RGB8)
	for i in CELLS.size():
		var cell:Vector2i=CELLS[i]
		var w:=RegionWorld.new()
		w._cfg_seed=51708
		root.add_child(w)
		w.add_child(w._inventory)
		w.add_child(w.player)
		var live:=Live.new()
		w.add_child(live)
		live.set_physics_process(false)
		var site:=Sites.plan(live.gen,cell.x,cell.y)
		var data:=WorldGen.generate_region(w._cfg_seed,cell.x,cell.y)
		w.regions[cell]=data
		var offset:=Vector3(cell.x*256,0,cell.y*256)
		var base:=offset+Vector3(site.center)+Vector3(.5,1,.5)
		w.player.position=base+Vector3.UP*.86
		live.populate(base)
		var c:Vector3i=site.center
		for x in range((c.x-46)>>4,((c.x+46)>>4)+1):
			for z in range((c.z-55)>>4,((c.z+31)>>4)+1):
				var part:=MeshInstance3D.new()
				part.mesh=WorldRoot.build_column_geometry(data,x,z).mesh
				w.add_child(part)
				part.position=offset
		var eyes:=[Vector3(-2,36,9),Vector3(-18,1.65,1),Vector3(2,1.65,0)]
		var aims:=[Vector3(-2,0,0),Vector3(-7,4,-4),Vector3(11,4,-6)]
		for row in eyes.size():
			cam.position=base+eyes[row]
			cam.look_at(base+aims[row])
			for j in 4: await RenderingServer.frame_post_draw
			var image:=root.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(image,Rect2i(Vector2i.ZERO,SIZE),Vector2i(i%2,row)*SIZE)
		var town=live.homes[str(cell)+'/']
		if town.get('district'):
			for room in 5:
				var panel=town.get_node('Townscape/Front'+str(room))
				var lintel:Transform3D=panel.multimesh.get_instance_transform(0)
				assert(panel.visible and is_equal_approx(lintel.origin.y,2.18))
				assert(signf(lintel.origin.z)==-signf(town.doors[room].point.z))
		print('CAPTURE ',cell,' ',base)
		w.free()
		if i%2:
			var path:='user://streets_'+('keeps' if site.keep else 'towns')+'.png'
			assert(sheet.save_png(path)==OK)
			print(ProjectSettings.globalize_path(path))
	print('SHIRE_STREETS_VIEW_OK')
	quit()
