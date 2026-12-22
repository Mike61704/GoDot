extends SceneTree
## A plank bridge across a low river. The deck, not the riverbed, sets foot height.
const Living = preload('res://scripts/living_world.gd')
const Coach = preload('res://scripts/road_folk_coach.gd')
const Fixture = preload('res://tests/realms_test.gd').Fixture
const EYE = Vector3(64.5, 8, 65.5)
class Walker extends CharacterBody3D:
	func captured() -> bool: return false

class Bridge extends Fixture:
	func _get(property:StringName):
		if property==&"_edit_counter": return 0
		return null
	var wall := false
	var bend := false
	var post_height := 0
	var gap := false
	var stairs := false
	func deck_height(x:int) -> int:
		return 8+clampi(x-55,0,2) if stairs else 8
	func get_block_world(x:int,y:int,z:int) -> int:
		if absi(z-64)<=2 and y>=8 and y<deck_height(x): return Blocks.Id.STONE
		if bend and y==7 and absi(x-64)<=1 and z>=64 and z<=95: return Blocks.Id.PLANKS
		if gap and x==56 and z==65: return Blocks.Id.AIR
		if x==56 and z==65 and y>=8 and y<8+post_height: return Blocks.Id.LOG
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

func step(count:int,dt:=.05):
	for i in count:
		live.clock += dt
		folk.tick(live,EYE)

func traffic():
	var road := PackedVector3Array()
	for x in range(16,113): road.append(Vector3(x+.5,8,64.5))
	world.regions[Vector2i.ZERO] = {'king_roads':[road]}
	var counts := {}
	var directions := {}
	var original:int = live.gen._seed
	var repeat := []
	for pass_id in 2:
		var outcomes := []
		for s in 80:
			live.gen._seed = s
			live.clock = 0
			folk = preload('res://scripts/road_folk.gd').new()
			step(32)
			if folk.travelers.size()>1:
				check(false,'road still fills both lanes')
				return
			var role := 'quiet'
			if not folk.travelers.is_empty():
				var t:Dictionary = folk.travelers[0]
				role = t.get('role','unknown')
				directions[t.dir] = true
				outcomes.append([role,t.dir,t.node.position])
				t.node.free()
			else: outcomes.append(role)
			if pass_id==0: counts[role] = counts.get(role,0)+1
		if pass_id==0: repeat = outcomes
		else: check(outcomes==repeat,'stable schedule across reload')
	print('seeded first encounters / 80: ',counts)
	check(counts.get('carriage',0)>=4,'occasional carriages')
	check(counts.get('merchant',0)>=8,'traders')
	check(counts.get('family',0) in range(4,19),'occasional family')
	check(counts.get('quiet',0)>=8 and counts.get('knight',0) in range(2,20) and directions.size()==2,'sparse patrols both ways')
	live.gen._seed = original
	folk = live.road_folk
	live.clock = 0
	world.regions.clear()

func civilians():
	var road := PackedVector3Array()
	for x in range(16,113): road.append(Vector3(x+.5,8,64.5))
	var roads := [road]
	world.regions[Vector2i.ZERO] = {'king_roads':roads}
	for role in ['merchant','family']:
		if not folk._spawn(live,Vector2i.ZERO,roads,road,45,1,role,517):
			check(false,'spawn '+role)
			return
		var t:Dictionary = folk.travelers[0]
		var p:Vector3 = t.node.position
		live.add_actor('raider','enemy','bandit',p+Vector3.RIGHT*1.2)
		var foe:Dictionary = live.actors.raider
		step(12)
		check(not t.armed and not t.mounted and not t.node.spear and not folk.harm(live,t.node,999),'protected '+role)
		check(foe.hp==foe.max_hp and not folk.pick(live,foe,EYE+Vector3.RIGHT*12,24),'no civilian aggro '+role)
		check(t.node.position.distance_to(p)>.5 and live.actors.size()==1 and live.piles.is_empty(),'moving scenery only')
		if role=='merchant':
			check(t.person.profile.role=='merchant' and t.person.torso.has_node('Cargo'),'merchant carries goods')
			check(folk.merchants().size()==1 and folk.merchants()[0].node==t.node and t.node.position==t.person.global_position,'visible foot merchant at feet')
			t.mounted = true
			check(folk.merchants().is_empty(),'no mounted vendor without a reachable body')
			t.mounted = false
			t.hp = 0
			check(folk.merchants().is_empty(),'dead cannot trade')
			t.hp = 22
			t.node.hide()
			check(folk.merchants().is_empty(),'hidden not usable')
			t.node.show()
		else:
			var kin:Array = t.node.family
			check(kin.size()==2 and kin[0].scale.x<.72 and not kin[0].torso.has_node('Head/Beard'),'child with two adults')
			check(folk.merchants().is_empty() and not folk.harm(live,kin[0],99),'child cannot trade or take damage')
			var stride:float = kin[0].torso.get_node('LeftLeg').rotation.x
			var start:Vector3 = kin[0].global_position
			step(6)
			check(absf(stride-kin[0].torso.get_node('LeftLeg').rotation.x)>.05 and start.distance_to(kin[0].global_position)>.24,'child walks')
			for member in kin:
				var gap:float = member.global_position.distance_to(t.node.position)
				check(gap>.88 and gap<3 and member.global_position.y==8,'family stays together on bridge')
		live.remove_actor('raider')
		t.node.queue_free()
		check(folk.merchants().is_empty(),'evicted not usable')
		folk.travelers.clear()
	world.regions.clear()

func corner():
	world.bend = true
	var road := PackedVector3Array()
	for x in range(16,65): road.append(Vector3(x+.5,8,64.5))
	for z in range(65,96): road.append(Vector3(64.5,8,z+.5))
	var roads := [road]
	world.regions[Vector2i.ZERO] = {'king_roads':roads}
	for role in ['carriage','family']:
		for dir in [1,-1]:
			var from := 48-13*int(dir)
			check(folk._spawn(live,Vector2i.ZERO,roads,road,from,dir,role,516),'approach bend')
			var t:Dictionary = folk.travelers[0]
			var nearest := INF
			for i in 400:
				step(1)
				if folk.travelers.is_empty() or (t.i-48)*dir>8: break
				if role=='family':
					var child:Vector3 = t.node.family[0].global_position
					var gap := minf(child.distance_to(t.node.position),child.distance_to(t.node.family[1].global_position))
					if gap<.74 and gap<nearest: print('tight turn: ',t.node.position,child,t.node.family[1].global_position)
					nearest = minf(nearest,gap)
			print('bend ',role,' dir=',dir,' at ',t.node.position,' gap='+str(nearest) if role=='family' else '')
			check((t.i-48)*dir>8 and nearest>.74,'follow bend '+role)
			t.node.queue_free()
			folk.travelers.clear()
	world.bend = false
	world.post_height = 3
	check(folk._spawn(live,Vector2i.ZERO,roads,road,34,1,'carriage',516),'approach post')
	step(70)
	var coach_body:Node3D = folk.travelers[0].node.coach
	check(coach_body.global_position.x<54.8,'coach stops before side post reaches wheel or roof')
	world.post_height = 1
	step(60,1.0/60.0)
	var rim := coach_body.global_position.x+Coach.AXLE+Coach.RADIUS
	check(rim<=56 and folk.travelers[0].wait>0,'single raised block stops the wheel rim at '+str(rim))
	world.post_height = 0
	world.gap = true
	step(40)
	check(coach_body.global_position.x<55.22,'no wheel goes over a mined deck edge')
	world.gap = false
	step(40)
	check(coach_body.global_position.x>56,'coach resumes after post removed')
	folk.travelers[0].node.queue_free()
	folk.travelers.clear()
	world.regions.clear()

func coach_steps():
	world.stairs = true
	var road := PackedVector3Array()
	for x in range(16,113): road.append(Vector3(x+.5,world.deck_height(x),64.5))
	var roads := [road]
	world.regions[Vector2i.ZERO] = {'king_roads':roads}
	for dir in [1,-1]:
		var from := 34 if dir==1 else 46
		if not folk._spawn(live,Vector2i.ZERO,roads,road,from,dir,'carriage',516):
			check(false,'spawn on approach to consecutive steps')
			break
		var t:Dictionary = folk.travelers[0]
		step(300,1.0/60.0)
		var wagon:Vector3 = t.node.coach.global_position
		check((wagon.x-56.5)*dir>2 and wagon.y==(10 if dir==1 else 8) and t.wait==0,
			'coach clears consecutive steps at 60 Hz, horse=%s coach=%s wait=%s' % [t.node.position,wagon,t.wait])
		t.node.queue_free()
		folk.travelers.clear()
	world.stairs = false
	world.regions.clear()

func coach():
	var road := PackedVector3Array()
	for x in range(16,113): road.append(Vector3(x+.5,8,64.5))
	var roads := [road]
	world.regions[Vector2i.ZERO] = {'king_roads':roads}
	if not folk._spawn(live,Vector2i.ZERO,roads,road,34,1,'carriage',516):
		check(false,'carriage on deck')
		return
	var t:Dictionary = folk.travelers[0]
	var wagon = t.node.get('coach')
	check(t.horse!=null and wagon!=null and t.node.spear==null,'hitched horse and driver, not knight')
	if wagon==null: return
	check(wagon.wheels.size()==4 and wagon.is_ancestor_of(t.person),'driver rides bench')
	var start:Vector3 = wagon.global_position
	var hub:Vector3 = wagon.wheels[0].rotation
	step(6)
	check(start.distance_to(wagon.global_position)>.4 and hub.distance_to(wagon.wheels[0].rotation)>.45,'rolling wheels')
	check(absf(wagon.global_position.y-8)<.02 and t.node.position.distance_to(wagon.global_position)>2.5,'trailing on deck')
	check(t.node not in folk.defenders(live) and not folk.harm(live,t.node,99) and folk.merchants().is_empty(),'no coach combat or trade')
	world.wall = true
	step(180)
	check(t.node.position.x<63 and t.dir==1,'halt before horse nose hits blocked crossing; no jackknife')
	world.wall = false
	step(70)
	check(t.node.position.x>66,'resume across bridge')
	step(550)
	check(folk.travelers.is_empty(),'one-way trip and quiet interval, no immediate refill')
	world.regions.clear()

func pair(road:PackedVector3Array,spread:=9):
	# Force the two armed silhouettes onto opposing lanes to stress passing,
	# targeting and contact independent of today's ambient schedule.
	var roads := [road]
	world.regions[Vector2i.ZERO] = {'king_roads':roads}
	check(folk._spawn(live,Vector2i.ZERO,roads,road,24-spread,1,'knight','(0, 0)/0/0'.hash()),'rider')
	check(folk._spawn(live,Vector2i.ZERO,roads,road,24+spread,-1,'scout','(0, 0)/0/1'.hash()),'walker')

func bridge():
	world.regions[Vector2i.ZERO] = null
	step(2)
	check(folk.travelers.is_empty(),'placeholder region')
	var road := PackedVector3Array()
	for x in range(16,113,2): road.append(Vector3(x+.5,8,64.5))
	pair(road)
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
		if a.node.position.x>110: break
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
	pair(road,13)
	check(live.aggro==folk,'living world uses road defenders')
	world.player.position = EYE+Vector3.UP*.84
	live.next_scan = INF
	duel(50)
	if folk.travelers.size()!=2:
		check(false,'armed duo on reloaded bridge')
		return
	for i in 2:
		var t:Dictionary = folk.travelers[i]
		var key := 'wild/'+str(i)
		var at:Vector3 = t.node.position+Vector3.RIGHT*t.dir*1.19
		live.add_actor(key,'animal' if i==0 else 'enemy','wolf' if i==0 else 'bandit',at)
		var foe:Dictionary = live.actors[key]
		var hp:int = t.hp
		if i==1: foe.guard_assist = true  # Even a tagged enemy must not grant an automatic quest.
		t.look = 0.0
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
	traffic()
	if failed:
		world.free()
		quit(1)
		return
	civilians()
	corner()
	coach_steps()
	coach()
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