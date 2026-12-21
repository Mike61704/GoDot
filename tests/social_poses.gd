extends SceneTree

const Folk = preload("res://scripts/townsfolk.gd")
var live = preload("res://scripts/living_world.gd").new()
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, message:String) -> void:
	if not ok:
		failed = true
		push_error(message)

func resident(role:String, task:int, seat:int) -> Dictionary:
	var body = Folk.create(role,24,seat)
	live.add_child(body)
	body.set_process(false)
	body.position.x = (seat-1.5)*1.42
	body.rotation.y = -.42
	body.task = task
	var a := {"key":role,"group":"town","kind":role,"node":body,"village":"square"}
	live.actors[role] = a
	return a

func run() -> void:
	var world = preload("res://tests/realms_test.gd").Fixture.new()
	root.add_child(world)
	world.setup()
	world.add_child(live)
	live.set_physics_process(false)
	live.label.hide()
	var roles := ["merchant","healer","innkeeper","villager"]
	for i in roles.size():
		var a := resident(roles[i],[2,7,1,-1][i],i)
		var actor = a.node
		actor.pose(.45)
		var arm:Node3D = actor.actions.right
		var normal := arm.rotation
		if i < 3:
			a.shop_action = ["stock","craft","serve"][i]
			actor.pose(.45)
			check(arm.rotation.distance_to(normal) > .18,roles[i]+" lacks distinct reach")
			check(actor.actions.equipment.visible,"Missing work prop")
			var reach_pose := arm.rotation
			actor.pose(1.1)
			check(arm.rotation.distance_to(reach_pose) > .045,"Static work pose")
			actor.pose(.45)
	var friend:Dictionary = live.actors.villager
	var body = friend.node
	friend.activity = "Listening"
	body.pose(.45)
	var neutral:Vector3 = body.actions.left.rotation
	friend.reaction = "laugh"
	friend.react_until = live.clock+1.2
	live.clock += .45
	body.pose(.45)
	check(body.actions.left.rotation.distance_to(neutral) > .5,"Listener never chuckles")
	var nod:float = body.actions.head.rotation.x
	live.clock += .16
	body.pose(.45)
	check(absf(body.actions.head.rotation.x-nod) > .06,"No second chuckle beat")
	live.clock = friend.react_until
	body.pose(.45)
	check(body.actions.left.rotation.is_equal_approx(neutral),"Chuckle outlasts reaction")
	live.clock -= .75
	body.pose(.45)
	var laugh_pose:Vector3 = body.actions.left.rotation
	friend.talk_after = live.clock+1
	body.pose(.45)
	check(body.actions.left.rotation.is_equal_approx(neutral),"Interrupted direct speech")
	friend.erase("talk_after")
	body.set_meta("swing_start",live.clock)
	body.pose(.45)
	check(body.actions.left.rotation.distance_to(laugh_pose) > .5,"Interrupted combat")
	body.remove_meta("swing_start")
	friend.erase("reaction")
	friend.activity = "Off duty"
	body.profile.habit = "sway"
	var seen := {}
	var busy := 0
	for i in 600:
		body.pose(i*.1)
		var actions = body.actions
		if actions.left.rotation.z > 1.8: seen.stretch = i*.1
		if actions.palm.rotation.x < -.6: seen.gesture = i*.1
		if actions.head.rotation.x > .21: seen.nod = i*.1
		if absf(actions.head.rotation.y) > .44: seen.look = i*.1
		if actions.left.rotation.length() > .2 or actions.head.rotation.length() > .12: busy += 1
	check(seen.size()==4,"Missing off-duty actions: saw "+str(seen))
	check(busy < 160,"No quiet intervals")
	body.set_meta("gait",Vector2(1,1))
	body.pose(seen.get("stretch",0))
	check(absf(body.actions.left.rotation.z)<.01,"Stretch while walking")
	body.remove_meta("gait")
	friend.reaction = "laugh"
	body.pose(.45)
	var trades := [resident("farmer",3,0),resident("hunter",5,1),resident("blacksmith",0,2)]
	for worker in trades:
		worker.node.hide()
	if DisplayServer.get_name() != "headless":
		var cam := Camera3D.new()
		root.add_child(cam)
		cam.environment = Environment.new()
		cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		cam.environment.ambient_light_color = Color.WHITE
		cam.environment.ambient_light_energy = .8
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-44,25,0)
		root.add_child(sun)
		cam.position = Vector3(0,1.45,4.35)
		cam.fov = 48
		cam.look_at(Vector3.UP)
		await capture("poses")
		for i in 3:
			live.actors[roles[i]].node.hide()
	for i in trades.size():
		var worker:Dictionary = trades[i]
		var rig = worker.node.actions
		worker.node.show()
		worker.shop_action = "serve" if i==2 else "craft"
		worker.node.pose(.45)
		check(rig.right.rotation.x < -.65,worker.kind+" not working")
		check(not rig.equipment.visible,"Wrong tool for "+worker.kind)
		if i==0: check(absf(rig.left.rotation.x-rig.right.rotation.x)<.1,"Baker not kneading with both hands")
		worker.reaction = "laugh"
		worker.react_until = live.clock+.75
		var hold:Transform3D = rig.left.transform
		worker.node.pose(.45)
		check(hold.is_equal_approx(rig.left.transform),"Laugh interrupted work")
	if DisplayServer.get_name() != "headless":
		friend.erase("reaction")
		body.pose(seen.get("stretch",0))
		await capture("trades")
		print(OS.get_user_data_dir())
	var server:Dictionary = live.actors.innkeeper
	server.node.show()
	server.node.task = -1
	server.erase("shop_action")
	server.activity = "Bringing drinks"
	server.node.set_meta("gait",Vector2(1,1))
	server.node.pose(.45)
	var cup = server.node.actions.equipment
	check(cup.visible and cup.global_basis.y.normalized().dot(Vector3.UP)>.99,"Dropped drink en route")
	server.activity = "Returning to the bar"
	server.node.pose(.45)
	check(not cup.visible,"Still carrying delivered drink")
	world.queue_free()
	await process_frame
	await process_frame
	if not failed: print("SOCIAL_POSES_OK")
	quit(int(failed))

func capture(label:String) -> void:
	for frame in 3: await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("user://"+label+".png")==OK,"Capture failed")
