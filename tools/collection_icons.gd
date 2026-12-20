extends SceneTree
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
	var args:=OS.get_cmdline_user_args()
	var pack:String=args[0] if args else 'builder_shapes'
	assert(pack in ['builder_shapes','architecture46','interiors47','nature48','adventure49'])
	var lib=load('res://scripts/'+pack+'.gd')
	var rows:Dictionary={}
	if pack=='builder_shapes':
		for id in lib.IDS: rows[id]=[Items.item_name(id),[]]
	else: rows=lib.catalog()
	var ids:=rows.keys()
	ids.sort()
	var sheet:=Image.create_empty(1600,160*ceili(ids.size()/10.0),false,Image.FORMAT_RGBA8)
	sheet.fill(Color('233042'))
	var hashes:={}
	for i in ids.size():
		var id:int=ids[i]
		obj.mesh=lib.model(id)
		var bounds:=obj.mesh.get_aabb()
		var extent:=bounds.size.length()
		assert(extent>.01 and bounds.is_finite())
		obj.position=-bounds.get_center()+Vector3.UP*.5
		cam.size=extent*1.12
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var pic:=view.get_texture().get_image()
		pic.convert(Image.FORMAT_RGBA8)
		var rect:=pic.get_used_rect()
		assert(rect.has_area() and Rect2i(1,1,158,158).encloses(rect),str(id))
		var fingerprint:=hash(pic.get_data())
		if hashes.has(fingerprint): print('CHECK DUPLICATE ',id,' ',hashes[fingerprint])
		hashes[fingerprint]=id
		sheet.blend_rect(pic,Rect2i(0,0,160,160),Vector2i(i%10,i/10)*160)
		if not '--bake' in args or id<800: continue
		var path:='res://items/collection_'+str(id)
		pic.resize(80,80,Image.INTERPOLATE_LANCZOS)
		assert(pic.save_png(path+'.png')==OK)
		var out:=FileAccess.open(path+'.json',FileAccess.WRITE)
		out.store_line(JSON.stringify({'name':rows[id][0],'id':id,'category':pack.left(pack.length()-2),'stack':64,'icon':path+'.png','props':{'display_mesh':true}},'  '))
		out.close()
	sheet.save_png('res://artifacts/'+pack+'_review.png')
	print('REVIEW_ICONS_OK ',pack,' ',ids.size(),' unique ',hashes.size())
	quit()
