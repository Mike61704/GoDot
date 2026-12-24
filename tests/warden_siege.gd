extends 'res://tests/combat_balance.gd'
## The boss may change opponent but cannot drag a locked shape with it.
const HERE=Vector3(128,80,128)
const KEY='vault/(0, 0)/warden'
func room(kind:String,rank:=5,distance:=3.7)->Live:
	var sim:=arena(204)
	sim.level=9
	sim.health=sim.max_health
	sim.add_actor(KEY,'boss',kind,HERE+Vector3.FORWARD*distance,rank)
	return sim

func approach(kind:String)->bool:
	var sim:=room(kind)
	var a:Dictionary=sim.actors[KEY]
	var home:Vector3=a.home
	for i in 50:
		sim._physics_process(DT)
		assert(a.node.position==home and sim.health==sim.max_health)
	var style:=''
	for i in 80:
		sim._physics_process(DT)
		if a.has('tell') and a.beat==2:
			style=a.tell.style
			a.tell._process(0)
			break
	var advanced:bool=a.node.position.distance_to(home)>.8 and a.node.position.distance_to(HERE)>1.75
	print('ORDERS_PRESS ',kind,' advanced=',a.node.position.distance_to(home),' second=',style)
	cleanup(sim)
	return advanced and style=={'dark_knight':'cleave','witch':'hollow','sorcerer':'reprisal','necromancer':'lance'}[kind]

func stale()->bool:
	var sim:=room('sorcerer')
	var a:Dictionary=sim.actors[KEY]
	sim._physics_process(DT)
	assert(a.has('tell'))
	sim.remove_actor(KEY)
	sim.add_actor(KEY,'boss','sorcerer',a.home,5)
	sim.hit(a,9999,true)
	var clean:bool=sim.xp==0 and not sim.state.has('dead/'+KEY) and sim.actors.has(KEY) and not a.has('tell')
	cleanup(sim)
	return clean

func tiers()->bool:
	var previous:=INF
	for tier in range(2,6):
		var sim:=room('dark_knight',tier)
		var a:Dictionary=sim.actors[KEY]
		sim._physics_process(DT)
		if tier==2:
			assert(not a.has('order_phase'))
			cleanup(sim)
			continue
		assert(a.order_phase==1 and a.tell.delay<previous)
		previous=a.tell.delay
		sim.player_hit(a,ceili(a.max_hp*.68),204)
		for i in 290:
			sim._physics_process(DT)
			if a.order_phase==3: break
		var ok:bool=a.order_phase==(3 if tier==5 else 2)
		print('ORDERS_TIER ',tier,' delay=',previous,' phase at 32%=',a.order_phase)
		cleanup(sim)
		if not ok: return false
	return true

func ranged()->bool:
	var sim:=room('sorcerer',5,8)
	assert(sim.conjure.join(sim) and sim.conjure.cast(sim))
	var a:Dictionary=sim.actors[KEY]
	var fired:=false
	var marked:=false
	for i in 450:
		sim._physics_process(DT)
		if not sim.spells.bolts.is_empty(): fired=true
		if a.has('tell') and a.tell.style=='brand':
			assert(not sim.spells.charges.has(KEY))
			marked=a.tell.to_global(a.tell.center).distance_to(HERE)<.03
			break
	print('ORDERS_RANGED fired=',fired,' marked=',marked,' seconds=',sim.clock)
	cleanup(sim)
	return fired and marked

func patrol_rigs():
	for kind in ['skeleton','ghost','zombie','orc','dark_knight','chimejaw','silex_mite']:
		var sim:=arena(202)
		sim.add_actor('guard','enemy',kind,HERE+Vector3.FORWARD*1.7,4)
		sim.Orders.drill(sim,'guard',4)
		var a:Dictionary=sim.actors.guard
		for i in 70: sim._physics_process(DT)
		assert(a.has('tell') and not a.tell.released)
		a.tell._process(0)
		print('ORDERS_RIG ',kind,' ',a.tell.style)
		sim.remove_actor('guard')
		cleanup(sim)

func run():
	patrol_rigs()
	var fresh:=stale()
	var correct:=tiers() and ranged()
	for kind in ['dark_knight','witch','sorcerer','necromancer']:
		if not approach(kind): correct=false
	if not fresh or not correct:
		print('ORDERS_SIEGE_FAIL stale_safe=',fresh,' advance=',correct)
		quit(1)
		return
	print('WARDEN_SIEGE_OK')
	quit()
