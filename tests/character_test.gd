extends SceneTree
const Living = preload("res://scripts/living_world.gd")
func _initialize(): run.call_deferred()
func run():
	var w = preload("res://tests/realms_test.gd").Fixture.new()
	root.add_child(w)
	w.add_child(w._inventory)
	w.add_child(w.player)
	var live = Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	if not 'level' in live:
		print('FAIL: missing character progression')
		quit(1)
		return
	w._inventory.set_creative(false)
	for i in 21:
		var key = 'foe'+str(i)
		live.add_actor(key,'enemy','goblin',Vector3.ZERO)
		var a = live.actors[key]
		live.hit(a,10,true)
		live.hit(a,10,true)
	assert(live.level==2 and live.xp==10 and live.max_health==22)
	assert(live.health==20)
	live.health = live.max_health
	live.damage(4,'Trap')
	live.damage(4,'Trap')
	assert(live.health==18)
	live.free()
	live = Living.new()
	w.add_child(live)
	assert(live.level==2 and live.xp==10 and live.health==18)
	if not live.has_method('spend_mana'):
		print('FAIL: missing mana')
		quit(1)
		return
	assert(live.spend_mana(25))
	live.recover_mana(3.0)
	assert(live.mana==75)
	live.recover_mana(1.0)
	assert(live.mana==79 and not live.spend_mana(80))
	assert(live.spend_mana(79) and live.mana==0)
	live.save()
	live.free()
	live = Living.new()
	w.add_child(live)
	assert(live.mana==0 and live.regen_delay==3)
	live.recover_mana(100)
	assert(live.mana==100)
	var cam = Camera3D.new()
	w.add_child(cam)
	cam.position = Vector3(0,1,2)
	assert(w._inventory.add(574,1)==1)
	for i in 9:
		w._inventory.select_slot(i)
		if w._inventory.selected_id()==574: break
	assert(w._inventory.selected_id()==574)
	live.add_actor('target','enemy','goblin',Vector3.ZERO)
	live.mana = 24
	assert(live.strike(cam,4,true) and live.mana==24 and live.actors.target.hp==live.actors.target.max_hp)
	live.mana = 25
	assert(live.strike(cam,4,false) and live.mana==25)
	assert(live.strike(cam,4,true) and live.mana==0 and live.actors.target.hp==live.actors.target.max_hp-live.attack_power(574))
	live.mana=25
	assert(live.strike(cam,4,true) and live.mana==0 and not live.actors.has('target'))
	assert(live.xp==20)
	w._inventory.set_creative(true)
	live.gain_xp(100)
	assert(live.xp==20)
	assert(live.has_node('Status/CharacterHUD'))
	print('CHARACTER_OK')
	w.free()
	quit()