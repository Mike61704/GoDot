extends SceneTree
## Run with -- --icons only for an intentional rebake of the inventory sprites.
const Models := preload("res://scripts/frontier_assets.gd")
const Cube := preload("res://scripts/block_model.gd")


func _initialize() -> void:
	run.call_deferred()


func label_at(title: String, center: Vector2, size: int, ink: Color) -> void:
	var caption := Label.new()
	caption.text = title
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = center - Vector2(200,0)
	caption.size = Vector2(400,30)
	caption.add_theme_font_size_override("font_size",size)
	caption.add_theme_color_override("font_color",ink)
	root.add_child(caption)


func fittings() -> bool:
	return false


func trades() -> bool:
	return false


func adventure() -> bool:
	return false


func castle() -> bool:
	return false


func village() -> bool:
	return false


func run() -> void:
	var icons := "--icons" in OS.get_cmdline_user_args()
	var ids := range(250,266) + [302,303,309,310,500,501,502,503,504,505,506,507]
	if fittings():
		ids = range(532,562) if trades() else range(508,532)
	if adventure():
		ids = range(562,586)
	if castle():
		ids = range(586,610)
	if village():
		ids = range(610,634)
	root.size = Vector2i(256,256) if icons else Vector2i(1260,990)
	root.transparent_bg = icons
	root.msaa_3d = Viewport.MSAA_4X
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1 if icons else 9.9
	camera.position.z = 12
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("16212c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff3dd")
	env.ambient_light_energy = .85
	camera.environment = env
	root.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-39,-32,0)
	sun.light_energy = .92
	root.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-21,111,0)
	rim.light_energy = .48
	rim.light_color = Color("abcfff")
	root.add_child(rim)
	if not icons:
		var title := "FITTINGS & FURNITURE" if fittings() else "JOINERY & METALWORK"
		if trades():
			title = "MILL, FARM & KITCHEN"
		if adventure():
			title = "ARMS & ARCANA"
		if castle():
			title = "CASTLE & KEEP"
		if village():
			title = "VILLAGE & MARKET"
		label_at("THE FRONTIER   /   "+title, Vector2(630,19),24,Color("eec588"))
	for i in ids.size():
		var id: int = ids[i]
		var part := MeshInstance3D.new()
		part.mesh = Models.model(id)
		if not part.mesh or part.mesh.get_surface_count() < 2:
			print("FRONTIER_FAIL missing model ",id)
			quit(1)
			return
		part.rotation_degrees = Vector3(14,-24,0)
		if village():
			part.rotation_degrees = Vector3(16,-24,0)
			if id in [612,613,620,621,625,633]:
				part.rotation_degrees = Vector3(35,-32,0)
			elif id in [618,619,631]:
				part.rotation_degrees = Vector3(6,-12,0)
		elif castle():
			part.rotation_degrees = Vector3(20,-28,0)
			if id in [592,593,595,596,597,601,609]:
				part.rotation_degrees = Vector3(8,-15,0)
			elif id in [598,599]:
				part.rotation_degrees = Vector3(37,38,0)
			elif id == 594:
				part.rotation_degrees = Vector3(48,-30,0)
		elif adventure():
			part.rotation_degrees = Vector3(7,-18,-24 if id in [562,563,564,565,566,567,574,575,576,582,584] else 0)
		elif id in [512,513,514,526,533,534,535,537,554,555]:
			part.rotation_degrees = Vector3(9,-18,0)
		elif id in [515,527,543,553,557,558,560]:
			part.rotation_degrees = Vector3(52,-24,0)
		elif id >= 504:
			part.rotation_degrees = Vector3(23,-29,0)
		elif id >= 500:
			part.rotation_degrees = Vector3(6,-16,0)
		elif id >= 300:
			part.rotation_degrees = Vector3(32,-32,0)
		root.add_child(part)
		var projected := (part.transform * part.mesh.get_aabb()).size
		var extent := maxf(projected.x, projected.y)
		var longest := part.mesh.get_aabb().size
		var correction := longest[longest.max_axis_index()] / extent
		if icons:
			Models.fit(part, .92 * correction)
			for frame in 3:
				await RenderingServer.frame_post_draw
			var sprite := root.get_texture().get_image()
			sprite.resize(64,64,Image.INTERPOLATE_LANCZOS)
			var path := "res://assets/icons/"+Items.item_name(id).to_snake_case().replace("golden_","gold_")+".png"
			if sprite.save_png(path) != OK:
				quit(1)
				return
			part.queue_free()
		else:
			var col := i%4 if i < 16 else 4+(i-16)%3
			var row := floori(i/4.0) if i < 16 else floori((i-16)/3.0)
			var pos := Vector2(90 + col*180,133 + row*173)
			if fittings():
				pos = Vector2(105+(i%6)*210,151+floori(i/6.0)*229)
			if trades():
				pos = Vector2(105+(i%6)*210,128+floori(i/6.0)*185)
			var diameter := 1.35 if trades() else (1.7 if fittings() else 1.24)
			Models.fit(part, diameter * correction, Vector3(pos.x-630,495-pos.y,0)/100)
			label_at(Items.item_name(id),pos+Vector2(0,72 if trades() else (92 if fittings() else 68)),15,Color("f1dfc6"))
	if icons:
		print("ICONS_OK ",ids.size())
		quit()
		return
	for i in range(0 if fittings() else 7):
		var id := Blocks.Id.LOG_WALL+i
		var part := MeshInstance3D.new()
		part.mesh = Cube.cube(id)
		part.rotation_degrees = Vector3(18,-26,0)
		part.material_override = part.mesh.surface_get_material(0).duplicate()
		part.material_override.albedo_color = Color(.88,.88,.88)
		part.position = Vector3(-5.4+i*1.8,-3.51,0)
		root.add_child(part)
		label_at(Blocks.NAMES[id].capitalize(),Vector2(90+180*i,930),16,Color("eec588"))
	for frame in 6:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/fittings.png" if fittings() else "res://artifacts/frontier.png"
	if trades():
		path = "res://artifacts/trades.png"
	if adventure():
		path = "res://artifacts/adventure.png"
	if castle():
		path = "res://artifacts/castle.png"
	if village():
		path = "res://artifacts/village.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
