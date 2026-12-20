extends SceneTree
const Gear=preload('res://scripts/frontier_assets.gd')
const Arena=preload('res://tests/building_kit.gd').Arena
func _initialize(): run.call_deferred()
func run():
	var w:=Arena.new()
	root.add_child(w)
	w.add_child(w._inventory)
	var d:=preload('res://scripts/furnishings.gd').new()
	w.add_child(d)
	d.setup(w,{})
	var ids:=[730,731,732,733,734,735]
	var points:=[Vector3i(-4,0,0),Vector3i(2,0,0),Vector3i(-1,0,3),Vector3i(-2,0,3),Vector3i(1,0,3),Vector3i(3,0,3)]
	for i in ids.size():
		var id:int=ids[i]
		assert(Gear.model(id)!=null,'Missing custom structure '+str(id))
		w._inventory.add(id)
		assert(d.place(id,points[i],Vector3.FORWARD,Vector3.ONE*20),str(id))
	var cam:=Camera3D.new()
	w.add_child(cam)
	cam.position=Vector3(1,5,12)
	cam.look_at(Vector3(0,1.6,0))
	cam.fov=45
	var lamp:=DirectionalLight3D.new()
	lamp.rotation_degrees=Vector3(-43,35,0)
	w.add_child(lamp)
	var env:=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color('c4d6f5')
	env.ambient_light_energy=.55
	cam.environment=env
	await physics_frame
	await physics_frame
	var space:=w.get_world_3d().direct_space_state
	var opening:=PhysicsRayQueryParameters3D.create(Vector3(-3.5,1,4),Vector3(-3.5,1,1.4))
	assert(space.intersect_ray(opening).is_empty(),'Blocked tower entrance')
	if DisplayServer.get_name()!='headless':
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png('res://artifacts/bastion.png')
		print('CAPTURE_OK res://artifacts/bastion.png')
	for id in [734,735]:
		var item:MeshInstance3D=d.pieces[str(points[ids.find(id)])]
		if id==735:
			assert(item.mesh.get_surface_count()==2 and item.mesh.surface_get_material(1).emission_enabled,'Dark lamp glass')
		else:
			var flame=item.get_node('OpenFlames')
			assert(flame.visible and flame.mesh.surface_get_material(0).shader==preload('res://scripts/open_flames.gdshader'),'Missing animated fireplace')
		if id==734:
			var light:=item.find_children('*','OmniLight3D',true,false)[0] as OmniLight3D
			var initial:=light.light_energy
			await create_timer(.25).timeout
			assert(not is_equal_approx(initial,light.light_energy),'No fire animation')
	var walker=preload('res://scenes/player.tscn').instantiate()
	walker.external_drive=true
	w.add_child(walker)
	for dx in [-3.5,2.5]:
		walker.position=Vector3(dx,1.15,1.56)
		walker.velocity=Vector3.ZERO
		for i in 175:
			await physics_frame
			var offset:Vector3=walker.position-Vector3(dx,0,.5)
			var a:=atan2(offset.x,offset.z)+.33
			var toward:=Vector2(sin(a)*1.06-offset.x,offset.z-cos(a)*1.06)
			walker.move_and_turn(1.0/60,toward.normalized(),0,0)
			if walker.position.y>4.8: break
		print('Spiral ascent ',walker.position)
		assert(walker.position.y>4.8)
	print('BASTION_OK')
	quit()
