extends "res://tests/kiln_world.gd"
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
	preload('res://scripts/mini_map.gd').attach(w)
	var d=live.decor
	var cam=w.player.get_node('Camera3D')
	var key=str(Cell)
	for x in range(5,12):
		for z in range(4,10): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	await physics_frame
	var kiln=preload('res://scripts/kiln.gd')
	w._spawn_block_drop(Vector3i(9,9,6),Blocks.Id.IRON_ORE)
	assert(w._drops.size()==2,'mixed seam must yield raw iron and copper')
	assert(w._drops[0].item_id==307 and w._drops[1].item_id==638,'no repeatable placeable byproduct')
	w._spawn_block_drop(Vector3i(10,9,6),Blocks.Id.IRON_ORE)
	assert(w._drops.back().item_id==Blocks.Id.IRON_ORE)
	assert(Items.item_name(637)=='Bloomery' and Items.item_name(638)=='Copper Ore')
	assert(Items.icon(637) and Items.icon(638))
	inv.add(637)
	inv.select_item(637)
	assert(d.place(637,Cell,Vector3.FORWARD,w.player.position),'place furnace')
	await physics_frame
	var piece=d.pieces[key]
	cam.look_at(piece.global_transform*piece.mesh.get_aabb().get_center())
	press(Bindings.key('interact'))
	assert(w.hud._furnace!=null and w.player.inventory_open,'F opens actual panel')
	press(KEY_M)
	assert(w.hud._furnace!=null and w.player.inventory_open,'map cannot displace an open furnace')
	press(KEY_ESCAPE)
	assert(w.hud._furnace==null and not w.player.inventory_open,'Escape returns to play')
	var home=preload('res://scripts/homestead.gd')
	assert('Bloomery' in home.hint(live,key,false))
	inv.add(638,64)
	inv.add(301,16)
	assert(kiln.start(live,key,638,301,64)=='')
	live.tick_furnaces(1.0)
	assert(piece.get_meta('lit_kiln') and not d.take(key))
	w._inventory_save_if_dirty()
	inv.kilns.clear()
	assert(inv.load_from_disk())
	assert(kiln.status(live,key).count==64 and kiln.status(live,key).remaining==127)
	live.tick_furnaces(127.0)
	assert(not piece.get_meta('lit_kiln') and not d.take(key))
	assert('64' in home.hint(live,key,false))
	assert(kiln.claim(live,key)=='')
	assert(inv.load_from_disk() and inv.count_of(309)==64 and inv.kilns.is_empty())
	assert(d.take(key))
	await create_timer(1.5).timeout
	w.free()
	await process_frame
	await process_frame
	print('SEAM_OK')
	quit()
