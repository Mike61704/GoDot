extends SceneTree
const Sites=preload('res://scripts/realm_sites.gd')
const Border=preload('res://scripts/borderlands.gd')
const Homes=preload('res://scripts/village_homes.gd')
const CELLS=[Vector2i(-1,0),Vector2i(-2,-1),Vector2i(8,12),Vector2i(-2,-5),Vector2i(-2,7),Vector2i(1,2)]
var cam:=Camera3D.new()
var gen:=WorldGen.new()
const SIZE=Vector2i(640,360)
func _initialize(): run.call_deferred()

func run():
	root.size=SIZE
	root.add_child(cam)
	cam.fov=66
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=ProceduralSkyMaterial.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color('d6e4ff')
	env.ambient_light_energy=.79
	cam.environment=env
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-39,22,0)
	sun.shadow_enabled=true
	root.add_child(sun)
	gen._setup(1337)
	for keep in [false,true]:
		var sheet:=Image.create(SIZE.x*3,SIZE.y*3,false,Image.FORMAT_RGB8)
		for col in 3:
			var cell:Vector2i=CELLS[col+(3 if keep else 0)]
			var rd:=WorldGen.generate_region(1337,cell.x,cell.y)
			var plan:=Sites.plan(gen,cell.x,cell.y)
			assert(plan.charter==col and plan.keep==keep)
			var stage:=Node3D.new()
			root.add_child(stage)
			var v:=Homes.new()
			stage.add_child(v)
			v.position=Vector3(plan.center)+Vector3(.5,1,.5)
			if keep:
				v.build_square(plan)
				Border.dress_town(v,plan)
				preload('res://scripts/charter_keep.gd').standards(v,plan.charter,false)
			else:
				Border.dress_hamlet(v,plan)
				v.prop(619,Vector3(2,0,-2))
			for x in range((plan.center.x>>4)-2,(plan.center.x>>4)+3):
				for z in range((plan.center.z>>4)-2,(plan.center.z>>4)+3):
					var part:=MeshInstance3D.new()
					part.mesh=WorldRoot.build_column_geometry(rd,x,z).mesh
					stage.add_child(part)
			var sign_x:=Border.Crofts.shop_side(plan.district_seed)
			var eyes:=[Vector3(-4,23,12),Vector3(sign_x,1.65,1),Vector3(7*sign_x,1.62,-4.94)]
			var aims:=[Vector3(0,3,0),Vector3(7*sign_x,5.2,-7),Vector3(7*sign_x,1.02,-8)]
			if keep:
				eyes=[Vector3(26,22,-14),Vector3(9,1.66,-2.9),Vector3(11,1.66,5)]
				aims=[Vector3(11,4,9),Vector3(11,6.5,5),Vector3(11,2,14)]
			for row in 3:
				cam.position=v.position+eyes[row]
				cam.look_at(v.position+aims[row])
				for i in 4: await RenderingServer.frame_post_draw
				var image:=root.get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(image,Rect2i(Vector2i.ZERO,SIZE),Vector2i(col,row)*SIZE)
			stage.free()
		var file:='res://artifacts/stone_'+('keeps' if keep else 'crofts')+'.png'
		if OS.get_cmdline_user_args().has('--scratch'): file='user://'+file.get_file()
		assert(sheet.save_png(file)==OK)
		print('CAPTURE_OK ',file)
	print('STONE_VIEW_OK')
	quit()
