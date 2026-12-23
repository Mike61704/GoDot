extends SceneTree

const Live = preload('res://scripts/living_world.gd')
const Test = preload('res://tests/mage_hall_test.gd')

func _initialize(): run.call_deferred()

func run():
	root.size = Vector2i(1280,720)
	var w := Test.Fixture.new()
	root.add_child(w)
	w.player.free()
	w.player = Test.Guest.new()
	var cam := Camera3D.new()
	cam.name = 'Camera3D'
	w.player.add_child(cam)
	cam.position.y = .75
	w.setup()
	var live = Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	var base := Vector3(live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	var p := base+Test.LOT
	live.populate(p)
	live.castle_stable.tick(live,p)
	var before := '--before' in OS.get_cmdline_user_args()
	var hall = null if before else live.mage_hall
	for x in range(8,11):
		for z in range(8,11):
			var mesh := MeshInstance3D.new()
			mesh.mesh = WorldRoot.build_column_geometry(w.regions[Vector2i.ZERO],x,z).mesh
			w.add_child(mesh)
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_SKY
	cam.environment.sky = Sky.new()
	cam.environment.sky.sky_material = ProceduralSkyMaterial.new()
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color('e2edff')
	cam.environment.ambient_light_energy = .72
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-51,158,0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var views := [['court',Vector3(-3,0,-8),Vector3(0,3.18,0)],['lesson',Vector3(-.25,0,-1.85),Vector3(.18,1.44,.6)],['practice',Vector3(.38,0,-1.69),Vector3(.72,1.2,.26)],['approach',Vector3(-10,0,-2.5),Vector3(0,2,0)],['plan',Vector3(-5,19,-6),Vector3(-4,0,-5)]]
	views.append_array([
		['skyline',Vector3(-10,3,-13),Vector3(-.5,7,-1)],
		['stairs',Vector3(-.66,0,1.38),Vector3(-1.94,2.25,-1.45)],
		['archive',Vector3(-2.35,3.4,-3.72),Vector3(.69,4.62,.6)],
		['gallery',Vector3(2.34,3.4,1.57),Vector3(-2.5,4.88,-2.7)],
		['tower',Vector3(-2.87,6.8,1.69),Vector3(.7,8.09,-2.03)],
		['range',Vector3(.28,6.8,.9),Vector3(.18,8,-3.72)],
	])
	for view in views:
		w.player.position = p+view[1]+Vector3.UP*.85
		cam.look_at(p+view[2])
		if hall:
			for step in (84 if view[0]=='practice' else 16):
				live.clock += .05
				hall.tick(live,p+view[1])
		for j in 6: await RenderingServer.frame_post_draw
		var path := 'user://mage514_'+('before_' if before else '')+str(view[0])+'.png'
		print(ProjectSettings.globalize_path(path))
		if root.get_texture().get_image().save_png(path)!=OK:
			w.free()
			quit(1)
			return
	print('MAGE_HALL_REVIEW_OK')
	w.free()
	quit()
