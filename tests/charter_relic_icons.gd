extends SceneTree
## Rebuild the four transparent .res icons from the live meshes with -- --icons.
const Gear = preload('res://scripts/frontier_assets.gd')
const IDS = [664,665,666,667]

func _initialize(): run.call_deferred()

func run():
	if '--icons' in OS.get_cmdline_user_args(): await bake()
	var silhouettes:=[]
	var icons:=[]
	for id in IDS:
		var mesh:=Gear.model(id)
		assert(mesh and mesh.get_surface_count()==1 and mesh.get_aabb().size not in silhouettes)
		silhouettes.append(mesh.get_aabb().size)
		var icon:=Items.icon(id)
		assert(icon and icon.get_size()==Vector2(96,96) and icon not in icons)
		var bounds:=icon.get_image().get_used_rect()
		print('CHARTER_ICON ',id,' ',bounds)
		assert(bounds.position.x>0 and bounds.position.y>0 and bounds.end.x<96 and bounds.end.y<96)
		assert(bounds.size.x>=50 and bounds.size.y>=45)
		icons.append(icon)
	print('CHARTER_RELIC_ICONS_OK ',IDS)
	quit()

func bake():
	var view:=SubViewport.new()
	view.size=Vector2i(512,512)
	view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var cam:=Camera3D.new()
	view.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.environment=Environment.new()
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color('efedff')
	cam.environment.ambient_light_energy=.78
	var sun:=DirectionalLight3D.new()
	view.add_child(sun)
	sun.rotation_degrees=Vector3(-42,-28,0)
	sun.light_energy=1.38
	sun.shadow_enabled=true
	var part:=MeshInstance3D.new()
	view.add_child(part)
	for id in IDS:
		var sword:=Items.category(id)=='weapon'
		cam.size={664:1.32,665:1.39,666:1.48,667:1.78}[id]
		cam.position=Vector3(1,.32,4) if sword else Vector3(1.45,1.4,4)
		cam.look_at(Vector3.ZERO)
		part.mesh=Gear.model(id)
		part.rotation.z=-PI/4 if sword else 0.0
		part.position=-(part.basis*part.mesh.get_aabb().get_center())
		# The trailing hood and clipped point shift the apparent center.
		if id in [664,666]: part.position+=cam.basis.x*.06
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image:=view.get_texture().get_image()
		var slug:=Items.item_name(id).to_snake_case()
		assert(image.save_png('user://'+slug+'.png')==OK)
		image.resize(96,96,Image.INTERPOLATE_LANCZOS)
		image.fix_alpha_edges()
		var icon:=ImageTexture.create_from_image(image)
		assert(ResourceSaver.save(icon,'res://assets/icons/'+slug+'.res',ResourceSaver.FLAG_COMPRESS)==OK)
	view.free()