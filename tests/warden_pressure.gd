extends 'res://tests/combat_balance.gd'
## Isolate the boss on flat ground. Real living tick, swing/strike, AI, Spirit
## Knight and Healing Light. Fixed player feet, perfect aim, no blocking.
const KEY='vault/(0, 0)/'
func measure(kind:String,weapon:int,help:bool,rank:=5,veteran:=false)->Dictionary:
	var sim:=arena(weapon)
	var cam:Camera3D=sim.world.player.get_child(0)
	cam.name='Camera3D'
	sim.level=20 if veteran else 9
	sim.stats.Strength=24 if veteran else 12
	sim.stats.Vitality=14 if veteran else 4
	sim.health=sim.max_health
	sim.state.hunger=55.0
	if weapon==663: sim.world._inventory.equipped.merge({head=660,chest=662,shield=568})
	var at:=Vector3(128,80,125)
	var v:={key=KEY,base=Vector3.ZERO,plan={boss=at,tier=rank},root=sim}
	sim.add_actor(KEY+'warden','boss',kind,at,rank)
	var a:Dictionary=sim.actors[KEY+'warden']
	var swing:=ArmSwing.new()
	swing.configure(weapon)
	swing.set_held(true)
	swing.begin_swing()
	var ally:Dictionary={}
	if help:
		assert(sim.conjure.join(sim) and sim.conjure.cast(sim))
		for i in 3: assert(sim.arcana.learn(sim,'heal'))
		ally=sim.conjure.allies.front()
	var result:={seconds=0.0,damage=0,heal=0,hits=0,won=false,remaining=0,phase=1}
	var last:int=sim.health
	for i in 1800:
		preload('res://scripts/warden_trial.gd').tick(sim,v,sim.world.player.position-Vector3.UP*.84)
		sim._physics_process(DT)
		if sim.hurt_until>sim.clock+2:
			result.damage+=last
			break
		result.damage+=last-sim.health
		if help and result.heal==0 and sim.health<=sim.max_health-14:
			var before:int=sim.health
			assert(sim.arcana.cast(sim,'heal'))
			result.heal=sim.health-before
		last=sim.health
		if a.hp<=0: break
		swing.tick(DT)
		if swing.struck:
			cam.look_at(sim.body_bounds(a).get_center())
			if sim.strike(cam,4,true): result.hits+=1
		if a.hp<=0: break
	result.seconds=snappedf(sim.clock,.01)
	result.won=a.hp<=0
	result.remaining=maxi(0,a.hp)
	result.phase=a.get('order_phase',1)
	if help:
		result.knight_damage=a.get('spirit_damage',0)
		result.knight_hurt=ally.max_hp-ally.hp
	print('ORDERS T',rank,' ',kind,' weapon=',weapon,' hp=',sim.max_health,' ally=',help,' ',result)
	cleanup(sim)
	return result

func run():
	var sword:=measure('necromancer',204,false)
	var aided:=measure('necromancer',204,true)
	var royal:=measure('necromancer',663,true)
	var knight:=measure('dark_knight',204,true)
	var jab:=measure('sorcerer',566,true)
	var early:=measure('necromancer',204,false,1)
	var third:=measure('necromancer',204,true,3)
	var fourth:=measure('necromancer',204,true,4)
	var veteran:=measure('necromancer',204,true,5,true)
	var veteran_kit:=measure('necromancer',663,true,5,true)
	await process_frame
	if aided.phase<2 and aided.won or royal.phase<2:
		print('ORDERS_MISSING: no distinct second phase')
		quit(1)
		return
	assert(not sword.won and not aided.won and not knight.won and not jab.won)
	assert(aided.heal==14 and aided.damage>=62 and aided.seconds>sword.seconds)
	assert(aided.knight_damage>0 and aided.knight_hurt>0 and royal.knight_damage>0)
	assert(royal.won and royal.damage>14 and royal.seconds>=6 and early.won)
	assert(third.phase==2 and fourth.phase==2 and third.damage<fourth.damage)
	assert(third.won and not fourth.won and fourth.remaining<aided.remaining)
	assert(not veteran.won and veteran.damage>veteran_kit.damage and veteran_kit.won)
	print('WARDEN_PRESSURE_OK')
	quit()
