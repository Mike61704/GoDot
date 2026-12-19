extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(16,6.35,25)
	cam.look_at(Vector3(16,8,11))
	cam.fov = 58
	SettingsStore.current()["graphics/fog"] = true
	SettingsStore.current()["graphics/fog_density"] = .004
	SettingsStore.current()["graphics/sky"] = true
	SettingsStore._file_existed = true
	var w := WorldRoot.new()
	w._build_environment()
	if not w._env.fog_enabled or w._weather == null:
		quit(1)
		return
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
			for k in range(1,5):
				var far := MeshInstance3D.new()
				far.mesh = mesh.mesh
				far.position = Vector3(0,0,-32*k)
				root.add_child(far)
	cam.position = Vector3(16,6.4,24)
	cam.look_at(Vector3(16,7,9))
	var moon := w._moon.duplicate() as DirectionalLight3D
	root.add_child(moon)
	for label in ["sun","dawn","rain","night"]:
		w._time = {"sun":.45,"dawn":.267,"rain":.45,"night":.0}[label]
		weather.cover = 1 if label == "rain" else .12
		weather.wet = 1 if label == "rain" else 0
		weather.update(0,cam.position,clampf(sin((w._time-.25)*TAU)*2+.35,0,1),{Vector2i.ZERO:rd})
		w._apply_daylight()
		sunlight.light_energy = w._sun.light_energy
		sunlight.rotation = w._sun.rotation
		sunlight.light_color = w._sun.light_color
		moon.light_energy = w._moon.light_energy
		moon.rotation = w._moon.rotation
		print(label, " fog end ",w._env.fog_depth_end)
		for i in 6: await RenderingServer.frame_post_draw
		var path: String = "res://artifacts/fog_"+label+".png"
		if root.get_texture().get_image().save_png(path) != OK:
			quit(1)
			return
		print("CAPTURE_OK ",path)
	w.free()
	quit()
