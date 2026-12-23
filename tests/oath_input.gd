extends "res://tests/kiln_world.gd"

func run():
	if OS.get_environment('HORSE_AUDIO')=='1': set_meta('audio_probe',true)
	if DisplayServer.get_name()=='headless': root.size=Vector2i(1013,450)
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
	var live=preload('res://scripts/living_world.gd').new()
	w._living=live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	for x in range(1,16):
		for z in range(1,16): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	await physics_frame
	inv.set_creative(false)
	var feet:=Vector3(8.5,9,6.5)
	var ride=live.horse_ride
	live.add_actor('wild','animal','horse',Vector3(5.5,9,8.5))
	w.player.camera().look_at(live.actors.wild.node.position+Vector3.UP*1.25)
	inv.add(641)
	inv.select_item(641)
	press(KEY_F)
	var ok:bool = ride.caught.is_empty()
	for block in [true,false]:
		live.guarding = block
		for down in [true,false]:
			var mouse:=InputEventMouseButton.new()
			mouse.button_index=MOUSE_BUTTON_RIGHT
			mouse.pressed=down
			root.push_input(mouse,true)
		ok = ok and ride.caught==('' if block else 'wild') and not w._rmb_held
	print('GEAR_INPUT ',ok,' ',ride.caught)
	w.player.inventory_open=true
	ride.tick(live,w.player.position-Vector3.UP*.85)
	w.player.inventory_open=false
	press(KEY_V)
	ok = ok and 'Guild' in live.message
	w.queue_free()
	await process_frame
	await process_frame
	if ok: print('OATH_INPUT_OK')
	quit(0 if ok else 1)
