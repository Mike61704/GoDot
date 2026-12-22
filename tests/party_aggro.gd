extends SceneTree
## Move the player away mid-chase, then remove the combatant during windup.
## No interpolation, fake hit callbacks, or manual pathing of the bandit.
const Sim = preload('res://scripts/living_world.gd')
const Yard = preload('res://tests/conjure_test.gd').Yard

class Spirits extends RefCounted:
	var party := []
	func defenders(): return party
	func harm(_sim,spirit,power):
		spirit.hp -= power
		return true

class Hound extends RefCounted:
	var dog:Node3D
	var hp := 20
	func defender(_sim): return dog if hp>0 else null
	func harm(_sim,power):
		hp -= power
		return true

func _initialize(): run.call_deferred()

func run():
	var w = Yard.new()
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	var live = Sim.new()
	w.add_child(live)
	live.set_physics_process(false)
	if not live.has_method('foe_turn'):
		print('FAIL: enemies pursue only the player')
		w.free()
		quit(1)
		return
	w._inventory.set_creative(false)
	live.conjure=Spirits.new()
	live.wolf_friend=Hound.new()
	var knight:=Node3D.new()
	live.add_child(knight)
	knight.position=Vector3(5,0,.5)
	var spirit:Dictionary={node=knight,kind='knight',hp=40,end=30.0}
	live.conjure.party.append(spirit)
	var p:=Vector3(.5,0,2.5)
	w.player.position=p+Vector3.UP*.84
	live.add_actor('moving','enemy','bandit',Vector3(.5,0,.5))
	var a:Dictionary=live.actors.moving
	live.clock=10
	assert(live.aggro.defenders(live)==[knight])
	spirit.end=live.clock
	assert(live.aggro.defenders(live).is_empty(),'expiry takes effect before spirit cleanup')
	spirit.end=30.0
	a.attack=0.0
	live.foe_turn(a,p,1.0/60)
	assert(a.goal==p)
	live.aggro.provoke(live,a,knight,12)
	w.wall=true
	assert(live.aggro.pick(live,a,p,24)==null,'no draw through walls')
	w.wall=false
	for i in 180:
		p.z+=.07
		w.player.position=p+Vector3.UP*.84
		live.clock+=1.0/60
		live.foe_turn(a,p,1.0/60)
		if spirit.hp<40: break
	assert(a.goal==knight.position and spirit.hp<40 and live.health==live.max_health)
	print('INTERCEPT_OK knight=',spirit.hp,' player=',live.health)
	var dog:=Node3D.new()
	live.add_child(dog)
	dog.position=a.node.position+Vector3.RIGHT
	live.wolf_friend.dog=dog
	live.aggro.provoke(live,a,dog,4)
	knight.queue_free()
	for i in 180:
		live.clock+=1.0/60
		live.foe_turn(a,p,1.0/60)
		if live.wolf_friend.hp<20: break
	assert(live.wolf_friend.hp<20 and a.goal==dog.position)
	live.wolf_friend.hp=0
	live.clock+=.05
	live.foe_turn(a,p,1.0/60)
	assert(a.goal==p and live.health==live.max_health)
	print('WOLF_RETARGET_OK')
	w.queue_free()
	await process_frame
	await process_frame
	print('PARTY_AGGRO_OK')
	quit(0)
