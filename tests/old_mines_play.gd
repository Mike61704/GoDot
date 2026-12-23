extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func face(world, q:Vector3, direction:Vector3, pitch:float) -> void:
	world.player.global_position = q+Vector3(.5,.86,.5)
	world.player.view_yaw = atan2(-direction.x,-direction.z)
	world.player.view_pitch = pitch
	world.player.velocity = Vector3.ZERO
	for frame in 65: await physics_frame
	assert(absf(world.player.position.y-q.y-.85)<.15)

func capture(label:String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var path := OS.get_user_data_dir()+"/mine_"+label+".png"
	assert(root.get_texture().get_image().save_png(path)==OK)
	print(path)

func interact_key() -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = Bindings.key("interact")
		event.pressed = down
		root.push_input(event,true)
		await physics_frame

func run() -> void:
	var save_root := "user://old_mines_"+str(Time.get_ticks_usec())
	for repeat in 3:
		var world = load("res://scenes/world.tscn").instantiate()
		world.world_seed = 1337
		world.save_root = save_root
		world.load_radius = 0
		root.add_child(world)
		for frame in 500:
			await physics_frame
			if world._living.initialized and world._inv_loaded: break
		var live = world._living
		var inv:PlayerInventory = world._inventory
		inv.set_creative(false)
		if not repeat:
			await face(world,Vector3(223,58,64),Vector3.FORWARD,-.17)
			await capture("mouth")
			assert(live.old_mines.root.find_children("*","OmniLight3D",true,false).size()==3)
			world.player.external_drive = true
			for frame in 90:
				await physics_frame
				world.player.move_and_turn(1.0/60,Vector2.DOWN,0,-.07)
				if world.player.position.z<60.5: break
			assert(world.player.position.z<60.5 and absf(world.player.position.y-58.85)<.1)
			world.player.external_drive = false
			await capture("gallery")
			await face(world,Vector3(223,58,60),Vector3(-.43,0,-1),.16)
			await capture("web")
			await face(world,Vector3(215,58,44),Vector3.LEFT,-.21)
			await capture("siding")
		await face(world,Vector3(212,58,44),Vector3.LEFT,-.45)
		var p:Vector3 = world.player.position-Vector3.UP*.85
		if repeat==0:
			var region:Dictionary = world.regions[Vector2i.ZERO]
			assert(live.interact(p,false).contains("minecart"))
			world.regions[Vector2i.ZERO] = true
			assert(live.old_mines.hint(live,p,true)=="")
			live.old_mines.tick(live,p)
			assert(not live.old_mines.cart)
			world.regions[Vector2i.ZERO] = region
			# Leave only the cart and two adjacent supports under the player.
			for run_data in region.old_mine.runs:
				for j in run_data[2]:
					var q:Vector3i = run_data[0]+run_data[1]*j
					if q.z==44 and q.x in [210,211,212]: continue
					WorldGen.set_block(region,q.x,q.y-1,q.z,Blocks.Id.AIR)
			assert(world._flush_cell(Vector2i.ZERO))
		elif repeat==2:
			assert(world._disk_n>0)
			assert(world.get_block_world(223,58,51)==Blocks.Id.PLANKS)
			assert(inv.count_of(307)==1)
			assert(is_instance_valid(live.old_mines.cart))
			assert(live.old_mines.cart.mesh==preload("res://scripts/minecart.gd").mesh(false))
			assert(not live.interact(p,true).contains("minecart"))
			assert(inv.count_of(307)==1)
			await capture("empty")
			live.old_mines.tick(live,Vector3(128,110,128))
			assert(not is_instance_valid(live.old_mines.root))
		else:
			assert(world._disk_n>0 and world.get_block_world(223,57,51)==Blocks.Id.AIR)
			if not live.interact(p,false).contains("minecart"):
				push_error("Missing loaded minecart prompt at siding")
				quit(1)
				return
			await capture("loaded")
			var rd:Dictionary = world.regions[Vector2i.ZERO]
			WorldGen.set_block(rd,211,59,44,Blocks.Id.STONE)
			assert(not live.interact(p,true).contains("minecart") and inv.count_of(307)==0)
			WorldGen.set_block(rd,211,59,44,Blocks.Id.AIR)
			inv.add(Blocks.Id.STONE,10000)
			await interact_key()
			assert(inv.count_of(307)==0 and live.message.contains("full"))
			inv.remove(Blocks.Id.STONE,inv.count_of(Blocks.Id.STONE))
			await interact_key()
			await interact_key()
			print("MINE_USE ",live.message," ore=",inv.count_of(307)," fits=",inv.fits(307,1)," position=",world.player.position," prompt=",live.interact(p,false))
			assert(inv.count_of(307)==1)
			WorldGen.set_block(rd,223,58,51,Blocks.Id.PLANKS)
			assert(world._flush_cell(Vector2i.ZERO))
		world.queue_free()
		await process_frame
		await process_frame
	print("OLD_MINES_PLAY_OK full refusal, one ore, region + inventory reload")
	quit()