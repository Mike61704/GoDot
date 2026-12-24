extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var w=preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	w.setup()
	var live=preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	live.set_physics_process(false)
	var plan=preload('res://scripts/deep_vault.gd').plan(live.gen,0,0)
	var key='vault/(0, 0)/'
	for i in 2: live.state[key+str(i)]=live.vaults.answer(plan,i)
	var p=Vector3(plan.boss)+Vector3(.5,0,.5)
	w.player.position=p+Vector3.UP*.85
	live.populate(p)
	var v=live.vaults.active[Vector2i.ZERO]
	var boss=live.actors[key+'warden']
	live.vaults.tick(live,p)
	live.clock+=4
	live.vaults.tick(live,p)
	assert(v.root.has_node('WardenWarning'),'missing warning')
	var hp=live.health
	live.clock+=1.6
	live.vaults.tick(live,p+Vector3.RIGHT*4)
	assert(live.health==hp)
	live.clock+=7
	live.vaults.tick(live,p)
	live.clock+=1.6
	live.vaults.tick(live,p)
	assert(live.health<hp)
	live.hit(boss,10000,true)
	live.vaults.tick(live,p)
	assert(v.root.has_node('WayHome') and live.score.has_node('Victory'))
	# The warden's pile matures almost immediately under a melee player.
	# The balance should rise without erasing the only gold-ring instruction.
	var before:int=w._inventory.gold
	var victory:String=live.message
	assert('gold ring' in victory)
	live.collect(p)
	assert(live.piles.size()==1)
	live.piles.values()[0].get_child(0).age=1
	live.clock+=.5
	live.collect(p)
	assert(w._inventory.gold>before and live.piles.is_empty())
	if live.message!=victory or live.until<=live.clock:
		print('WARDEN_CAPTION_LOST ',victory,' -> ',live.message)
		quit(1)
		return
	assert(not live.score.get_node('Victory').stream.loop)
	assert('entrance' in live.interact(p,false))
	assert(w.player.position.distance_to(p)<1)
	live.interact(p,true)
	assert(w.player.position.distance_to(Vector3(plan.entry))<5 and w.player.velocity==Vector3.ZERO)
	assert(not live.state.has(key+'loot'))
	live.populate(p)
	assert(live.actors.has(key+'loot'))
	var deadline:=Time.get_ticks_msec()+8500
	while live.score.has_node('Victory') and Time.get_ticks_msec()<deadline: await process_frame
	assert(not live.score.has_node('Victory'))
	live.vaults.tick(live,p)
	assert(not live.score.has_node('Victory'),'repeat celebration')
	# Ordinary pickups still announce the amount after the guidance expires.
	live.clock=live.until+1
	w._inventory.coins.test=[p.x,p.y,p.z,7]
	live.collect(p)
	live.piles.test.get_child(0).age=1
	live.collect(p)
	assert(live.message=='+7 gold' and live.until>live.clock)
	w.free()
	await create_timer(.25).timeout
	print('WARDEN_TRIAL_OK')
	quit()
