extends SceneTree
const Living=preload('res://scripts/living_world.gd')
const Fixture=preload('res://tests/realms_test.gd').Fixture
class Yard extends Fixture:
	var wall:=false
	func get_block_world(x:int,y:int,_z:int) -> int:
		return Blocks.Id.STONE if y<0 or (wall and x==1 and y<3) else Blocks.Id.AIR

var sim:=Living.new()
var w:=Yard.new()
var patrol
var failed:=false
const HERE=Vector3(.5,0,.5)
func _initialize(): run.call_deferred()
func check(ok:bool,note:String):
	if not ok:
		failed=true
		print('FAIL ',note)

func step(n:int,x:float):
	var p:=HERE+Vector3.RIGHT*x
	w.player.position=p+Vector3.UP*.84
	for i in n:
		sim.clock+=.05
		patrol.tick(sim,p)

func companions():
	var friend=sim.wolf_friend
	var p:=HERE+Vector3.RIGHT*1.2
	sim.state.wolf_friend={source='den/ally',feet=[1.5,0,.5],post=[1.5,0,.5],order='Stay'}
	friend.tick(sim,p)
	for kind in ['wolf','bear','coyote','alligator']:
		sim.health=20
		sim.hurt_until=0
		sim.add_actor('chaser','animal',kind,HERE)
		var a:Dictionary=sim.actors.chaser
		step(5,1.2)
		check(a.quarry=='@player' and a.has('bite'),kind+' pursuing player')
		sim.state.wolf_friend.order='Guard'
		var hp:int=friend.profile(sim).hp
		step(4,1.2)
		check(a.quarry.begins_with('@ally') and friend.profile(sim).hp==hp and sim.health==20,kind+' new windup on intercept')
		step(14,1.2)
		check(friend.profile(sim).hp==hp-patrol.BREEDS[kind].power and sim.health==20,kind+' one real hit on defender only')
		a.attack=sim.clock
		step(5,1.2)
		check(a.has('bite'),kind+' next bite started')
		friend.wolf.node.hide()
		step(3,1.2)
		check(not a.quarry.begins_with('@ally') and sim.health==20,kind+' no transfer of windup after loss')
		step(22,1.2)
		check(a.quarry=='@player' and sim.health<20,kind+' resumes player attack')
		sim.remove_actor('chaser')
		sim.state.wolf_friend.order='Stay'
		sim.clock+=4
		friend.wolf.node.show()
	sim.conjure.join(sim)
	sim.health=20
	sim.add_actor('ambush','animal','wolf',HERE)
	var ambush:Dictionary=sim.actors.ambush
	step(4,1.2)
	check(sim.conjure.cast(sim),'summon during pursuit')
	var spirit:Dictionary=sim.conjure.ally
	spirit.node.position=HERE+Vector3.RIGHT
	var before:int=spirit.hp
	step(15,1.2)
	check(ambush.quarry.begins_with('@ally') and spirit.hp==before-3 and sim.health==20,'wild wolf bites spirit instead')
	sim.state.wolf_friend.order='Guard'
	for i in 20:
		step(1,1.2)
		friend.tick(sim,p)
	check(ambush.hp<ambush.max_hp,'bonded wolf defends party against predator')
	sim.conjure.dismiss()
	friend.wolf.node.hide()
	step(1,1.2)
	check(ambush.quarry=='@player','release dismissed and hidden defenders')
	sim.remove_actor('ambush')

func targeting():
	var friend=sim.wolf_friend
	sim.state.conjuration.erase('cooldown')
	sim.mana=100
	check(sim.conjure.cast(sim),'summon for predator scouting')
	var spirit:Dictionary=sim.conjure.ally
	spirit.node.position=HERE+Vector3.FORWARD*4
	var target:='@ally:'+str(spirit.node.get_instance_id())
	w.wall=true
	sim.add_actor('scout','animal','wolf',HERE)
	step(1,2.5)
	check(sim.actors.scout.quarry==target,'nearer player behind wall cannot mask visible spirit')
	sim.remove_actor('scout')
	w.wall=false
	friend.wolf.node.show()
	friend.wolf.node.position=HERE+Vector3.UP*3
	sim.add_actor('scout','animal','wolf',HERE)
	step(1,6)
	check(sim.actors.scout.quarry==target,'defender above predator sight limit cannot mask visible spirit')
	sim.remove_actor('scout')
	friend.wolf.node.hide()
	spirit.node.position=HERE+Vector3.RIGHT
	sim.add_actor('biter','animal','wolf',HERE)
	var biter:Dictionary=sim.actors.biter
	step(8,1.2)
	check(biter.quarry==target and biter.has('bite') and sim.clock+.05-biter.bite>=patrol.BREEDS.wolf.wind,'bite due next tick')
	var attack:float=biter.attack
	spirit.end=sim.clock+.05
	# Predators act before the expired summon is removed by Conjure.tick.
	step(1,1.2)
	check(biter.quarry=='@player' and biter.get('bite')==sim.clock,'expiry starts fresh player windup')
	check(biter.attack==attack and not biter.has('impact') and biter.node.get_meta('snap')==0,'expiry costs no cooldown or impact')
	sim.conjure.tick(sim,HERE+Vector3.RIGHT*1.2)
	check(sim.conjure.ally.is_empty(),'normal tick removes expired spirit')

func run():
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	w.add_child(sim)
	sim.set_physics_process(false)
	patrol=sim.predators
	for kind in ['wolf','bear','coyote','alligator']:
		sim.add_actor(kind,'animal',kind,HERE)
		var a:Dictionary=sim.actors[kind]
		sim.health=20
		sim.hurt_until=0
		step(5,1.2)
		check(sim.health==20 and a.node.get_meta('snarl',0)>0,kind+' telegraph')
		w.wall=true
		step(15,1.2)
		check(sim.health==20,kind+' cover cancels')
		w.wall=false
		step(23,1.2)
		check(sim.health<20,kind+' bite')
		print(kind,' player hp=',sim.health)
		w._inventory.set_creative(true)
		var hp:=sim.health
		step(50,1.2)
		check(sim.health==hp and not a.get('quarry','')== '@player',kind+' creative')
		w._inventory.set_creative(false)
		sim.remove_actor(kind)
	for group in ['town','citizen','enemy']:
		sim.add_actor('wolf','animal','wolf',HERE)
		var wolf:Dictionary=sim.actors.wolf
		sim.add_actor(group,group,'orc' if group=='enemy' else 'merchant',HERE+Vector3.RIGHT*1.2)
		var target:Dictionary=sim.actors[group]
		step(25,19)
		print(group,' hp=',target.hp,' wolf=',wolf.hp)
		check(target.hp<target.max_hp and wolf.hp<wolf.max_hp,'reciprocal '+group)
		step(150,19)
		if group!='enemy': check(target.hp>0 and sim.alarms.is_empty(),'civilian protected')
		for key in sim.actors.keys(): sim.remove_actor(key)
	sim.add_actor('alarm','animal','coyote',HERE)
	sim.add_actor('angry','town','guard',HERE+Vector3.LEFT)
	sim.actors.angry.village='yard'
	sim.alarms.yard=sim.clock+30
	step(15,.8)
	check(sim.actors.alarm.hp==sim.actors.alarm.max_hp and sim.alarms.yard>sim.clock,'cannot distract angry guard')
	sim.alarms.clear()
	sim.remove_actor('alarm')
	sim.remove_actor('angry')
	sim.add_actor('invader' ,'animal','wolf',HERE)
	var invader:Dictionary=sim.actors.invader
	sim.add_actor('watch','town','guard',HERE+Vector3.LEFT*4)
	step(60,1.25)
	print('after 3 seconds: ',invader.hp,' watch ',sim.actors.watch.node.position)
	step(20,1.25)
	check(invader.hp<=0 and sim.alarms.is_empty(),'guard intervenes')
	sim.remove_actor('watch')
	sim.add_actor('bear','animal','bear',HERE)
	for kind in ['horse','dog','wolf']:
		sim.add_actor(kind,'animal',kind,HERE+Vector3.RIGHT)
	sim.add_actor('quest','boss','dragon',HERE+Vector3.LEFT)
	sim.add_actor('briar/test','enemy','witch',HERE+Vector3.FORWARD)
	step(100,18)
	for a in sim.actors.values(): check(a.hp==a.max_hp,'protected '+a.kind)
	check(sim.xp==0 and sim.piles.is_empty(),'no free rewards')
	for key in sim.actors.keys(): sim.remove_actor(key)
	sim.add_actor('lunge','animal','wolf',HERE)
	var camera:=Camera3D.new()
	w.add_child(camera)
	camera.position=HERE+Vector3(2.7,1.45,0)
	camera.look_at(HERE+Vector3.UP*.8)
	w.wall=true
	check(not sim.strike(camera,4,true),'wall blocks player strike')
	w.wall=false
	step(5,1.2)
	var wolf:Dictionary=sim.actors.lunge
	sim.hurt_until=0
	sim.health=20
	check(sim.strike(camera,4,true) and wolf.hp<wolf.max_hp,'strike visible wolf')
	step(4,1.2)
	check(sim.health==20 and not wolf.has('bite'),'player strike interrupts first bite')
	var health:=sim.health
	sim.player_hit(wolf,wolf.hp)
	step(20,1.2)
	check(sim.health==health and not sim.actors.has('lunge') and sim.xp==1,'player interrupts with killing blow')
	var reloaded:=Living.new()
	w.add_child(reloaded)
	reloaded.set_physics_process(false)
	reloaded.add_actor('lunge','animal','wolf',HERE)
	check(not reloaded.actors.has('lunge'),'daily death survives reload')
	companions()
	targeting()
	w.free()
	if not failed: print('PREDATORS_OK')
	quit(int(failed))