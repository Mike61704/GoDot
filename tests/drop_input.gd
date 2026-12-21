extends SceneTree
var w=preload('res://tests/dismantle_test.gd').Bench.new()
func _initialize():run.call_deferred()
func press(code,shift:=false):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		e.shift_pressed=shift
		root.push_input(e,true)
func move(pt:Vector2):
	var motion:=InputEventMouseMotion.new()
	motion.position=pt
	root.push_input(motion,true)
func mouse(pt:Vector2, down:bool):
	move(pt)
	var e:=InputEventMouseButton.new()
	e.position=pt
	e.pressed=down
	e.button_index=MOUSE_BUTTON_LEFT
	root.push_input(e,true)

func capture(label:String):
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	assert(img.save_png("user://drop_"+label+".png")==OK)
	print(OS.get_user_data_dir()," ",label)

func run():
	SettingsStore._loaded=true
	SettingsStore._cache=SettingsStore.DEFAULTS.duplicate()
	root.size=Vector2i(1280,720)
	w.streaming=false
	w._save_base='user://use_'+str(Time.get_ticks_usec())
	w.rd=preload('res://tests/mesher_test.gd')._blank_rd()
	WorldRoot.set_ray_world(w.rd)
	root.add_child(w)
	var inv=PlayerInventory.new()
	inv.save_path_override=w._seed_save_dir().path_join('player_save.json')
	w.add_child(inv)
	w._inventory=inv
	w._inv_loaded=true
	inv.ensure_ready()
	w.player=preload('res://scenes/player.tscn').instantiate()
	w.player.external_drive=true
	w.player.position=Vector3(8.5,9.85,9)
	w.add_child(w.player)
	w.hud=GameHUD.new()
	w.hud.setup(w,w.player)
	w.add_child(w.hud)
	w.hud.attach_inventory(inv)
	for x in range(5,12):
		for z in range(3,12): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	w.scripted_drive=false
	inv.add(103)
	assert(not inv.release_stack(0,true,Vector3(8.5,10,6)).is_empty())
	assert(inv.save_to_disk())
	w._inv_loaded=false
	w._m9_tick(1.0/60)
	assert(inv.count_of(103)==0 and w._drops.size()==1,'no starter duplication on reload')
	inv.load_data({})
	inv.add(Blocks.Id.DIRT,6)
	press(KEY_Q)
	assert(inv.selected_count()==6 and w._drops.is_empty(), 'shield in gameplay')
	press(KEY_E)
	for size in [Vector2i(577,360),Vector2i(1920,1080),Vector2i(1280,720)]:
		root.size=size
		for frame in 3:await process_frame
		await capture(str(size.x))
		assert(w.hud._drop_hint.position.y > 535, 'clear footer separator')
	var pt:Vector2=w.hud._panel_slots[27].bg.get_global_rect().get_center()
	move(pt)
	var panel:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(1,2,.1)
	panel.add_child(shape)
	w.add_child(panel)
	panel.position=Vector3(8.5,10,8.5)
	await physics_frame
	press(KEY_Q)
	assert(inv.selected_count()==6 and w._drops.is_empty(),'closed pane blocks toss')
	panel.position=Vector3(8.5,9.45,6.5)
	panel.rotation.x=PI/2
	await physics_frame
	press(KEY_Q)
	if inv.selected_count()!=5 or w._drops.size()!=1:
		push_error('Q should toss exactly one unit')
		w.free()
		quit(1)
		return
	press(KEY_Q,true)
	assert(inv.selected_count()==0 and w._drops.size()==2 and w._drops[1].count==5)
	var origin:Vector3=w.player.position
	var first:ItemDrop=w._drops[0]
	var start:=first.position
	for i in 30:w._tick_drops(1.0/60)
	assert(first.position.y>=9.5,'raised floor supports drop')
	panel.free()
	assert(first.position.z < start.z-1 and first.position.z < origin.z-1.5,'forward toss')
	press(KEY_ESCAPE)
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-55,25,0)
	w.add_child(light)
	var floor_mesh:=MeshInstance3D.new()
	floor_mesh.mesh=PlaneMesh.new()
	floor_mesh.mesh.size=Vector2(7,9)
	floor_mesh.position=Vector3(8.5,9,7)
	w.add_child(floor_mesh)
	w.player.get_node('Camera3D').look_at(first.position)
	await capture('world')
	w.player.position=first.position
	for i in 15:w._tick_drops(1.0/60)
	assert(inv.count_of(Blocks.Id.DIRT)==0,'pickup delay')
	inv.add(Blocks.Id.STONE,PlayerInventory.MAX_STACK*PlayerInventory.TOTAL_SLOTS)
	for i in 90:w._tick_drops(1.0/60)
	assert(w._drops.size()==2,'full inventory retains both drops')
	assert(inv.save_to_disk())
	inv.load_data({})
	assert(w._drops.is_empty() and inv.load_from_disk())
	for path in [inv.save_path_override,w._seed_save_dir(),w._save_base]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	assert(w._drops.size()==2,'restore once')
	inv.remove(Blocks.Id.STONE,PlayerInventory.MAX_STACK)
	set_meta('audio_probe',true)
	for i in 150:w._tick_drops(1.0/60)
	assert(w._drops.is_empty() and inv.count_of(Blocks.Id.DIRT)==6,'recover exactly once')
	inv.load_data(inv.save_data())
	assert(w._drops.is_empty(),'no duplicate on reload')
	assert(preload('res://scripts/play_audio.gd').deadlines.has('trade.pickup'))
	w.player.position=origin
	inv.load_data({"v":2,"slots":[{"i":9,"id":2,"n":3},{"i":0,"id":2,"n":5}]})
	press(KEY_E)
	var bag:Vector2=w.hud._panel_slots[0].bg.get_global_rect().get_center()
	var outside:=Vector2(5,5)
	move(outside)
	press(KEY_Q)
	assert(inv.count_of(2)==8,'outside hover')
	mouse(bag,true)
	mouse(Vector2(-2,-2),false)
	assert(inv.count_of(2)==8,'outside viewport')
	mouse(bag,true)
	assert(inv.count_of(2)==8,'no commit on drag start')
	mouse(w.hud._panel.get_global_rect().position+Vector2(10,10),false)
	assert(inv.count_of(2)==8 and w.hud.held_total()==0,'invalid drag')
	mouse(bag,true)
	press(KEY_ESCAPE)
	mouse(outside,false)
	assert(inv.count_of(2)==8 and w._drops.is_empty(),'cancel')
	press(KEY_E)
	mouse(bag,true)
	mouse(outside,false)
	assert(inv.selected_count()==5 and inv.count_of(2)==5 and w._drops.size()==1 and w._drops[0].count==3,'drop bag stack')
	move(pt)
	SettingsStore.current()['keys/guard']=KEY_V
	press(KEY_Q)
	assert(inv.selected_count()==5,'respect remap')
	press(KEY_V)
	assert(inv.selected_count()==4,'remapped bag drop')
	mouse(pt,true)
	mouse(bag,false)
	assert(inv.selected_count()==0 and inv.count_of(2)==4 and w.hud.held_total()==0,'move between slots')
	press(KEY_ESCAPE)
	inv.set_creative(true)
	press(KEY_E)
	mouse(pt,true)
	press(KEY_V,true)
	mouse(outside,false)
	assert(inv.count_of(2)==4 and w._drops.size()==2,'no Creative drops')
	var row={"id":103,"count":1,"x":8,"y":9,"z":6}
	inv.load_data({"v":2,"slots":[],"ground_stacks":[row,row.merged({"id":103.9},true),row.merged({"count":2.9},true)]})
	assert(inv.ground_stacks.size()==1,'reject fractional loot')
	# The last inventory events occur in a single frame. Let the mixer finish
	# those one-shots before destroying their owner and shutting down Godot.
	remove_meta('audio_probe')
	await create_timer(1.5).timeout
	w.free()
	await process_frame
	await process_frame
	print('DROP_INPUT_OK')
	quit()
