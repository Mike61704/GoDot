extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var w=preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	w.setup()
	var sim=preload('res://scripts/living_world.gd').new()
	w.add_child(sim)
	sim.set_physics_process(false)
	sim.level=3
	for kind in ['goblin','orc','troll','necromancer']:
		sim.add_actor(kind,'enemy',kind,Vector3.ZERO)
	var a=sim.actors
	print('HP ',a.goblin.hp,' ',a.orc.hp,' ',a.troll.hp)
	assert(a.troll.hp>a.orc.hp and a.orc.hp>a.goblin.hp and a.troll.hp>=60)
	sim.hit(a.troll,32,true)
	assert(a.troll.hp==a.troll.max_hp-32)
	sim.add_actor('elite','enemy','troll',Vector3(1500,96,200))
	assert(a.elite.hp>a.troll.max_hp)
	sim.add_actor('warden','boss','necromancer',Vector3.ZERO)
	assert(a.warden.hp>=100 and a.warden.hp>a.necromancer.hp)
	for x in range(20,250,40):
		for z in range(20,250,40):
			sim.wilderness(Vector3(x,95,z),false)
			for k in a.keys():
				if a[k].group=='animal': sim.remove_actor(k)
	var found=false
	for foe in a.values():
		if foe.kind=='bandit' and foe.has('patrol'):
			found=true
			assert(foe.patrol!=foe.home)
	assert(found)
	sim.stats.Intelligence=35
	assert(sim.resist(true)==30 and sim.resist()==0) # 15 effective Intelligence.
	for title in ['Veteran Ghost','Warden 2 Necromancer','Witch','Sorcerer']:
		sim.hurt_until=-1
		sim.health=20
		sim.damage(10,title,Vector3.INF,true)
		assert(sim.health==13)
	print('THREAT_OK')
	w.free()
	quit()
