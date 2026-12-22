extends SceneTree

const Live = preload('res://scripts/living_world.gd')
const KEY = 'vault/(0, 0)/'
const CENTER = Vector3(.5,0,.5)

func _initialize(): run.call_deferred()

func mount(w):
	var sim = Live.new()
	w.add_child(sim)
	sim.set_physics_process(false)
	return sim

func solve(sim, plan):
	for i in 2:
		var point = Vector3(plan.switches[i])+CENTER
		sim.populate(point)
		for j in 3:
			if sim.state.get(KEY+str(i),0)==sim.vaults.answer(plan,i): break
			assert('Turn' in sim.interact(point,true))

func run():
	var w = preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	w.setup()
	var sim = mount(w)
	sim.populate(Vector3.ZERO)
	var plan = sim.vaults.plans[Vector2i.ZERO]
	var boss = Vector3(plan.boss)+CENTER
	var outside = Vector3(plan.entry)+CENTER+Vector3.FORWARD*3
	var chest = Vector3(plan.loot)+CENTER
	solve(sim,plan)
	for invalid in [0, '1', -1, 1.5, null]:
		sim.state['dead/'+KEY+'warden'] = invalid
		sim.state[KEY+'hour'] = .9
		sim.save()
		sim.free()
		sim = mount(w)
		sim.populate(boss)
		sim.vaults.tick(sim,boss)
		assert(not sim.vaults.active[Vector2i.ZERO].cleared, 'Invalid death cleared the vault: '+str(invalid))
		assert(sim.actors.has(KEY+'warden') and not sim.actors.has(KEY+'loot'))
		assert(not sim.state.has(KEY+'hour'))
	assert(not sim.state.has('dead/'+KEY+'warden'))
	var other = 'vault/(1, 0)/'
	sim.state[other+'loot'] = true
	sim.state['dead/'+other+'warden'] = 1
	sim.state['dead/'+KEY+'guard1'] = w._day
	sim.state[KEY+'bridge'] = true
	sim.state[KEY+'cache2/loot'] = true
	sim.state['dead/'+KEY+'cache2/warden'] = 1
	w._inventory.rewards['crypt_bounty/'+other+'warden'] = true
	sim.hit(sim.actors[KEY+'warden'],10000,true)
	sim.vaults.tick(sim,boss)
	sim.populate(chest)
	assert('reliquary' in sim.interact(chest,true))
	sim.populate(chest)
	assert(not sim.actors.has(KEY+'loot'))
	sim.free()
	sim = mount(w)
	w._day += 7
	w._time = .39
	sim.populate(outside)
	assert(sim.state.has('dead/'+KEY+'warden'))
	sim.populate(Vector3(plan.spawns[1])+CENTER)
	assert(not sim.actors.has(KEY+'guard1'), 'Defeated guard returned before reopening')
	var guard = KEY+'guard0'
	var spawn_point = Vector3(plan.spawns[0])+CENTER
	sim.populate(spawn_point)
	assert(sim.actors.has(guard))
	sim.hit(sim.actors[guard],10000,true)
	assert(sim.state.has('dead/'+guard))
	var inventory = w._inventory.save_data().duplicate(true)
	inventory.rewards.erase('crypt_bounty/'+KEY+'warden')
	w._time = .41
	sim.populate(boss)
	assert(sim.state.has('dead/'+KEY+'warden'))
	sim.populate(outside)
	if sim.state.has('dead/'+KEY+'warden'):
		push_error('Vault still cleared after seven days and exit')
		w.free()
		quit(1)
		return
	assert(sim.vaults.active[Vector2i.ZERO].has('door'))
	assert(not sim.state.has(KEY+'loot'))
	assert(not sim.state.has(KEY+'bridge'))
	assert(not sim.state.has(KEY+'cache2/loot'))
	assert(not sim.state.has('dead/'+KEY+'cache2/warden'))
	assert(not sim.state.has('dead/'+guard))
	assert(sim.state[other+'loot'] and sim.state.has('dead/'+other+'warden'))
	assert(w._inventory.save_data() == inventory)
	sim.populate(spawn_point)
	assert(sim.actors[guard].hp == sim.actors[guard].max_hp)
	assert(not w._inventory.rewards.has('crypt_bounty/'+KEY+'warden'))
	sim.free()
	sim = mount(w)
	solve(sim,plan)
	sim.populate(boss)
	assert(sim.actors.has(KEY+'warden'))
	sim.hit(sim.actors[KEY+'warden'],10000,true)
	assert(w._inventory.rewards.has('crypt_bounty/'+KEY+'warden'))
	sim.populate(chest)
	assert('reliquary' in sim.interact(chest,true))
	sim.populate(chest)
	assert(not sim.actors.has(KEY+'loot'))
	# Legacy saves carry only the death day. Reopen from that day even after streaming out.
	sim.state.erase(KEY+'hour')
	sim.save()
	sim.free()
	sim = mount(w)
	w._day += 7
	w._time = 0
	sim.populate(outside)
	assert(not sim.state.has('dead/'+KEY+'warden'))
	assert(sim.state[other+'loot'])
	print('VAULT_CYCLE_OK ',OS.get_user_data_dir())
	w.free()
	quit()
