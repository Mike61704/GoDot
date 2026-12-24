extends 'res://tests/crown_wards_view.gd'
func run():
	assert(DisplayServer.get_name()!='headless')
	root.size=Vector2i(1280,720)
	cam=Camera3D.new()
	root.add_child(cam)
	cam.fov=66
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=ProceduralSkyMaterial.new()
	env.sky.sky_material.ground_horizon_color=Color('adc1c9')
	env.sky.sky_material.ground_bottom_color=Color('586b65')
	env.fog_enabled=true
	env.fog_light_color=Color('afc7db')
	env.fog_density=.0026
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color('d6e4ff')
	env.ambient_light_energy=.79
	cam.environment=env
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-39,22,0)
	sun.shadow_enabled=true
	root.add_child(sun)
	visit(Vector2i.ZERO,1337)
	terrain(-72,15,-60,-14)
	await shot('webster',Vector3(-58,2.62,-38),Vector3(-42,1.8,-37))
	var path:='res://artifacts/webster.png'
	assert(root.get_texture().get_image().save_png(path)==OK)
	print('CAPTURE_OK ',path)
	w.free()
	quit()