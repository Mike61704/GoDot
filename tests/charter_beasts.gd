extends 'res://tests/writ_field.gd'
## Exercise the contract spawn seam on resident terrain, not a model showroom.
const Foes=preload('res://scripts/writ_foes.gd')
const S=preload('res://scripts/writ_sites.gd')
const Audio=preload('res://scripts/play_audio.gd')
var here:Vector3
var q:Dictionary

func roster():
	for tier in 4:
		for slot in 3:
			var expected:String=[['',''],['',''],['wicker_wisp',''],['bell_revenant','wicker_wisp']][tier][slot] if slot<2 else ''
			assert(Foes.species(tier,slot)==expected)
	return true

func lane() -> Vector3:
	for x in [11,10,12,9,13,8,14,7,15]:
		for z in range(10,23):
			var at:Vector3=base+Vector3(x,0,z)
			if S.free_space(live,at) and S.free_space(live,at+Vector3.BACK*7) and live.Tactics.clear(live,at,at+Vector3.BACK*7): return at
	return Vector3.INF

func setup_field():
	root.size=Vector2i(1280,720)
	await boot()
	live.set_physics_process(false)
	here=lane()
	print('CHARTER_LANE ',here,' base=',base,' actors=',live.actors.size())
	assert(here.is_finite())
	w._inventory.select_slot(4)
	await approach(here,5.0)
	w.player.set_physics_process(false)
	q={id='royal/fires',kind='fires',field='signal',town=TOWN,stage=2,slain=[false,false],
		origin=S.pack(king),target=S.pack(here),route=[S.pack(board),S.pack(here)],code=[1,-1,1,-1],beat=4}
	live.writs.active(live)[q.id]=q
	return true

func spawn(tier:int,slot:=0,kind:='dark_knight') -> Dictionary:
	if tier>=0: q.tier=tier
	else: q.erase('tier')
	Foes.spawn(live,q,here,kind,slot)
	return live.actors[Foes.key(q.id,slot)]

var cues:={}
var sources:={}

func record(n:Node):
	if n is AudioStreamPlayer3D and n.stream:
		var cue:String=n.stream.resource_path.get_file()
		sources[cue]=n
		cues[cue]=cues.get(cue,0)+1

func step(a:Dictionary,dt:float):
	live.clock+=dt
	if live.clock>=a.stagger_until:
		live.foe_turn(a,w.player.position-Vector3.UP*.84,1.0/60)
	live.hud.refresh(live)

func reset_probe():
	# Simulated time jumps; retire previous one-shots before testing the next
	# attack so the real-time field sound cap never hides a missing cue.
	for player in get_nodes_in_group('field_sound'):
		preload('res://scripts/writ_audio.gd').retire(player)
	sources.clear()
	Audio.deadlines.clear()
	cues.clear()
	live.hurt_until=0
	live.health=live.max_health

func windup(a:Dictionary):
	reset_probe()
	step(a,maxf(.01,a.attack-live.clock+.001))
	assert(a.has('tell') and not a.tell.released)
	assert(live.health==live.max_health and live.body_bounds(a).size.z<3)
	return true

func cast(a:Dictionary):
	assert(windup(a))
	assert(not a.heavy and a.tell.delay>=.95 and a.tell.style=='briar')
	assert('Leave ring' in live.hud.tell_text and not cues.has('magic.cast_start.ogg'))
	assert(cues.get('wisp0.ogg')==1 and sources['wisp0.ogg'].bus=='Effects')
	var mark:Vector3=a.tell.to_global(a.tell.center)
	assert(mark.distance_to(w.player.position-Vector3.UP*.84)<.05)
	step(a,a.tell.delay*.65)
	assert(live.health==live.max_health and live.hud.tell_meter>100)
	a.tell._process(0)
	assert(a.node.body.get_node('Flame').scale.x>1.4)
	assert(a.tell.multimesh.instance_count>64,'Briars need a trail from the glowing cage to the locked mark')
	await capture('beast_cast')
	w.player.position.x+=1.9
	step(a,.05)
	assert('Clear' in live.hud.tell_text and a.tell.to_global(a.tell.center)==mark)
	step(a,a.tell.delay*.37)
	assert(a.tell.released and live.health==live.max_health)
	assert(cues.get('magic.grove.ogg')==1)
	assert(sources['magic.grove.ogg'].global_position.is_equal_approx(mark))
	assert(sources['magic.grove.ogg'].bus=='Effects')
	var cam:Camera3D=w.player.get_node('Camera3D')
	var view:=cam.transform
	cam.look_at(mark+Vector3.UP*.55)
	await capture('beast_briars')
	cam.transform=view
	step(a,1.3)
	assert(not a.has('tell'))
	w.player.position.x-=1.9
	assert(windup(a))
	step(a,a.tell.delay+.01)
	var hp:int=live.health
	assert(hp<live.max_health and a.attack-live.clock>1.4)
	live.hurt_until=0
	step(a,.18)
	assert(live.health==hp and cues.get('magic.grove.ogg')==1)
	print('CHARTER_BRIAR hp=',hp,' ',cues)
	step(a,1.3)
	assert(windup(a))
	live.player_hit(a,1,205)
	assert(not a.has('tell') and cues.get('magic.cancel.ogg')==1)
	assert(not cues.has('magic.grove.ogg'))
	assert(a.node.body.get_node('Flame').scale==Vector3.ONE)
	assert(windup(a))
	live.player_hit(a,1,205)
	assert(a.has('tell') and not cues.has('magic.cancel.ogg'))
	step(a,a.tell.delay+.01)
	assert(cues.get('magic.grove.ogg')==1 and live.health<live.max_health)
	print('CHARTER_BRACE interrupt, reset, retry')
	return true

func heavy() -> Dictionary:
	await process_frame
	var a:=spawn(3)
	live.hud.refresh(live)
	await capture('beast_bell')
	print('CHARTER_HEAVY ',a.kind,' hp=',a.hp,' power=',a.power)
	assert(a.kind=='bell_revenant' and a.heavy and a.hp==a.max_hp and a.hp>=80)
	assert(a.node.body.has_node('RightArm/Bell') and a.node.body.has_node('LeftLeg'))
	assert(a.power>=5 and a.recovery>=1.65 and a.pursuit>2)
	var hand:Node3D=a.node.body.get_node('RightArm/Bell')
	var foot:Node3D=a.node.body.get_node('LeftLeg')
	var rest:=foot.rotation.x
	a.node.set_meta('gait',Vector2(1.2,1))
	a.node.pose(.6)
	assert(absf(foot.rotation.x-rest)>.2 and hand.global_position.y>here.y)
	a.node.set_meta('gait',Vector2.ZERO)
	return a

func toll(a:Dictionary):
	w.player.position=here+Vector3(0,.84,3.25)
	w.player.get_node('Camera3D').look_at(here+Vector3.UP*1.25)
	var head:Node3D=a.node.body.get_node('RightArm/Bell')
	assert(windup(a))
	assert(a.tell.multimesh.instance_count>64,'Need particles spreading from the bell')
	assert(a.tell.delay>=1.18 and a.tell.style=='knell')
	assert('Back out' in live.hud.tell_text and not cues.has('combat.warning.ogg'))
	assert(cues.get('revenant0.ogg')==1 and sources['revenant0.ogg'].bus=='Effects')
	var origin:Transform3D=a.tell.global_transform
	var low:=head.global_position.y
	step(a,a.tell.delay*.72)
	a.node.pose(.4)
	a.tell._process(0)
	assert(head.global_position.y>low+.93 and live.health==live.max_health)
	await capture('beast_lift')
	live.player_hit(a,1,204)
	assert(a.has('tell') and a.tell.global_transform==origin)
	w.player.position.z+=1.15
	step(a,a.tell.delay*.28+.02)
	assert(a.tell.released and live.health==live.max_health and live.hud.tell_open)
	assert(cues.get('village.bell.ogg')==1)
	var chime:AudioStreamPlayer3D=sources['village.bell.ogg']
	assert(chime.bus=='Effects' and is_equal_approx(chime.pitch_scale,.68))
	assert(chime.global_position.is_equal_approx(origin.origin+Vector3.UP*.3))
	assert(Audio.deadlines.has('combat.knell') and not Audio.deadlines.has('village.bell'))
	a.tell._process(0)
	assert(head.global_position.y<low+.12)
	step(a,.12)
	await capture('beast_strike')
	var hp:int=a.hp
	w.player.position.z-=1.15
	w._inventory.select_slot(4)
	var cam:Camera3D=w.player.get_node('Camera3D')
	cam.look_at(live.body_bounds(a).get_center())
	var cut:int=live.attack_power(w._inventory.active_item())
	for i in 2:
		assert(live.strike(cam,4,true))
		step(a,.36)
	assert(a.punished and hp-a.hp==cut*3)
	step(a,.6)
	assert(not a.has('tell'))
	print('CHARTER_OPENING ',hp,' -> ',a.hp,' ',cues)
	step(a,a.special_ready-live.clock+.01)
	assert(a.has('tell') and 'Back out' in live.hud.tell_text)
	step(a,a.tell.delay+.01)
	var after:int=live.health
	live.hurt_until=0
	step(a,.21)
	assert(after==live.health and after<=live.max_health-6 and not live.hud.tell_open)
	print('CHARTER_KNELL hp=',after,' of ',live.max_health)
	return true

func cover(tier:int):
	w.player.position=here+Vector3(0,.84,3.2)
	var a:=spawn(tier)
	assert(windup(a))
	var wall:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(2,3,.25)
	shape.shape=box
	wall.add_child(shape)
	live.add_child(wall)
	wall.position=here+Vector3(0,1.5,1.5)
	await physics_frame
	assert(not live.Tactics.clear(live,here,w.player.position-Vector3.UP*.84))
	step(a,a.tell.delay+.02)
	assert(a.tell.released and live.health==live.max_health)
	step(a,1.3)
	step(a,5.0)
	assert(not a.has('tell') and live.health==live.max_health)
	wall.queue_free()
	Foes.clear(live,q.id)
	await physics_frame
	print('CHARTER_COVER ',a.kind)
	return true

func defense():
	var a:=spawn(3)
	w.player.position=here+Vector3(0,.84,2.9)
	w._inventory.equipped.shield=568
	live.guarding=true
	live.stamina=live.max_stamina
	assert(windup(a))
	step(a,a.tell.delay+.01)
	assert(live.blocked and live.health==live.max_health and live.stamina==live.max_stamina-18)
	live.guarding=false
	w._inventory.equipped.erase('shield')
	step(a,.7)
	w.player.position.z=here.z+1.5
	step(a,a.attack-live.clock+.01)
	assert(a.aim=='player' and a.node.has_meta('swing_start'))
	step(a,.32)
	a.node._process(.01)
	assert(a.node.body.get_node('RightArm').rotation.x< -1.3 and live.health==live.max_health)
	step(a,.13)
	assert(live.health==live.max_health-a.power and cues.get('dark_knight.attack.ogg')==1)
	print('CHARTER_BLOCK shield=18 melee=',a.power)
	Foes.clear(live,q.id)
	return true

func party_hits():
	w.player.position=here+Vector3(0,.84,5)
	assert(live.conjure.join(live) and live.conjure.cast(live))
	var spirit:Dictionary=live.conjure.defenders()[0]
	for tier in [2,3]:
		var a:=spawn(tier)
		spirit.node.position=here+Vector3.BACK*2
		live.aggro.provoke(live,a,spirit.node,2)
		var before:int=spirit.hp
		assert(windup(a))
		assert(a.opponent==spirit.node.get_instance_id())
		if tier==3: w.player.position.z-=2
		step(a,a.tell.delay+.02)
		assert(before-spirit.hp==a.power+2)
		assert((live.health==live.max_health)==(tier==2))
		print('CHARTER_ALLY ',a.kind,' spirit=',before,' -> ',spirit.hp,' player=',live.health)
		Foes.clear(live,q.id)
	live.conjure.dismiss()
	return true

func hard_pair():
	w.player.position=here+Vector3(0,.84,3.15)
	for first in 2:
		var wisp:=spawn(2)
		Foes.spawn(live,q,here+Vector3.BACK*6,'dark_knight',1)
		var knight:Dictionary=live.actors[Foes.key(q.id,1)]
		var actors:=[wisp,knight]
		assert(windup(actors[first]))
		step(actors[1-first],.01)
		assert(not actors[1-first].has('tell'),'Hard pair has overlapping warnings')
		step(actors[first],actors[first].tell.delay)
		step(actors[1-first],.01)
		assert(not actors[1-first].has('tell'),'Hard pair ignored opening')
		Foes.clear(live,q.id)
	print('CHARTER_MIXED_OK')
	return true

func pair():
	w.player.position=here+Vector3(0,.84,3.15)
	var bell:=spawn(3)
	Foes.spawn(live,q,here+Vector3.BACK*6,'giant_spider',1)
	var wisp:Dictionary=live.actors[Foes.key(q.id,1)]
	assert(wisp.kind=='wicker_wisp' and wisp.max_hp>35)
	assert(windup(bell))
	step(wisp,.01)
	print('CHARTER_PAIR ',live.hud.tell_text,' simultaneous=',wisp.has('tell'))
	assert(not wisp.has('tell') and 'Back out' in live.hud.tell_text)
	live.player_hit(wisp,1,205)
	step(bell,.02)
	assert('Back out' in live.hud.tell_text,'Tagging the other monster hid the incoming knell')
	var warning=bell.tell
	Foes.clear(live,q.id)
	assert(warning.is_queued_for_deletion() and not warning.visible)
	assert(q.slain==[false,false] and not cues.has('village.bell.ogg'))
	var next:=spawn(3)
	live.player_hit(bell,999)
	assert(next.hp==next.max_hp and not next.has('guard_assist'))
	Foes.clear(live,q.id)
	print('CHARTER_UNLOAD_OK')
	return true

func profiles():
	for kind in live.Foes.CONTRACT_KINDS:
		var colors:={}
		for i in 12:
			var a=live.Foes.create(kind,83,i)
			var b=live.Foes.create(kind,83,i)
			assert(a.profile==b.profile)
			colors[str(a.profile.colors)]=true
			var parts:int=a.find_children('*','MeshInstance3D',true,false).size()
			if i==0: print('CHARTER_RIG ',kind,' meshes=',parts)
			a.free()
			b.free()
			assert(parts<=20,'Batch the static voxels of each animated joint')
		assert(colors.size()>=5)
	return true

func run():
	assert(roster())
	assert(await setup_field())
	assert(profiles())
	set_meta('audio_probe',true)
	live.field.child_entered_tree.connect(record)
	for tier in [-1,0,1,2,3]:
		for slot in 2:
			var a:=spawn(tier,slot,'bandit')
			assert(a.kind=='bandit' and a.on_watch)
			Foes.clear(live,q.id)
			if Foes.species(tier,slot)!='': continue
			a=spawn(tier,slot,'giant_spider')
			assert(a.kind=='giant_spider')
			Foes.clear(live,q.id)
	await process_frame
	var wisp:=spawn(2)
	await capture('beast_wisp')
	print('CHARTER_SPAWN ',wisp.kind,' ',wisp.hp)
	if wisp.kind!='wicker_wisp':
		await stop_world()
		quit(1)
		return
	assert(wisp.no_reward and wisp.quest and wisp.hp==wisp.max_hp)
	assert(wisp.node.body.has_node('Head') and wisp.node.body.has_node('Wing1'))
	assert(await cast(wisp))
	Foes.clear(live,q.id)
	assert(q.slain==[false,false])
	var revenant:Dictionary=await heavy()
	assert(await toll(revenant))
	Foes.clear(live,q.id)
	assert(await cover(2))
	assert(await cover(3))
	assert(defense())
	assert(party_hits())
	assert(pair())
	assert(hard_pair())
	remove_meta('audio_probe')
	await create_timer(.5).timeout
	await stop_world()
	print('CHARTER_BEASTS_OK')
	quit()
