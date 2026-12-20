extends SceneTree
const Gear=preload('res://scripts/frontier_assets.gd')
const Decor=preload('res://scripts/furnishings.gd')
class Arena extends Node3D:
	var _inventory:=PlayerInventory.new()
	func get_block_world(_x:int,y:int,_z:int): return Blocks.Id.STONE if y<0 else Blocks.Id.AIR
func _initialize(): run.call_deferred()
func run():
	var w:=Arena.new()
	root.add_child(w)
	w.add_child(w._inventory)
	var d:=Decor.new()
	w.add_child(d)
	var state:={}
	d.setup(w,state)
	var ids:=[508,509,510,511,598,599,600]
	var player:=Vector3.ONE*12
	for i in ids.size():
		var cell:=Vector3i(i,0,0)
		var id:int=ids[i]
		w._inventory.add(id,2)
		assert(d.place(id,cell,Vector3.FORWARD,player),Items.item_name(id))
		assert(not d.place(id,cell,Vector3.FORWARD,player))
		assert(w._inventory.count_of(id)==1)
	assert(not d.place(508,Vector3i(0,2,4),Vector3.LEFT,player))
	assert(not d.place(508,Vector3i(12,0,12),Vector3.LEFT,Vector3(12.5,0,12.5)))
	var restored=JSON.parse_string(JSON.stringify(state))
	d.free()
	d=Decor.new()
	w.add_child(d)
	d.setup(w,restored)
	d.stream(Vector3.ZERO)
	await physics_frame
	await physics_frame
	for x in [0.5,1.5,2.5,3.5]:
		for z in [.25,.75]:
			var ray:=PhysicsRayQueryParameters3D.create(Vector3(x,2,z),Vector3(x,-1,z))
			var result:=w.get_world_3d().direct_space_state.intersect_ray(ray)
			assert(not result.is_empty())
			assert(absf(result.position.y-(1.0 if x<2 and z<.5 else .5))<.02)
	preload('res://scripts/village_homes.gd').collider(w,Vector3(1,-.5,1),Vector3(6,1,6))
	var walker=preload('res://scenes/player.tscn').instantiate()
	walker.external_drive=true
	w.add_child(walker)
	for x in [.5,1.5]:
		walker.position=Vector3(x,.86,2)
		walker.velocity=Vector3.ZERO
		for i in 55:
			await physics_frame
			walker.move_and_turn(1.0/60,Vector2.UP*-1,0,0)
			if walker.position.z<.4: break
		print('Stair ascent ',walker.position)
		assert(walker.position.z<.4 and walker.position.y>1.75)
	walker.free()
	assert(is_equal_approx(float(d.records[str(Vector3i(4,0,0))][4]),PI*.5),'Roof must rise away from builder')
	if DisplayServer.get_name()!='headless':
		var camera:=Camera3D.new()
		w.add_child(camera)
		camera.position=Vector3(4.4,3,5.5)
		camera.look_at(Vector3(3.5,.45,.5))
		var sun:=DirectionalLight3D.new()
		w.add_child(sun)
		sun.rotation_degrees=Vector3(-52,30,0)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment('VC_KIT') if OS.has_environment('VC_KIT') else 'res://artifacts/kit_review.png')
		if not OS.has_environment('VC_KIT'): print('CAPTURE_OK res://artifacts/kit_review.png')
	for i in ids.size():
		var key:=str(Vector3i(i,0,0))
		assert(d.take(key) and not d.take(key))
		assert(w._inventory.count_of(ids[i])==2)
	print('BUILDING_KIT_OK')
	quit()
