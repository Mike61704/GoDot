extends SceneTree
## The actual bonded wolf and a new member's first Knight, not target dummies.
const Yard=preload('res://tests/conjure_test.gd').Yard
const Sim=preload('res://scripts/living_world.gd')
const DT=1.0/60
func _initialize(): run.call_deferred()

func run():
	for wolf in [false,true]:
		var w=Yard.new()
		root.add_child(w)
		w.add_child(w.player)
		w.add_child(w._inventory)
		var live=Sim.new()
		w._living=live
		w.add_child(live)
		live.set_physics_process(false)
		w._inventory.set_creative(false)
		var p:=Vector3(.5,0,.5)
		w.player.position=p+Vector3.UP*.84
		live.clock=10
		if wolf:
			live.state.wolf_friend={source='den/test',feet=[2.5,0,.5],order='Follow'}
			live.wolf_friend.tick(live,p)
		else:
			live.mana=100
			assert(live.conjure.join(live) and live.conjure.cast(live))
		var party:Array=live.aggro.defenders(live)
		assert(party.size()==1)
		var ally:Node3D=party[0]
		var hp:int=live.wolf_friend.profile(live).hp if wolf else live.conjure.defenders()[0].hp
		var direction:=p.direction_to(ally.position)
		live.add_actor('chaser','enemy','bandit',p+direction*6.0)
		var foe:Dictionary=live.actors.chaser
		foe.hp=80
		foe.max_hp=80
		foe.attack=0.0
		var first:=-1
		var struck:=false
		for i in 180:
			if i<55: p-=direction*.055
			w.player.position=p+Vector3.UP*.84
			live.clock+=DT
			live.wolf_friend.tick(live,p)
			live.conjure.tick(live,p)
			if foe.hp<80 and first<0: first=i
			if foe.hp<=0: break
			live.foe_turn(foe,p,DT)
			var remaining:int=live.wolf_friend.profile(live).hp if wolf else live.conjure.defenders()[0].hp
			if remaining<hp: struck=true
		print('WOLF' if wolf else 'KNIGHT',' first hit frame=',first,' enemy HP=',foe.hp,' retaliated=',struck,' player HP=',live.health)
		assert(first>=0 and first<100 and struck and live.health==live.max_health)
		# Two untrained bites (4 each) or three knight swings (9 each).
		assert(foe.hp<=72 if wolf else foe.hp<=53)
		if live.actors.has('chaser'): live.actors.erase('chaser')
		var origin:=ally.position
		var distance:=0.0
		for i in 300:
			live.clock+=DT
			live.wolf_friend.tick(live,p)
			live.conjure.tick(live,p)
			if i==80: origin=ally.position
			if i>80: distance=maxf(distance,origin.distance_to(ally.position))
		print('patrol travel=',distance)
		for i in 170:
			p.z+=.07
			w.player.position=p+Vector3.UP*.84
			live.clock+=DT
			live.wolf_friend.tick(live,p)
			live.conjure.tick(live,p)
		print('following gap=',ally.position.distance_to(p))
		assert(ally.position.distance_to(p)<3.5)
		assert(distance>.6,'companions should roam after combat')
		w.queue_free()
		await process_frame
		await process_frame
	print('PARTY_FIELD_OK')
	quit(0)
