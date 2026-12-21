extends SceneTree
class Guest extends CharacterBody3D:
	func captured() -> bool: return false
const Vault=preload('res://scripts/deep_vault.gd')
const Sites=preload('res://scripts/realm_sites.gd')
func _initialize():
	survey.call_deferred()

func survey():
	var gen=WorldGen.new()
	var sizes={}
	var tiers={}
	var cities=[]
	var profiles:={}
	for seed_id in [1234,1337,5531,72039]:
		gen._setup(seed_id)
		var home:=Sites.plan(gen,0,0)
		if not home.is_empty():
			profiles[home.get('turrets',0)]=true
			print('home ',seed_id,' profile ',gen._hash2(seed_id+552,0,0)%4)
		for x in range(-8,9):
			for z in range(-8,9):
				var site=Sites.plan(gen,x,z)
				var plan=Vault.plan(gen,x,z)
				if site.get('city',false):
					assert(plan.is_empty())
					cities.append([seed_id,x,z,site.center])
				if plan.is_empty(): continue
				assert(plan==Vault.plan(gen,x,z))
				assert(plan.switches.size()==2 and plan.shortcuts.size()>=3)
				assert(plan.rooms.has(plan.boss-Vector3i.BACK*18))
				sizes[plan.rooms.size()]=true
				tiers[plan.tier]=true
	assert(profiles.size()>1)
	print('Counts ',sizes.keys(),' tiers ',tiers.keys(),' cities ',cities.size(),' ',cities.slice(0,3))
	assert(sizes.size()>=5 and tiers.size()==5 and not cities.is_empty())
	var w=preload("res://tests/settlement_variety.gd").RegionWorld.new()
	w._cfg_seed=72039
	var cell:=Vector2i(-1,-2)
	root.add_child(w)
	w.add_child(w._inventory)
	w.player.free()
	w.player=Guest.new()
	w.add_child(w.player)
	w.regions[cell]=WorldGen.generate_region(w._cfg_seed,cell.x,cell.y)
	var live=preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	live.set_physics_process(false)
	var center:=Vector3(-145.5,95,-431.5)
	live.populate(center)
	var royal:=str(cell)+"/city/king0"
	assert(live.actors.has(royal))
	assert(live.actors.size()>=25)
	assert(not live.vaults.active.has(cell))
	var town:=str(cell)+'/'
	assert(live.homes.has(town))
	var district=live.homes[town]
	var door=district.doors.front()
	var step:Vector3=center+door.point
	w.player.position=step+Vector3.UP*.84
	live.next_scan=10
	await physics_frame
	var eye:=step+Vector3.UP
	assert(not live.unobstructed(eye+Vector3.FORWARD,eye+Vector3.BACK))
	assert('Close' in live.interact(step,true))
	for i in 20: live._physics_process(1.0/60.0)
	await physics_frame
	assert(door.open)
	assert(live.unobstructed(eye+Vector3.FORWARD,eye+Vector3.BACK))
	live.populate(center+Vector3.RIGHT*200)
	assert(live.cities.is_empty() and not live.homes.has(town))
	w.free()
	print('EXPEDITION55_OK')
	quit()
