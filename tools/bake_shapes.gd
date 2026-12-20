extends SceneTree
const Shapes=preload('res://scripts/builder_shapes.gd')
const LABELS=['Oak Outer Stair','Stone Outer Stair','Oak Inner Stair','Stone Inner Stair','Oak Upper Slab','Stone Upper Slab','Oak Crossbeam','Stone Lintel','Oak Upright','Masonry Column','Slate Shingles','Wheat Thatch','Shingle Hip','Thatch Hip','Shingle Valley','Thatch Valley','Shingle Ridge','Thatch Ridge','Oak Eaves','Oak Gable Cap','Arrow Loop']
func _initialize(): run.call_deferred()
func run():
	var view:=SubViewport.new()
	view.size=Vector2i(160,160)
	view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var cam:=Camera3D.new()
	view.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=1.95
	cam.position=Vector3(2,2.6,3)
	cam.look_at(Vector3(0,.5,0))
	var lamp:=DirectionalLight3D.new()
	lamp.rotation_degrees=Vector3(-50,-25,0)
	view.add_child(lamp)
	var env:=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.56
	cam.environment=env
	var obj:=MeshInstance3D.new()
	view.add_child(obj)
	var sheet:=Image.create_empty(1120,480,false,Image.FORMAT_RGBA8)
	sheet.fill(Color('233042'))
	for i in LABELS.size():
		var id:int=Shapes.IDS[i]
		obj.mesh=Shapes.model(id)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var pic:=view.get_texture().get_image()
		pic.convert(Image.FORMAT_RGBA8)
		assert(pic.get_used_rect().has_area())
		sheet.blend_rect(pic,Rect2i(0,0,160,160),Vector2i(i%7,i/7)*160)
		var path:='res://items/shape_'+str(id)
		pic.resize(80,80,Image.INTERPOLATE_LANCZOS)
		assert(pic.save_png(path+'.png')==OK)
		var out:=FileAccess.open(path+'.json',FileAccess.WRITE)
		out.store_line(JSON.stringify({'name':LABELS[i],'id':id,'category':'architecture','stack':64,'icon':path+'.png','props':{'display_mesh':true}},'  '))
		out.close()
	sheet.save_png('res://artifacts/build45-shapes.png')
	print('BAKED ',LABELS.size())
	quit()
