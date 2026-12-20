extends SceneTree
const Homes=preload('res://scripts/village_homes.gd')
const Cell=Vector3i(8,9,6)
var w=preload('res://tests/dismantle_test.gd').Bench.new()
func _initialize():run.call_deferred()
func press():
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=Bindings.key('interact')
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
			press()
			assert(inv.count_of(6)==0 and not d.take(key),'deposit and protect')
			press()
			assert(inv.count_of(6)==3,'withdraw')
		else:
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
		assert(d.take(key))
		await physics_frame
	for path in [live.path,inv.save_path_override,w._seed_save_dir(),w._save_base]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	print('SHELTER_USE_OK')
	quit()
