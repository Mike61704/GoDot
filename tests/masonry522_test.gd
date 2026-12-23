extends SceneTree

## Headless for geometry; windowed --resolution 1650x1200 -- <output.png>
const Kit = preload("res://scripts/masonry522.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var stair: Mesh = Kit.model(1230)
	if stair == null or not stair.get_aabb().is_equal_approx(AABB(Vector3(-.5,0,-.5),Vector3.ONE)):
		push_error("Missing full-cell stone brick stair")
		quit(1)
		return
	var has_nosing := false
	for n in stair.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]:
		if n.y > .2 and n.z > .2:
			has_nosing = true
	if not has_nosing:
		push_error("Missing dressed tread edge")
		quit(1)
		return
	var blocks := [Blocks.Id.PLANKS, Blocks.Id.STONE, Blocks.Id.COBBLESTONE, Blocks.Id.STONE_BRICKS,
		Blocks.Id.SANDSTONE, Blocks.Id.ASHLAR, Blocks.Id.BRICK, Blocks.Id.SMOOTH_STONE]
	var bases := []
	var tiles := []
	var cells := PackedByteArray()
	cells.resize(256*256*WorldGen.REGION_HEIGHT)
	var region := {"blocks":cells,"rx":0,"rz":0,"seed":0}
	for block in blocks:
		WorldGen.set_block(region,1,4,1,block)
		var base := Mesher.build_chunk_mesh(region,0,0,0)
		bases.append(base)
		var uvs: PackedVector2Array = base.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var tile := Rect2(uvs[0],Vector2.ZERO)
		for uv in uvs:
			tile = tile.expand(uv)
		tiles.append(tile)
	var names := {}
	var models := []
	for id in range(1200,1280):
		var mesh: Mesh = Kit.model(id)
		if mesh == null or mesh.get_surface_count() != 1 or mesh != Kit.model(id):
			push_error("Missing or unbatched model %s" % id)
			quit(1)
			return
		var title: String = Kit.title(id)
		var expected: Rect2 = tiles[int((id-1200)/10)]
		if title.is_empty() or names.has(title) or not _valid(mesh,id%10,expected):
			push_error("Invalid name, material or geometry for %s %s" % [id,title])
			quit(1)
			return
		names[title] = id
		models.append(mesh)
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().is_empty():
		var saved := await _capture(bases,models,OS.get_cmdline_user_args()[0])
		if saved != OK:
			quit(1)
			return
	print("MASONRY522_OK models=",models.size()," titles=",names.size())
	quit()

func _valid(mesh: Mesh, shape: int, tile: Rect2) -> bool:
	if mesh.surface_get_material(0).albedo_texture != TexturesPBR.albedo_tex():
		return false
	var bounds := mesh.get_aabb()
	if not AABB(Vector3(-.5,0,-.5),Vector3.ONE).grow(.0001).encloses(bounds):
		return false
	for uv in mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
		if not tile.grow(.0001).has_point(uv):
			return false
	if shape == 3:
		# Look straight through the joint behind each inside corner.
		for i in range(1,4):
			var p := Vector3(.494-i*.25,.108+i*.25,-.6)
			if not _intersects(mesh,p,Vector3.BACK):
				push_error("Daylight through inside stair at %s" % p)
				return false
	if shape == 7:
		return not _intersects(mesh,Vector3(0,.4,.6),Vector3.FORWARD) and _intersects(mesh,Vector3(0,.75,.6),Vector3.FORWARD)
	if shape == 8:
		return _intersects(mesh,Vector3(0,.79,-.4),Vector3.UP) and not _intersects(mesh,Vector3(0,.79,.4),Vector3.UP)
	if shape > 4:
		return bounds.size.y >= .24 and bounds.size.z >= .25
	if not is_equal_approx(bounds.position.y,.5 if shape==2 else 0.0):
		return false
	var faces := mesh.get_faces()
	for x in 4:
		for z in 4:
			var p := Vector3(.381-x*.25,1.1,.369-z*.25)
			var expected: float = [z+1,2,4,maxi(x,z)+1,mini(x,z)+1][shape]*.25
			var height := -1.0
			for i in range(0,faces.size(),3):
				var hit = Geometry3D.ray_intersects_triangle(p,Vector3.DOWN,faces[i],faces[i+1],faces[i+2])
				if hit != null:
					height = maxf(height,hit.y)
			if not is_equal_approx(height,expected):
				return false
	return true

func _intersects(mesh: Mesh, origin: Vector3, direction: Vector3) -> bool:
	var faces := mesh.get_faces()
	for i in range(0,faces.size(),3):
		if Geometry3D.ray_intersects_triangle(origin,direction,faces[i],faces[i+1],faces[i+2]) != null:
			return true
	return false

func _capture(blocks: Array, models: Array, path: String) -> Error:
	var scene := Node3D.new()
	root.add_child(scene)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46,-32,0)
	sun.light_energy = 1.35
	scene.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = blocks.size()*1.66
	camera.position = Vector3(0,0,12)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("28303b")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = .52
	scene.add_child(camera)
	var cols := 1 + int(models.size()/blocks.size())
	for row in blocks.size():
		for col in cols:
			var mount := Node3D.new()
			scene.add_child(mount)
			mount.position = Vector3((col-(cols-1)*.5)*1.53,((blocks.size()-1)*.5-row)*1.58,0)
			mount.rotation = Vector3(.49,0,0)
			var item := MeshInstance3D.new()
			mount.add_child(item)
			item.rotation.y = -.53
			if col == 0:
				item.mesh = blocks[row]
				item.position = -(item.basis*item.mesh.get_aabb().get_center())
				item.material_override = models[row*(cols-1)].surface_get_material(0)
			else:
				item.mesh = models[row*(cols-1)+col-1]
				item.position.y = -.5
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(path)
	print("MASONRY522_CAPTURE ",path," ",error_string(result))
	scene.queue_free()
	return result