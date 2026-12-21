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
	w.free()
	await create_timer(.25).timeout
	print('WARDEN_TRIAL_OK')
	quit()
