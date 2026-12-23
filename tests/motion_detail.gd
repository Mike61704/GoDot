extends SceneTree
const Animals=preload('res://scripts/fauna.gd')
const Folk=preload('res://scripts/townsfolk.gd')
const Foes=preload('res://scripts/monsters.gd')
func _initialize(): run.call_deferred()
func run():
	var actors:=[Folk.create('guard',72,2),Foes.create('bandit',83,2),Animals.create('cow')]
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.position=Vector3(0,1.5,6)
	cam.look_at(Vector3(0,.95,0))
	cam.fov=27
	var lamp:=DirectionalLight3D.new()
	lamp.rotation_degrees=Vector3(-47,32,0)
	root.add_child(lamp)
	var env:=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.6
	cam.environment=env
	for i in actors.size():
		var actor=actors[i]
		root.add_child(actor)
		actor.set_process(false)
		actor.position.x=(i-1)*1.55-.25
		actor.rotation.y=-.88 if i<2 else -2.65
		if i<2:
			actor.set_meta('gait',Vector2(1.3,1))
			actor.pose(.5)
		else: Animals.pose(actor,1.3,1)
		if i<2:
			var stride=preload('res://scripts/stride.gd')
			stride.track(actor,.1)
			actor.position.z+=.13
			stride.track(actor,.1)
			assert(actor.get_meta('gait').y>.5)
			actor.position.z-=.13
			actor.remove_meta('stride_anchor')
			stride.track(actor,.1)
			stride.track(actor,.1)
			assert(actor.get_meta('gait').y==0)
			actor.set_meta('gait',Vector2(1.3,1))
	if DisplayServer.get_name()!='headless':
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png('res://artifacts/motion_detail.png')
		print('CAPTURE_OK res://artifacts/motion_detail.png')
	for i in 2:
		var actor=actors[i]
		var rig=actor.torso if i==0 else actor.body
		var l=rig.get_node('LeftLeg')
		var r=rig.get_node('RightLeg')
		assert(l.rotation.x*r.rotation.x<-.04,'Legs not striding')
		actor.set_meta('gait',Vector2.ZERO)
		actor.pose(.5)
		assert(is_zero_approx(l.rotation.x) and is_zero_approx(r.rotation.x))
	var body:=actors[2].get_node('Body') as Node3D
	var start:=body.transform
	Animals.pose(actors[2],2.2,1)
	assert(not body.transform.is_equal_approx(start),'No weight transfer')
	Animals.pose(actors[2],1.3,1)
	assert(body.transform.is_equal_approx(start))
	print('MOTION_DETAIL_OK')
	quit()
