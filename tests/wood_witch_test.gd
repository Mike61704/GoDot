extends SceneTree

const Live = preload("res://scripts/living_world.gd")
const CELL := Vector2i(-3,-4)
const SITE := Vector3(-713.5,102,-813.5)
const Fixture = preload("res://tests/realms_test.gd").Fixture
class Region extends Fixture:
	func get_block_world(x:int,y:int,z:int) -> int:
		var rd:Dictionary = regions.get(Vector2i(x>>8,z>>8),{})
		return Blocks.Id.AIR if rd.is_empty() else WorldGen.block_at(rd,x&255,y,z&255)

func _initialize(): run.call_deferred()

func coven(live) -> Array:
	return live.actors.values().filter(func(a): return a.key.begins_with("briar/"))

func run():
	var w := Region.new()
	root.add_child(w)
	w._cfg_seed = 1234
	w.player.free()
	w.player = preload("res://scenes/player.tscn").instantiate()
	w.player.external_drive = true
	w.add_child(w.player)
	w.add_child(w._inventory)
	var rd := WorldGen.generate_region(1234,CELL.x,CELL.y)
	w.regions[CELL] = rd
	var live := Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	var witch = live.wood_witch
	assert(witch.find_site(live.gen,CELL,rd)==SITE)
	var p := SITE+Vector3(0,0,5)
	w.player.position = p+Vector3.UP*.84
	live.next_scan = 999
	live._physics_process(1.0/60)
	await physics_frame
	await physics_frame
	assert(coven(live).size()==1)
	var a:Dictionary = coven(live)[0]
	assert(a.kind=="witch" and a.hp>=50)
	var space = w.get_world_3d().direct_space_state
	for x in [0,1.7]:
		var start := SITE+Vector3(x,2,5)
		var ray := PhysicsRayQueryParameters3D.create(start,start+Vector3.FORWARD*5)
		assert(space.intersect_ray(ray).is_empty()==(x==0))
	print("WOOD_WITCH_SITE_OK ",SITE)
	assert(a.engaged)
	for i in 115:
		await physics_frame
		live._physics_process(1.0/60)
		if live.has_node("BriarWarning"): break
	assert(live.has_node("BriarWarning"))
	assert(coven(live).size()==1)
	await capture(w,rd,"warning")
	for i in 95:
		await physics_frame
		live._physics_process(1.0/60)
		if coven(live).size()==2: break
	assert(coven(live).size()==2)
	await process_frame
	live.clock = 5
	witch.tick(live,p)
	assert(coven(live).size()==2 and not live.has_node("BriarWarning"))
	for sec in [13,15,25,27]:
		live.clock = sec
		witch.tick(live,p)
	assert(coven(live).size()==3)
	assert(coven(live)[1].kind!=coven(live)[2].kind)
	print("WOOD_WITCH_SUMMON_OK ",coven(live).map(func(m): return m.kind))
	await capture(w,rd,"bound")
	var summon:Dictionary = coven(live)[1]
	assert(summon.no_reward)
	var old_xp:int = live.xp
	live.hit(summon,999,true)
	assert(live.xp == old_xp)
	w.regions[CELL] = null
	witch.tick(live,p)
	assert(witch.active.is_empty() and coven(live).is_empty())
	await process_frame
	w.regions[CELL] = rd
	var x := floori(SITE.x)&255
	var z := floori(SITE.z)&255
	var old_height = rd.heightmap[x+256*z]
	WorldGen.set_block(rd,x,107,z,Blocks.Id.PLANKS)
	live.clock += 2
	witch.tick(live,p)
	assert(witch.active.is_empty())
	WorldGen.set_block(rd,x,107,z,Blocks.Id.AIR)
	rd.heightmap[x+256*z] = old_height
	live.clock += 2
	witch.tick(live,p)
	assert(coven(live).size()==1)
	var survivor:Dictionary = coven(live)[0]
	survivor.engaged = true
	live.clock += 2
	witch.tick(live,p)
	assert(live.has_node("BriarWarning"))
	live.hit(survivor,999,true)
	witch.tick(live,p)
	await process_frame
	assert(not live.has_node("BriarWarning"))
	live.free()
	w._day += 1
	live = Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	live.wood_witch.tick(live,p)
	assert(live.wood_witch.active.size()==1 and coven(live).is_empty())
	assert(live.state.has("dead/"+summon.key))
	print("WOOD_WITCH_RELOAD_OK")
	var player = w.player
	player.position = SITE+Vector3(0,.86,4.8)
	var ground := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = BoxShape3D.new()
	floor_shape.shape.size = Vector3(4,1,3)
	ground.add_child(floor_shape)
	ground.position = SITE+Vector3(0,-.5,4.5)
	w.add_child(ground)
	for dir in [1,-1]:
		for i in 55:
			await physics_frame
			player.move_and_turn(1.0/60,Vector2(0,dir),0,0)
		print("Briar passage ",player.position-SITE)
		assert(player.position.z-SITE.z<1 if dir==1 else player.position.z-SITE.z>4)
	print("WOOD_WITCH_PASSAGE_OK")
	await capture(w,rd,"interior")
	await create_timer(.75).timeout
	w.free()
	quit()

var cam:Camera3D
func capture(w,rd,tag:String):
	if DisplayServer.get_name()=="headless": return
	if not cam:
		cam = Camera3D.new()
		w.add_child(cam)
		cam.make_current()
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-45,30,0)
		sun.shadow_enabled = true
		w.add_child(sun)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("93b4cf")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color.WHITE
		env.ambient_light_energy = .6
		cam.environment = env
		for x in range(2,5):
			for z in range(12,15):
				for y in [5,6,7]:
					var chunk := MeshInstance3D.new()
					chunk.mesh = Mesher.build_chunk_mesh(rd,x,y,z)
					chunk.position = Vector3(CELL.x*256+x*16,y*16,CELL.y*256+z*16)
					w.add_child(chunk)
	cam.fov = 102
	cam.position = SITE+Vector3(0,1.55,6.48)
	cam.look_at(SITE+Vector3(0,1.31,2))
	await process_frame
	if tag=="interior":
		cam.position = SITE+Vector3(0,2.56,2.26)
		cam.look_at(SITE+Vector3(0,1.93,-1))
	await RenderingServer.frame_post_draw
	print(OS.get_user_data_dir())
	root.get_texture().get_image().save_png("user://briar_"+tag+".png")
