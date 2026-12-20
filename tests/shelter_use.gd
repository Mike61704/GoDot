extends SceneTree
const Homes=preload('res://scripts/village_homes.gd')
const Cell=Vector3i(8,9,6)
var w=preload('res://tests/dismantle_test.gd').Bench.new()
func _initialize():run.call_deferred()
func press(code=Bindings.key('interact')):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		root.push_input(e,true)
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
	for x in range(6,11):
		for z in range(4,10): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	Homes.collider(w,Vector3(8.5,8.5,7),Vector3(5,1,6))
	for x in [7,9]:
		Homes.collider(w,Vector3(x+.5,10,6.5),Vector3(1,2,1))
		for y in [9,10]:WorldGen.set_block(w.rd,x,y,6,Blocks.Id.PLANKS)
	Homes.collider(w,Vector3(8.5,11.5,6.5),Vector3(3,1,1))
	await physics_frame
	for id in [507,500,501]:
		inv.add(id)
		inv.select_item(id)

		assert(d.place(id,Cell,Vector3.FORWARD,w.player.position),'place')
		await physics_frame
		var obj=d.pieces[key]
		cam.look_at(obj.global_transform*obj.mesh.get_aabb().get_center())
		assert(not live.interact(w.player.position,false).is_empty())
		if id==507:
			inv.add(6,3)
			inv.select_item(6)
			var store=preload('res://scripts/chest_store.gd')
			var slot=inv.selected_index()
			press()
			assert(w.player.inventory_open and inv.count_of(6)==3,'open without deposit')
			assert(store.transfer(live,key,false,slot,true,0))
			assert(inv.count_of(6)==0 and not d.take(key),'deposit and protect')
			assert(store.transfer(live,key,true,0,false,slot))
			press(KEY_ESCAPE)
			assert(not w.player.inventory_open and inv.count_of(6)==3,'withdraw')
		else:
			var foe=Node3D.new()
			w.add_child(foe)
			foe.position=Vector3(8.5,9,6.35)
			live.actors['blocker']={'node':foe,'group':'foe'}
			press()
			await create_timer(.5).timeout
			assert(d.records[key].size()>5 and d.records[key][5],'opening in frame')
			# Sweep the actual player capsule past the open leaf, then
			# check that the player in the doorway prevents closure.

			assert(not w.player.test_move(w.player.global_transform,Vector3(0,0,-4)), 'open passage')
			w.player.position.z=6.5
			cam.look_at(obj.global_transform*obj.mesh.get_aabb().get_center())
			press()
			assert(d.records[key][5] and 'blocked' in live.message,'occupied doorway')
			w.player.position=Vector3(8.5,9.85,9)
			cam.look_at(obj.global_transform*obj.mesh.get_aabb().get_center())
			press()
			await create_timer(.5).timeout
			assert(not d.records[key][5],'close')
			live.actors.erase('blocker')
			foe.free()
		assert(d.take(key))
		await physics_frame
	inv.add(507)
	inv.select_item(507)
	assert(d.place(507,Cell,Vector3.FORWARD,w.player.position))
	await physics_frame
	cam.look_at(d.pieces[key].global_transform*d.pieces[key].mesh.get_aabb().get_center())
	inv.storage[key]=[{'id':6,'count':2}]
	press()
	await process_frame
	var panel=w.hud._station
	var cell=panel.card.get_node('Chest0')
	var mouse=InputEventMouseButton.new()
	mouse.button_index=MOUSE_BUTTON_LEFT
	mouse.position=cell.get_global_transform_with_canvas()*(cell.size/2)
	mouse.pressed=true
	root.push_input(mouse,true)
	assert(not panel.source.is_empty())
	live.origin=Vector3(60,10,60)
	live.damage(999,'Zombie')
	assert(w.player.position==live.origin)
	assert(not w.player.inventory_open and w.hud._station==null,'defeat cancels drag')
	assert(not preload('res://scripts/chest_store.gd').transfer(live,key,true,0,false,-1),'no remote withdrawal')
	assert(inv.storage[key][0].count==2)
	for path in [live.path,inv.save_path_override,w._seed_save_dir(),w._save_base]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	print('SHELTER_USE_OK')
	quit()