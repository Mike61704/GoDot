extends SceneTree

const S = preload('res://scripts/skill_paths.gd')
const Living = preload('res://scripts/living_world.gd')

func _initialize(): run.call_deferred()

func spawn(folder:String):
	var host = preload('res://tests/realms_test.gd').Fixture.new()
	host.folder = folder
	root.add_child(host)
	host.add_child(host._inventory)
	host.add_child(host.player)
	host._inventory.set_creative(false)
	var live = Living.new()
	host.add_child(live)
	live.set_physics_process(false)
	return live

func run():
	var folder := 'user://talents_'+str(Time.get_ticks_usec())
	var live = spawn(folder)
	var skills = load('res://scripts/skill_paths.gd')
	if not skills.has_method('buy'):
		print('FAIL: cannot spend earned skill points')
		quit(1)
		return
	assert(skills.available(live) == 0)
	for i in 2: live.gain_xp(live.threshold)
	assert(skills.available(live) == 2 and not skills.buy(live,'double_jump'))
	live.gain_xp(live.threshold)
	assert(skills.select(live,4,'Mage') and live.allocate('Strength'))
	assert(skills.buy(live,'double_jump') and skills.available(live) == 0)
	assert(live.points() == 8 and not skills.buy(live,'stride'))
	live.world.free()
	live = spawn(folder)
	assert(skills.rank(live,'double_jump') == 1 and skills.available(live) == 0)
	assert(skills.choice(live,4) == 'Mage' and live.points() == 8)
	live.level = 12
	assert(not skills.buy(live,'double_jump') and not skills.buy(live,'unknown'))
	live.world._inventory.set_creative(true)
	assert(not skills.buy(live,'stride'))
	live.world._inventory.set_creative(false)
	if not skills.has_method('mining_rate'):
		print('FAIL: pickaxe ranks have no effect')
		quit(1)
		return
	for n in 3:
		assert(skills.buy(live,'efficiency'))
		assert(is_equal_approx(skills.mining_rate(live,101,Blocks.Id.STONE),1+.15*(n+1)))
	assert(not skills.buy(live,'efficiency') and skills.buy(live,'fieldwork'))
	assert(skills.mining_rate(live,106,Blocks.Id.LOG) == 1.3)
	assert(skills.mining_rate(live,111,Blocks.Id.DIRT) == 1.3)
	assert(skills.mining_rate(live,106,Blocks.Id.STONE) == 1.0)
	assert(skills.mining_rate(live,0,Blocks.Id.STONE) == 1.0)
	live.state.talents = {'double_jump':1,'efficiency':2.5,'fieldwork':'yes','stride':99}
	assert(skills.available(live) == 8)
	live.level = 3
	assert(skills.rank(live,'double_jump') == 0)
	live.world.free()
	print('TALENTS_OK')
	quit()
