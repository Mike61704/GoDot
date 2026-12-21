extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var w=preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	w.setup()
	var live=preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	live.set_physics_process(false)
	var cell:=Vector2i.ZERO
	var rd=w.regions[cell]
	var path='user://bridge'+str(Time.get_ticks_usec())+'.gdr'
	for version in [2,1]:
		assert(rd.get('vault_version',1)==version,'wrong generation')
		assert(RegionIO.save_region(path,rd)==OK)
		w.regions[cell]=RegionIO.load_region(path)
		assert(w.regions[cell].vault_version==version)
		live.vaults.scan(live,Vector3(37,78,115))
		var v=live.vaults.active[cell]
		if version==1:
			assert(not v.has('bridge'))
			break
		var edge=v.plan.shortcuts[2]
		var cache=Vector3((edge[0]+edge[1])/2)+v.base+Vector3((edge[1]-edge[0]).sign())*3+Vector3.UP
		var prefix=v.key+'cache2/'
		live.populate(cache)
		assert(live.actors.has(prefix+'warden') and not live.actors.has(prefix+'loot'))
		live.hit(live.actors[prefix+'warden'],10000,true)
		live.populate(cache)
		assert('reliquary' in live.interact(cache,true))
		live.populate(cache)
		assert(not live.actors.has(prefix+'loot'))
		var b=v.bridge
		var p:Vector3=b.origin-b.dir*1.5
		assert(live.vaults.hint(live,p,false).contains('drawbridge'))
		assert(not b.collider.disabled and b.deck.rotation.x < -1.5)
		await physics_frame
		var eye=p+Vector3.UP
		var wall=w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye,eye+b.dir*3))
		assert(not wall.is_empty(),"upright bridge was intangible")
		live.vaults.hint(live,p,true)
		for i in 90: await physics_frame
		assert(not b.collider.disabled and is_zero_approx(b.deck.rotation.x))
		var center:Vector3=b.origin+b.dir
		var hit=w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center+Vector3.UP,center-Vector3.UP))
		assert(absf(hit.position.y-center.y)<.01)
		live.vaults.scan(live,Vector3.ONE*600)
		live.vaults.scan(live,p)
		assert(not live.vaults.active[cell].bridge.collider.disabled)
		var lip:=Vector3i((b.origin-b.dir*.5).floor())+Vector3i.DOWN
		WorldGen.set_block(w.regions[cell],lip.x,lip.y,lip.z,Blocks.Id.AIR)
		assert(RegionIO.save_region(path,w.regions[cell])==OK)
		w.regions.clear()
		live.vaults.scan(live,p)
		w.regions[cell]=RegionIO.load_region(path)
		live.vaults.scan(live,p)
		assert(not live.vaults.active[cell].has('bridge') and not live.vaults.active[cell].root.has_node('Crossing0'))
		w.regions.clear()
		live.vaults.scan(live,p)
		rd.erase('vault_version')
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	await create_timer(.3).timeout
	print('VAULT_BRIDGE_OK')
	quit()
