extends SceneTree

const Live = preload('res://scripts/living_world.gd')
const Fixture = preload('res://tests/settlement_variety.gd').RegionWorld

class Guest extends CharacterBody3D:
	var touch_mode := false
	func camera() -> Camera3D: return get_node('Camera3D')
	func captured() -> bool: return true

func _initialize():
	run.call_deferred()

func run():
	var w := Fixture.new()
	root.add_child(w)
	w.player.free()
	w.player = Guest.new()
	var cam := Camera3D.new()
	cam.name = 'Camera3D'
	w.player.add_child(cam)
	cam.position.y = .72
	w.setup()
	var live = Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	var base := Vector3(Live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	var p := base+Vector3(24,0,10.6)
	w.player.position = p+Vector3.UP*.85
	live.populate(p)
	print('Castle ',base,' homes ',live.homes.keys())
	await physics_frame
	if not live.get('castle_stable'):
		print('FAIL: no stable at the royal keep')
		w.free()
		quit(1)
		return
	live.castle_stable.tick(live,p)
	await physics_frame
	# The NE tower's west doorway would be landlocked by a five-wide stall.
	var from := base+Vector3(28,.8,10)
	var ray := PhysicsRayQueryParameters3D.create(from,base+Vector3(28,.8,5))
	assert(w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
	var inv := w._inventory
	inv.gold = 100
	print(live.interact(p,false))
	cam.look_at(base+Vector3(25,1,9.41))
	assert('Saddle' in live.interact(p,false))
	cam.rotation = Vector3.ZERO
	var key := InputEventKey.new()
	key.keycode = KEY_F
	key.pressed = true
	live._unhandled_key_input(key)
	live.interact(p,true)
	assert(inv.gold==60 and live.state.steeds.size()==1 and not live.state.steeds.values()[0].saddle)
	live.clock += 1
	live.interact(p,true)
	assert(inv.gold==60 and live.state.steeds.size()==1)
	for i in range(1,4):
		var point := p+Vector3.RIGHT*i
		w.player.position = point+Vector3.UP*.85
		w.player.touch_mode = i>1
		live.clock += 1
		var prompt: String = live.interact(point,false)
		print(prompt)
		assert(prompt.begins_with('Interact' if i>1 else 'F'))
		var previous := inv.gold
		live.interact(point,true)
		live.interact(point,true)
		assert(inv.count_of(639+i)==1 and inv.gold==previous-[0,12,6,2][i])
		if i<3:
			live.clock += 1
			live.interact(point,true)
			assert(inv.count_of(639+i)==1)
	assert(inv.gold==40)
	var saved := inv.save_data()
	inv.load_data(saved)
	assert(inv.gold==40 and inv.count_of(640)==1 and inv.count_of(641)==1 and inv.count_of(642)==1)
	var feed := p+Vector3.RIGHT*3
	live.clock += 1
	inv.gold = 1
	live.interact(feed,true)
	assert(inv.gold==1 and inv.count_of(642)==1)
	live.clock += 1
	inv.gold = 2
	inv.remove(642)
	inv.add(1,inv.TOTAL_SLOTS*64)
	live.interact(feed,true)
	assert(inv.gold==2 and inv.count_of(642)==0)
	var rd: Dictionary = w.regions[Vector2i.ZERO]
	var c := Vector3i(live.castle_stable.stall.global_position.floor())
	WorldGen.set_block(rd,c.x,c.y,c.z,Blocks.Id.STONE)
	live.clock += 1
	live.castle_stable.tick(live,p)
	assert(not live.castle_stable.stall and w.get_block_world(c.x,c.y,c.z)==Blocks.Id.STONE)
	await process_frame
	WorldGen.set_block(rd,c.x,c.y,c.z,Blocks.Id.AIR)
	live.clock += 1
	live.castle_stable.tick(live,p)
	assert(live.castle_stable.stall)
	live.populate(base+Vector3.LEFT*130)
	await process_frame
	assert(not is_instance_valid(live.castle_stable.stall))
	print('CASTLE_STABLE_TRADE_OK')
	live.free()
	var restored = Live.new()
	w.add_child(restored)
	restored.set_physics_process(false)
	assert(restored.state.steeds.size()==1)
	print('Saved steed ',restored.state.steeds)
	restored.horse_ride.tick(restored,p)
	if not restored.actors.has(restored.state.steeds.keys()[0]):
		push_error('Purchased horse did not respawn at the castle after reload')
		w.free()
		quit(1)
		return
	print('CASTLE_STABLE_OK')
	w.free()
	quit()