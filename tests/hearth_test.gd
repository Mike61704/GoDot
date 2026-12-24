extends SceneTree

const Living = preload("res://scripts/living_world.gd")
const Sites = preload("res://scripts/realm_sites.gd")
const B = Blocks.Id

const Fixture = preload("res://tests/realms_test.gd").Fixture

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var w := Fixture.new()
	root.add_child(w)
	w.setup()
	var live := Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var site := Sites.plan(live.gen,0,0)
	var base := Vector3(site.center)+Vector3(.5,1,.5)
	live.populate(base)
	var village = live.homes["(0, 0)/"]
	assert(village.beds.size()==8 and village.windows.size()==30)
	# Both districts share a door array so the interaction tick can swing either.
	var ward = village.get_node('CrownWards')
	var ward_doors := 0
	for door in village.doors:
		if ward.is_ancestor_of(door.node): ward_doors+=1
	print('HEARTH total=',village.doors.size(),' ward=',ward_doors,' torches=',village.torches.size())
	assert(ward_doors==11 and village.doors.size()-ward_doors==5 and village.torches.size()==6)
	assert(Blocks.is_solid(B.GLASS) and not Blocks.is_opaque(B.GLASS))
	assert(TexturesPBR.glass_tex().get_image().get_pixel(64,64).a==0)
	var porch := base+Vector3(-6,0,-3)
	var ray := PhysicsRayQueryParameters3D.create(porch+Vector3.UP,porch+Vector3(0,1,-2))
	await physics_frame
	await physics_frame
	assert(not w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
	live.interact(porch,true)
	village.tick(.5,.4,porch)
	assert(village.doors[1].open)
	await physics_frame
	assert(w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
	live.interact(porch,true)
	village.tick(.5,.4,porch)
	assert(not village.doors[1].open)
	for hour in [.9,.36,.64,.86]:
		w._time = hour
		for frame in 2200:
			for a in live.actors.values():
				if a.group=="town": live.resident(a,.016)
			village.tick(.016,hour,Vector3.ZERO)
		for a in live.actors.values():
			if a.group!="town": continue
			print(hour," ",a.kind," ",a.routine," ",a.node.position-base," asleep=",a.sleeping)
			assert(a.sleeping==((hour>.78) if a.kind!="guard" else hour==.36))
	var cell := Vector3i(base.floor())+Vector3i(-12,0,0)
	w._inventory.add(517,2)
	assert(live.decor.place(517,cell,Vector3.FORWARD,base))
	assert(not live.decor.place(517,cell,Vector3.FORWARD,base))
	assert(w._inventory.count_of(517)==1)
	live.save()
	live.free()
	live = Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	live.populate(base)
	assert(live.decor.occupied(cell))
	assert(live.decor.take(str(cell)))
	assert(not live.decor.take(str(cell)) and w._inventory.count_of(517)==2)
	DirAccess.remove_absolute(live.path)
	DirAccess.remove_absolute(w.folder)
	print("HEARTH_OK")
	quit()
