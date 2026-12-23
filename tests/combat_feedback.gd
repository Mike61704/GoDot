extends SceneTree
const Living = preload("res://scripts/living_world.gd")
const Fixture = preload("res://tests/realms_test.gd").Fixture
func _initialize(): run.call_deferred()
func run():
	var world := Fixture.new()
	root.add_child(world)
	world.add_child(world.player)
	world.add_child(world._inventory)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	world.player.add_child(cam)
	cam.position = Vector3(0,1,0)
	var live := Living.new()
	world.add_child(live)
	live.set_physics_process(false)
	await process_frame
	await process_frame
	live.damage(2,"Zombie")
	await create_timer(.07).timeout
	await process_frame
	assert(absf(cam.rotation.z) > .005 and live.has_node("Status/Hurt"),"missing hurt roll or pulse")
	await create_timer(.4).timeout
	assert(is_zero_approx(cam.rotation.z) and live.get_node("Status/Hurt").color.a == 0)
	live.add_actor("cow","animal","cow",Vector3(0,0,-2))
	var cow:Node3D=live.actors.cow.node
	assert(live.body_bounds(live.actors.cow).size.x>2.2)
	cam.position.x=1.14
	assert(live.strike(cam,4,false),"cow nose missed")
	cam.position.x=0
	live.hit(live.actors.cow,99,true)
	await create_timer(.65).timeout
	assert(absf(cow.basis.x.normalized().y)<.05 and absf(cow.basis.y.normalized().y)<.05,"cow not on side")
	if "--village-shot" in OS.get_cmdline_user_args():
		var sun:=DirectionalLight3D.new()
		world.add_child(sun)
		sun.rotation_degrees=Vector3(-42,22,0)
		live.add_actor("bard","town","bard",Vector3(-1.5,0,-2))
		var bard=live.actors.bard.node
		bard.set_meta("playing_lute",true)
		bard.set_process(false)
		var floor_mesh:=MeshInstance3D.new()
		floor_mesh.mesh=PlaneMesh.new()
		floor_mesh.scale=Vector3.ONE*12
		world.add_child(floor_mesh)
		cam.position=Vector3(.1,1.7,1.2)
		cam.look_at(Vector3(-.35,.85,-2))
		for idx in 2:
			bard.pose(.08+idx*.15)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://artifacts/bard_cow%d.png" % idx)
		live.remove_actor("bard")
		cam.rotation=Vector3.ZERO
		cam.position=Vector3(0,1,0)
	live.add_actor("dog","animal","dog",Vector3(.76,0,-2))
	var dog:Node3D = live.actors.dog.node
	assert(live.strike(cam,4,false),"missed flank")
	live.hit(live.actors.dog,99,true)
	assert(not live.strike(cam,4,false))
	await create_timer(.7).timeout
	assert(is_instance_valid(dog) and absf(dog.rotation.x)>1.3,"did not fall")
	await create_timer(4.5).timeout
	assert(not is_instance_valid(dog))
	live.add_actor("g","town","guard",Vector3.ZERO)
	live.add_actor("z","enemy","zombie",Vector3(0,0,1.2))
	var g:Dictionary=live.actors.g
	var z:Dictionary=live.actors.z
	live.hunt(g,z)
	assert(z.hp==z.max_hp,"guard damage before contact")
	live.clock+=.16
	live.hunt(g,z)
	await process_frame
	await process_frame
	assert(absf(g.node.torso.get_node("RightArm").rotation.x)>1.0)
	live.clock+=.10
	live.hunt(g,z)
	assert(z.hp==z.max_hp-4 and z.hit>live.clock)
	live.hunt(g,z)
	assert(z.hp==z.max_hp-4)
	z.goal=g.node.position
	assert(not live.contact(z,"player"))
	live.clock+=.16
	await process_frame
	await process_frame
	assert(absf(z.node.body.get_node("RightArm").rotation.x)>1.0)
	if "--combat-shot" in OS.get_cmdline_user_args():
		var sun:=DirectionalLight3D.new()
		world.add_child(sun)
		sun.rotation_degrees=Vector3(-40,35,0)
		cam.position=Vector3(3.1,1.45,.6)
		cam.look_at(Vector3(0,1,.6))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/combat_feedback.png")
	live.clock+=.10
	assert(live.contact(z,"player"))
	DirAccess.remove_absolute(live.path)
	DirAccess.remove_absolute(world.folder)
	print("COMBAT_FEEDBACK_OK")
	quit()