extends "res://tests/kiln_world.gd"
## Exercise the remapped living-world binding after a genuine save and remount.
func run():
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
	var d=live.decor
	var cam=w.player.get_node('Camera3D')
	var key=str(Cell)
	for x in range(5,12):
		for z in range(4,10): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	await physics_frame
	const props = preload("res://scripts/prop_use.gd")
	var p: Vector3 = w.player.position - Vector3.UP*.85
	inv.set_creative(false)
	SettingsStore.current()["keys/interact"] = KEY_J
	for id in [625,626,627]:
		var input: int = {625:401,626:539,627:311}[id]
		var output: int = {625:Blocks.Id.WATER,626:642,627:640}[id]
		var count := 2 if id == 626 else 1
		inv.add(id)
		inv.select_item(id)
		assert(d.place(id,Cell,Vector3.FORWARD,w.player.position), "place " + str(id))
		await physics_frame
		var piece = d.pieces[key]
		cam.look_at(piece.global_transform * piece.mesh.get_aabb().get_center())
		assert(Items.item_name(input) in props.hint(live,p,true) and not inv.has(output), "hold a material")
		inv.add(input, 2 if id == 627 else 1)
		inv.select_item(input)
		if id == 627:
			inv.add(100)
			props.hint(live,p,true)
			assert(inv.has(311,2) and inv.has(100) and not inv.has(640), "one stick short")
			inv.add(100)
		var before = inv.snapshot_slots()
		var text: String = props.hint(live,p,false)
		assert("J " in text and inv.snapshot_slots() == before, text)
		WorldGen.set_block(w.rd,8,10,7,Blocks.Id.STONE)
		WorldGen.set_block(w.rd,8,9,7,Blocks.Id.STONE)
		assert(props.hint(live,p,true) == "" and inv.snapshot_slots() == before, "wall")
		for y in [9,10]: WorldGen.set_block(w.rd,8,y,7,Blocks.Id.AIR)
		w.player.touch_mode = true
		assert("Interact " in props.hint(live,p,false))
		w.player.touch_mode = false
		assert("press J " in preload("res://scripts/craft_notes_core.gd").describe(id))
		if id == 625:
			inv.add(Blocks.Id.DIRT,4096)
			var full = inv.snapshot_slots()
			props.hint(live,p,true)
			assert(inv.snapshot_slots() == full, "roll back water if bucket cannot fit")
		inv.restore_slots(before)
		live.save()
		d.stream(Vector3(200,0,0))
		await physics_frame
		live.state = JSON.parse_string(FileAccess.get_file_as_string(live.path))
		d.setup(w,live.state)
		d.stream(p)
		await physics_frame
		press(KEY_J)
		assert(inv.count_of(output) == count and not inv.has(input), str(id))
		assert(inv.load_from_disk() and inv.count_of(output) == count and not inv.has(input))
		assert(id != 625 or inv.count_of(400) == 1, "bucket returned")
		assert(not inv.has(100), "paid both sticks")
		props.hint(live,p,true)
		assert(inv.count_of(output) == count, "no duplicate on repeat")
		var paid = inv.snapshot_slots()
		inv.add(input)
		inv.select_item(input)
		inv.set_creative(true)
		props.hint(live,p,true)
		assert(inv.count_of(output) == count * 2 and inv.has(input), "Creative no cost")
		inv.set_creative(false)
		inv.restore_slots(paid)
		var shift := InputEventKey.new()
		shift.keycode = KEY_SHIFT
		shift.pressed = true
		Input.parse_input_event(shift)
		Input.flush_buffered_events()
		press(KEY_J)
		shift = shift.duplicate()
		shift.pressed = false
		Input.parse_input_event(shift)
		Input.flush_buffered_events()
		assert(not d.records.has(key) and inv.count_of(id) == 1, "Shift+J picks up")
		assert(props.hint(live,p,true) == "", "removed")
		await physics_frame
	w.free()
	print("PROP_USE_OK 625 626 627 wired")
	quit()
