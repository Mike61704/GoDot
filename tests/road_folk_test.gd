extends SceneTree
## A plank bridge across a low river. The deck, not the riverbed, sets foot height.
const Living = preload('res://scripts/living_world.gd')
const Fixture = preload('res://tests/realms_test.gd').Fixture
const EYE = Vector3(64.5, 8, 65.5)
class Walker extends CharacterBody3D:
	func captured() -> bool: return false

class Bridge extends Fixture:
	var wall := false
	func get_block_world(x:int,y:int,z:int) -> int:
		if wall and x == 64 and y < 12: return Blocks.Id.STONE
		if y == 7 and absi(z-64) <= 2 and x >= 16 and x <= 112: return Blocks.Id.PLANKS
		return Blocks.Id.WATER if y < 6 else Blocks.Id.AIR

var world := Bridge.new()
var live := Living.new()
var folk
var failed := false

func _initialize(): run.call_deferred()

func check(ok:bool,note:String):
	if not ok:
		failed = true
		print('FAIL ',note)

func step(count:int):
	for i in count:
		live.clock += .05
		folk.tick(live,EYE)

func bridge():
	world.regions[Vector2i.ZERO] = null
	step(2)
	check(folk.travelers.is_empty(),'placeholder region')
	var road := PackedVector3Array()
	for x in range(16,113,2): road.append(Vector3(x+.5,8,64.5))
	world.regions[Vector2i.ZERO] = {'king_roads':[road]}
	set_meta('audio_probe',true)
	step(75)
	remove_meta('audio_probe')
	check(has_sound('hoof.ogg') and has_sound('steps.timber.ogg'),'positional bridge sounds')
	check(folk.travelers.size()==2,'rider and walker on a long bridge')
	if folk.travelers.size()!=2: return
	var a:Dictionary = folk.travelers[0]
	var b:Dictionary = folk.travelers[1]
	var start_a:Vector3 = a.node.position
	var start_b:Vector3 = b.node.position
	check(a.mounted != b.mounted and start_a.distance_to(start_b)>6,'no crowding')
	var rider:Dictionary = a if a.mounted else b
	var walker:Dictionary = b if a.mounted else a
	var hoof:Node3D = rider.horse.get_node('Body/FrontLeft')
	var shin:Node3D = walker.person.torso.get_node('LeftLeg')
	var before := Vector2(hoof.rotation.z,shin.rotation.x)
	step(4)
	check(absf(hoof.rotation.z-before.x)>.01 and absf(shin.rotation.x-before.y)>.01,'both stride')
	check(rider.person.torso.get_node('LeftLeg').rotation.x < -.5,'seated')
	step(16)
	var da:float = a.node.position.x-start_a.x
	var db:float = b.node.position.x-start_b.x
	check(da*db < -1,'opposite directions')
	check(live.actors.is_empty(),'not an interactable horse, merchant or enemy')
	print('bridge motion ',da,' / ',db)
	var closest := INF
	for i in 500:
		step(1)
		closest = minf(closest,a.node.position.distance_to(b.node.position))
		for t in [a,b]:
			var q:Vector3 = t.node.position
			check(q.y==8 and absf(q.z-64.5)<1.6,'stays on bridge')
	check(closest>1.0,'pass without overlap')
	world.regions.clear()
	step(1)
	check(folk.travelers.is_empty() and a.node.is_queued_for_deletion(),'eviction cleanup')

func has_sound(file:String) -> bool:
	for player in get_nodes_in_group('field_sound'):
		if player is AudioStreamPlayer3D and player.stream.resource_path.ends_with(file) and player.bus=='Effects': return true
	return false

func duel(n:int):
	for i in n: live._physics_process(.05)

func combat():
	var road := PackedVector3Array()
	for x in range(16,113,2): road.append(Vector3(x+.5,8,64.5))
	world.regions[Vector2i.ZERO] = {'king_roads':[road]}
	check(live.aggro==folk,'living world uses road defenders')
	world.player.position = EYE+Vector3.UP*.84
	live.next_scan = INF
	duel(50)
	if folk.travelers.size()!=2:
		check(false,'traffic returns on reload')
		return
	for i in 2:
		var t:Dictionary = folk.travelers[i]
		var key := 'wild/'+str(i)
		var at:Vector3 = t.node.position+Vector3.RIGHT*t.dir*1.19
		live.add_actor(key,'animal' if i==0 else 'enemy','wolf' if i==0 else 'bandit',at)
		var foe:Dictionary = live.actors[key]
		var hp:int = t.hp
		if i==1: foe.guard_assist = true  # Even a tagged enemy must not grant an automatic quest.
		duel(3)
		check(foe.hp==foe.max_hp and t.has('aim'),'windup before contact '+key)
		if i==0: set_meta('audio_probe',true)
		duel(18)
		if i==0:
			remove_meta('audio_probe')
			check(has_sound('combat.blade.ogg') and has_sound('combat.flesh.ogg'),'positional combat sounds')
		print(key,' foe=',foe.hp,'/',foe.max_hp,' traveler=',t.get('hp',0),'/',hp)
		check(foe.hp<foe.max_hp and t.get('hp',0)<hp,'reciprocal hits '+key)
		duel(120)
		check(foe.hp<=0 and not live.actors.has(key),'kill and free '+key)
		if live.actors.has(key): live.remove_actor(key)
		check(absf(t.person.torso.rotation.x)<.2,'recovers posture')
	check(live.xp==0 and live.piles.is_empty() and live.alarms.is_empty() and world._inventory.gold==0,'no free rewards')
	check(world._inventory.rewards.is_empty() and live.state.get('steeds',{}).is_empty(),'no quest or horse records')

func combat_boundary():
	if folk.travelers.size()!=2: return
	var t:Dictionary = folk.travelers[0]
	var at := Vector3(64.5,8,63.74)
	folk.travelers[1].node.position = at-Vector3.RIGHT*20
	for kind in ['wolf','bandit']:
		t.node.position = at-Vector3.RIGHT*1.19
		t.node.rotation.y = PI/2
		t.i = 24
		t.dir = 1
		t.look = 0.0
		t.attack = 0.0
		var hp:int = t.hp
		live.add_actor(kind,'animal' if kind=='wolf' else 'enemy',kind,at)
		var foe:Dictionary = live.actors[kind]
		duel(3)
		check(t.has('aim') and foe.hp==foe.max_hp,'active duel '+kind)
		# Only the foe crosses the simulation boundary during windup.
		world.player.position = at-Vector3.RIGHT*60.25+Vector3.UP*.84
		duel(6)
		check(foe.hp==foe.max_hp and t.hp==hp,'no hits against suspended foe '+kind)
		check(t.target=='' and not t.has('aim') and not t.node.has_meta('swing_start'),'cancel distant swing '+kind)
		world.player.position = at-Vector3.RIGHT*60+Vector3.UP*.84
		# Allow time to turn back after resuming travel.
		for i in 14:
			duel(1)
			if t.has('aim'): break
		check(foe.hp==foe.max_hp and t.has('aim'),'fresh windup at 60 blocks '+kind)
		duel(18)
		check(foe.hp<foe.max_hp and t.hp<hp,'reciprocal hits resume '+kind)
		live.remove_actor(kind)
		world.player.position = EYE+Vector3.UP*.84

func safety():
	if folk.travelers.size()!=2: return
	var t:Dictionary = folk.travelers[0]
	var p := Vector3(63.7,8,63.74)
	t.node.position = p
	t.node.rotation.y = PI/2
	t.i = 24
	t.dir = 1
	t.look = 0.0
	t.attack = 0.0
	# An edit after windup must block the spear and the counter, not just pursuit.
	live.add_actor('interrupted','enemy','orc',p+Vector3.RIGHT*1.4)
	var foe:Dictionary = live.actors.interrupted
	step(2)
	check(t.has('aim'),'winding up')
	live.remove_actor('interrupted')
	live.add_actor('interrupted','enemy','orc',p+Vector3.RIGHT*1.4)
	foe = live.actors.interrupted
	step(4)
	check(foe.hp==foe.max_hp,'replacement cannot inherit a spear windup')
	world.wall = true
	step(20)
	check(not t.has('aim') and foe.hp==foe.max_hp and t.node.position.x<64,'cover cancels and blocks travel')
	live.remove_actor('interrupted')
	world.wall = false
	for key in ['vault/test','briar/test','quest','no_reward','friendly','boss','horse','tamed','guard']:
		var group:String = {'horse':'animal','guard':'town','boss':'boss','tamed':'animal'}.get(key,'enemy')
		var kind:String = {'horse':'horse','guard':'guard','boss':'dragon','tamed':'wolf'}.get(key,'bandit')
		live.add_actor(key,group,kind,p+Vector3.RIGHT*1.1)
		var a:Dictionary = live.actors[key]
		if key in ['quest','no_reward','friendly','tamed']: a[key] = true
		check(live.aggro.pick(live,a,EYE+Vector3.RIGHT*14,24)==null,'not drawn by '+key)
	step(35)
	for a in live.actors.values():
		check(a.hp==a.max_hp,'protected '+a.key)
		live.remove_actor(a.key)
	check(folk.harm(live,t.node,100),'traveler can fall')
	check(not folk.harm(live,t.node,100) and t.node not in folk.defenders(live),'no second kill')
	step(50)
	check(folk.travelers.size()==1 and live.xp==0 and live.piles.is_empty(),'no farm or immediate respawn')

func run():
	root.add_child(world)
	world.player.free()
	world.player = Walker.new()
	world.add_child(world.player)
	world.add_child(world._inventory)
	world.add_child(live)
	live.set_physics_process(false)
	folk = live.road_folk
	bridge()
	combat()
	combat_boundary()
	safety()
	for node in get_nodes_in_group('field_sound'):
		node.stop()
		node.queue_free()
	for i in 8: await process_frame
	world.free()
	if not failed: print('ROAD_FOLK_OK')
	quit(int(failed))