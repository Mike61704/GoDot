extends SceneTree

const Realms = preload("res://tests/realms_test.gd")
class World extends Realms.Fixture:
	var _cols := {}

const Folk = preload("res://scripts/townsfolk.gd")
const Gear = preload("res://scripts/frontier_assets.gd")
const RIGHT = "RightArm/RightHand/Equipment"
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, message:String) -> void:
	if not ok:
		failed = true
		push_error(message)

func run() -> void:
	var w := World.new()
	root.add_child(w)
	w.setup()
	var live := preload("res://scripts/living_world.gd").new()
	w.add_child(live)
	live.set_physics_process(false)
	live.label.hide()
	var site := preload("res://scripts/realm_sites.gd").plan(live.gen,0,0)
	var base := Vector3(site.center)+Vector3(.5,1,.5)
	w.player.position = base+Vector3.UP*.85
	live.populate(base)
	var actors := {}
	for a in live.actors.values():
		if a.group not in ["citizen","town"]: continue
		a.node.set_process(false)
		a.node.pose(0)
		var label:String = a.get("title",a.kind)
		actors[label] = a
		if a.kind == "villager": check(not a.node.torso.get_node(RIGHT).visible,label+" carries groceries")
	for title in ["Knight","King","Child","Traveler","Smith","merchant","healer","innkeeper","bard"]:
		check(actors.has(title),"Missing "+title)
	for role in Folk.ROLES:
		var body = Folk.create(role,12,7)
		check(body.torso.get_node(RIGHT).visible == (role in ["guard","hunter","knight","sorcerer","witch"]),role+" idle equipment")
		body.free()
	for role in ["merchant","innkeeper","healer"]:
		var shop = actors[role].node
		shop.task = live.Street.JOBS.find(role)
		shop.pose(.4)
		check(shop.torso.get_node(RIGHT).visible,role+" missing shop prop")
		shop.task = -1
		shop.pose(.5)
		check(not shop.torso.get_node(RIGHT).visible,role+" shop prop leaked")
	var smith = actors.blacksmith
	for tick in 600:
		live.clock += .05
		live.resident(smith,.05)
		if smith.node.task == 0: break
	print("Smith arrival ",smith.node.position-base)
	check(smith.node.task == 0,"Guild smith never arrives")
	var anvil:MeshInstance3D
	for part in live.homes[smith.village].get_children():
		if part is MeshInstance3D and part.mesh == Gear.model(506) and part.global_position.distance_to(smith.node.position)<1.5:
			anvil = part
	check(anvil != null,"Missing guild anvil")
	var hammer = smith.node.torso.get_node(RIGHT)
	var face := Vector3(-7.5,13,0)/32
	smith.node.pose(0)
	var hit:Vector3 = anvil.to_local(hammer.to_global(face))
	check(hammer.visible and absf(hit.y-23.0/32)<.005 and absf(hit.z)<.2 and absf(hit.x)<.27,"Off anvil: "+str(hit))
	var grip:Vector3 = hammer.to_local(hammer.get_parent().to_global(Vector3(0,-8,1)/32))
	check(absf(grip.z)<.07 and absf(grip.x)<.07 and grip.y>-.185,"Grip slipped "+str(grip))
	smith.node.pose(.8)
	check(anvil.to_local(hammer.to_global(face)).y > 1.42,"No hammer lift")
	var bard = actors.bard.node
	bard.set_meta("playing_lute",true)
	var lute = bard.torso.get_node(RIGHT)
	var strum = lute.get_parent()
	for time in [.08,.23]:
		bard.pose(time)
		var pick:Vector3 = lute.to_local(strum.to_global(Vector3(0,-8,1)/32))*32
		check(absf(pick.x+2)<4 and absf(pick.y-2)<3 and absf(pick.z-6)<2,"Hand misses strings: "+str(pick))
	var court = actors.Smith
	live.resident(court,.05)
	court.node.pose(0)
	var court_hammer = court.node.torso.get_node(RIGHT)
	check(court_hammer.visible,"Court smith missing hammer")
	var fist:Vector3 = court_hammer.to_local(court_hammer.get_parent().to_global(Vector3(0,-8,1)/32))
	check(absf(fist.z)<.07 and absf(fist.x)<.07 and fist.y>-.185,"Hammer outside palm "+str(fist))
	var traveler = actors.Traveler
	traveler.away = 0
	traveler.index = 6
	traveler.node.position = base+traveler.circuit[6]
	live.resident(traveler,.05)
	traveler.node.pose(0)
	var low:Vector3 = traveler.meal.global_position
	traveler.node.pose(1)
	check(traveler.meal.visible and traveler.meal.global_position.y>low.y+.22,"Traveler doesn't drink")
	check(not traveler.node.torso.get_node(RIGHT).visible,"Basket at supper")
	var shopper = live.actors[smith.village+"family/0"]
	w._time = .32
	for tick in 1000:
		live.clock += .05
		live.resident(actors.merchant,.05)
		live.resident(shopper,.05)
		shopper.node.pose(live.clock)
		if shopper.get("social_topic") == "shopping":
			check(shopper.node.torso.get_node(RIGHT).visible,"Family shopper missing basket")
		else: check(not shopper.node.torso.get_node(RIGHT).visible,"Basket away from stall")
	check(shopper.get("social_topic") == "shopping","No sale at generated stall")
	var customer = live.actors[smith.village+"family/1"]
	customer.node.position = actors.merchant.node.position+Vector3.RIGHT*1.55
	customer.goal = customer.node.position
	customer.plan = {"peer":actors.merchant.key}
	customer.agenda = "market"
	customer.node.pose(0)
	check(customer.node.torso.get_node(RIGHT).visible,"Shopper missing basket")
	customer.goal += Vector3.RIGHT
	customer.node.pose(0)
	check(not customer.node.torso.get_node(RIGHT).visible,"Basket en route")
	customer.node.position = base+Vector3(-3,0,1)
	customer.goal = customer.node.position
	customer.agenda = "visit"
	customer.node.pose(1)
	check(customer.node.torso.get_node("LeftArm").rotation.x < -.3,"No greeting")
	customer.agenda = "meal"
	customer.node.pose(1)
	var loaf = customer.node.torso.get_node("LeftArm/LeftHand/Bread")
	var mouth:Vector3 = customer.node.torso.get_node("Head").to_global(Vector3(0,2.6,6.6)/32)
	check(loaf.visible and mouth.distance_to(loaf.to_global(loaf.mesh.get_aabb().get_center()))<.16,"Bread misses mouth")
	var child = live.actors[smith.village+"child0"].node
	live.actors[smith.village+"child0"].activity = "Counting"
	child.pose(1)
	check(child.torso.get_node("LeftArm/LeftHand").global_position.y > child.position.y+.68,"Child not counting")
	if DisplayServer.get_name() != "headless":
		var region:Dictionary = w.regions[Vector2i.ZERO]
		for z in range(4,11):
			for x in range(5,11):
				var part := MeshInstance3D.new()
				part.mesh = WorldRoot.build_column_geometry(region,x,z).mesh
				root.add_child(part)
		var cam := Camera3D.new()
		root.add_child(cam)
		cam.environment = Environment.new()
		cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		cam.environment.ambient_light_color = Color.WHITE
		cam.environment.ambient_light_energy = .85
		cam.fov = 54
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-44,25,0)
		root.add_child(sun)
		var sheet := Image.create(1280,2160,false,Image.FORMAT_RGB8)
		var i := 0
		for spec in [[smith.node,0,Vector3(-1.24,1.75,1.93)],[smith.node,.8,Vector3(-1.24,1.75,1.93)],
			[bard,.08,Vector3(1.32,1.48,1.83)],[bard,.23,Vector3(1.32,1.48,1.83)],
			[customer.node,0,Vector3(-.9,1.35,2)],[customer.node,1,Vector3(-.9,1.35,2)],
			[actors.King.node,0,Vector3(.7,1.55,-2.45)],[actors.Knight.node,0,Vector3(.7,1.55,-2.45)],
			[child,1,Vector3(.2,1.05,1.6)],[traveler.node,1,Vector3(1.65,1.35,-.45)],
			[shopper.node,1,Vector3(2.1,1.55,-1.45)],[customer.node,1,Vector3(-.9,1.35,2)]]:
			if i == 11: customer.agenda = "visit"
			var body = spec[0]
			body.pose(spec[1])
			cam.position = body.position+spec[2]
			var focus:Vector3 = body.position
			if body == shopper.node:
				actors.merchant.node.pose(1)
				focus = focus.lerp(actors.merchant.node.position,.45)
			cam.look_at(focus+Vector3.UP*(.64 if body == child else .97))
			for frame in 3: await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.resize(640,360)
			image.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(image,Rect2i(0,0,640,360),Vector2i(i%2*640,(i>>1)*360))
			i += 1
		var path := OS.get_user_data_dir()+"/resident57.png"
		check(sheet.save_png(path)==OK,"Capture failed")
		print(path)
	w._time = .49
	live.resident(shopper,.05)
	shopper.node.pose(1)
	check(not shopper.node.torso.get_node(RIGHT).visible,"Basket after shopping")
	w.queue_free()
	await process_frame
	await process_frame
	if not failed: print("RESIDENT_POSES57_OK")
	quit(int(failed))
