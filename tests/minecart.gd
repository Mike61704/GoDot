extends "res://tests/kiln_world.gd"
const Store = preload("res://scripts/chest_store.gd")
const Cart = preload("res://scripts/minecart.gd")
const ID := 639

func run():
	var recipes := Recipes.hand_recipes().filter(func(r): return int(r.output.id) == ID)
	if recipes.size() != 1 or Items.item_name(ID) != "Minecart":
		print("Missing hand recipe or item 639")
		w.free()
		quit(1)
		return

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
	preload('res://scripts/mini_map.gd').attach(w)
	var d=live.decor
	var cam=w.player.get_node('Camera3D')
	var key=str(Cell)
	for x in range(5,12):
		for z in range(4,10): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	await physics_frame
	inv.set_creative(false)
	inv.add(Blocks.Id.PLANKS,4)
	inv.add(302,2)
	assert(Crafting.craft(inv,recipes[0]) == "REFUSED_INPUT" and inv.count_of(302)==2)
	inv.add(302)
	assert(Crafting.craft(inv,recipes[0]) == "CRAFTED")
	assert(not inv.has(302) and not inv.has(Blocks.Id.PLANKS) and inv.count_of(ID)==1)
	assert(Items.icon(ID) != null)
	inv.select_item(ID)
	WorldGen.set_block(w.rd,8,8,6,Blocks.Id.AIR)
	assert(not d.place(ID,Cell,Vector3.FORWARD,w.player.position) and inv.has(ID))
	WorldGen.set_block(w.rd,8,8,6,Blocks.Id.STONE)
	d.turns=1
	assert(d.preview(ID,Cell,Vector3.FORWARD,w.player.position))
	assert(d.place(ID,Cell,Vector3.FORWARD,w.player.position) and not inv.has(ID))
	assert(d.pieces[key].mesh==Cart.mesh() and d.pieces[key].transform==d.ghost.transform)
	await physics_frame
	cam.look_at(Vector3(Cell)+Vector3(.5,.38,.5))
	assert(d.target(cam)==key)
	inv.add(302,7)
	press(Bindings.key("interact"))
	assert(w.hud._station and w.player.inventory_open)
	assert(w.hud._station.card.find_children("*","Label",true,false).any(func(l): return l.text=="Minecart"))
	press(KEY_ESCAPE)
	var slot := inv.snapshot_slots().find_custom(func(s): return s.get("id")==302)
	assert(Store.transfer(live,key,false,slot,true,11) and not inv.has(302))
	assert(not d.take(key))
	await create_timer(.7).timeout
	live.free()
	inv.storage.clear()
	assert(inv.load_from_disk())
	live=preload("res://scripts/living_world.gd").new()
	w._living=live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	d=live.decor
	d.stream(w.player.position)
	assert(d.pieces[key].mesh==Cart.mesh() and not d.take(key))
	assert(Store.slots(live,key)[11]=={"id":302,"count":7})
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click,true)
		if down:
			for frame in 160: w._m9_tick(1.0/60)
	assert(live.message.contains("Empty storage") and d.records.has(key) and w.breaks==0)
	cam.position.y+=6
	assert(not Store.transfer(live,key,true,11,false,-1))
	cam.position.y-=6
	assert(Store.transfer(live,key,true,11,false,-1) and inv.count_of(302)==7)
	var filler := inv.add(Blocks.Id.DIRT,10000)
	assert(not d.take(key) and d.records.has(key))
	inv.remove(Blocks.Id.DIRT,filler)
	assert(d.take(key) and inv.count_of(ID)==1 and not d.take(key))
	live.save()
	assert(inv.load_from_disk() and inv.count_of(ID)==1 and inv.storage.is_empty())
	assert(JSON.parse_string(FileAccess.get_file_as_string(live.path)).furniture.is_empty())
	await create_timer(.7).timeout
	for path in [live.path,inv.save_path_override,w._seed_save_dir(),w._save_base]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	print("MINECART_SURVIVAL_OK")
	quit()
