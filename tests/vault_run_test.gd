extends SceneTree
const Vault=preload('res://scripts/deep_vault.gd')
const Live=preload('res://scripts/living_world.gd')
func _initialize(): run.call_deferred()
func run():
	var w=preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	var gen=WorldGen.new()
	for s in range(1337,1390):
		gen._setup(s)
		if not Vault.plan(gen,0,0).is_empty():
			w._cfg_seed=s
			break
	w.setup()
	var sim=Live.new()
	w.add_child(sim)
	sim.set_physics_process(false)
	var plan=Vault.plan(sim.gen,0,0)
	assert(not plan.is_empty())
	print('Seed ',w._cfg_seed,' entry ',plan.entry)
	var key='vault/(0, 0)/'
	var center=Vector3(.5,0,.5)
	var gate=Vector3(plan.gate)+center
	var m:Vector3i=plan.marker
	var path='user://vault_edit_'+str(Time.get_ticks_usec())+'.gdr'
	WorldGen.set_block(w.regions[Vector2i.ZERO],m.x,m.y,m.z,Blocks.Id.AIR)
	assert(RegionIO.save_region(path,w.regions[Vector2i.ZERO])==OK)
	w.regions[Vector2i.ZERO]=RegionIO.load_region(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	sim.populate(gate)
	assert(sim.vaults.active.has(Vector2i.ZERO),'Edited entrance must survive disk reload')
	sim.state[key+'0']={'invalid':true}
	sim.vaults.refresh(sim,sim.vaults.active[Vector2i.ZERO])
	assert(sim.vaults.active[Vector2i.ZERO].labels[0].text=='Ash')
	sim.state.erase(key+'0')
	assert(sim.get('vaults')!=null)
	assert(not sim.actors.has(key+'warden'))
	assert(not sim.clear_body(gate,.3))
	var trap=Vector3(plan.traps[0])+center
	sim.vaults.tick(sim,trap)
	assert(sim.health==20)
	sim.clock+=.7
	sim.vaults.tick(sim,trap)
	assert(sim.health<20)
	for i in 2:
		var point=Vector3(plan.switches[i])+center
		sim.populate(point)
		for j in 3:
			if sim.state.get(key+str(i),0)==sim.vaults.answer(plan,i): break
			assert('Turn' in sim.interact(point,true))
		if i==0:
			sim.free()
			sim=Live.new()
			w.add_child(sim)
			sim.set_physics_process(false)
			assert(sim.state[key+'0']==sim.vaults.answer(plan,0))
	sim.populate(gate)
	assert(sim.clear_body(gate,.3))
	assert(sim.actors.has(key+'warden') and not sim.actors.has(key+'loot'))
	sim.hit(sim.actors[key+'warden'],10000,true)
	var chest=Vector3(plan.loot)+center
	sim.populate(chest)
	assert('reliquary' in sim.interact(chest,true))
	sim.populate(chest)
	assert(not sim.actors.has(key+'warden') and not sim.actors.has(key+'loot'))
	print('VAULT_RUN_OK')
	w.free()
	quit()
