extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(16,6.35,25)
	cam.look_at(Vector3(16,8,11))
	cam.fov = 58
	var w := WorldRoot.new()
	w._build_environment()
	cam.environment = w._env
	var sunlight := w._sun.duplicate() as DirectionalLight3D
	root.add_child(sunlight)
	var weather := w._weather
	w.remove_child(weather)
	root.add_child(weather)
	var rd := preload("res://tests/mesher_test.gd")._blank_rd()
	for x in 32:
		for z in 32:
			WorldGen.set_block(rd,x,4,z,Blocks.Id.GRASS)
			var roll := WorldGen._hash2(104,x,z)
			if roll%100 < 55 and not (abs(x-15)<=1 and abs(z-20)<=1):
				WorldGen.set_block(rd,x,5,z,Blocks.Id.GRASS_TUFT if roll%8 else Blocks.Id.FLOWER_RED+int(roll%5))
	for spec in [[5,10,4],[11,13,0],[17,9,3],[24,12,2],[28,6,4]]:
		var shape := WorldGen.tree_shape(spec[2]<<12)
		for off: Vector3i in shape:
			WorldGen.set_block(rd,spec[0]+off.x,5+off.y,spec[1]+off.z,shape[off])
	WorldGen.set_block(rd,15,5,20,Blocks.Id.SAPLING)
	for x in 2:
		for z in 2:
			var mesh := MeshInstance3D.new()
			mesh.mesh = WorldRoot.build_column_geometry(rd,x,z).mesh
			root.add_child(mesh)
	for label in ["sapling","clouds","rain"]:
		if label == "sapling":
			cam.position = Vector3(15.78,5.91,22.04)
			cam.look_at(Vector3(15.5,5.42,20.5))
		else:
			cam.position = Vector3(16,6.35,25)
			cam.look_at(Vector3(16,10,11))
		weather.cover = 1 if label == "rain" else .12
		weather.wet = 1 if label == "rain" else 0
		weather.update(1,cam.position,1,{Vector2i.ZERO:rd})
		w._apply_daylight()
		sunlight.light_energy = w._sun.light_energy
		for i in 6: await RenderingServer.frame_post_draw
		var path: String = "res://artifacts/"+label+".png"
		if root.get_texture().get_image().save_png(path) != OK:
			quit(1)
			return
		print("CAPTURE_OK ",path)
	w.free()
	quit()
