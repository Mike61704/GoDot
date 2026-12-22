extends SceneTree

const Living = preload('res://scripts/living_world.gd')

const FEET := Vector3(.5,0,.5)
class Hero extends CharacterBody3D:
	var touch_mode := false
	var inventory_open := false
	var view_yaw := 0.0
	var view_pitch := 0.0
	func captured(): return not inventory_open
	func release_capture(): pass
	func resume_capture(): pass

# Freeze only the opponent's choice of victim for the 5.13 pursuit comparison.
# Otherwise provoked foes stop moving to fight the Knight after the first hit.
class HeroChase extends 'res://scripts/party_aggro.gd':
	func pick(_live,_foe:Dictionary,_player:Vector3,_radius:float) -> Node3D: return null

class Yard extends WorldRoot:
	var sealed := false
	var wall := false
	func _ready():
		set_physics_process(false)
		set_process(false)
		streaming=false
		_save_base='user://conjure_test_%s'%Time.get_ticks_usec()
		player=Hero.new()
		_inventory=PlayerInventory.new()
		_inventory.save_path_override=_seed_save_dir().path_join('player_save.json')
	func get_block_world(x:int,y:int,_z:int) -> int:
		return Blocks.Id.STONE if sealed or y < 0 or (wall and x == 3 and y < 4) else Blocks.Id.AIR

var world := Yard.new()
var live := Living.new()
var guild
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, note:String):
	if not ok:
		print('FAIL ',note)
		failures += 1

func advance(seconds:float):
	for i in roundi(seconds*60):
		live.clock += 1.0/60
		guild.tick(live,world.player.position-Vector3.UP*.84)

func run():
	root.add_child(world)
	world.add_child(world.player)
	world.add_child(world._inventory)
	world._living=live
	world.add_child(live)
	live.set_physics_process(false)
	world.player.position = FEET+Vector3.UP*.84
	guild = live.conjure
	check(not guild.profile(live).joined and not guild.cast(live),'nonmember refusal')
	check(guild.join(live) and not guild.join(live),'join once')
	var p:Dictionary = guild.profile(live)
	check(p.level==1 and p.selected=='Spirit Knight' and p.unlocked==[p.selected],'initial bond')
	check(not guild.choose(live,'Ghost Monster'),'locked selection')
	live.mana=p.mana_cost-1
	check(not guild.cast(live) and live.mana==p.mana_cost-1,'mana boundary')
	live.mana=p.mana_cost
	live.add_actor('foe','enemy','bandit',FEET+Vector3.RIGHT*6)
	var foe:Dictionary=live.actors.foe
	check(guild.cast(live) and live.mana==0 and guild.profile(live).cooldown>0,'single debit')
	live.mana=100
	check(not guild.cast(live) and live.mana==100,'no stacking')
	world.wall=true
	advance(2)
	check(foe.hp==foe.max_hp and guild.profile(live).xp==0,'wall blocks damage and training')
	world.wall=false
	advance(6)
	print('Spirit Knight vs bandit HP ',foe.max_hp,' -> ',foe.hp)
	check(foe.hp<foe.max_hp and live.xp==0,'pursuit and damage without passive character XP')
	check(guild.profile(live).xp==1,'one bond for a real fight')
	world.flush_dirty()
	live.free()
	live=Living.new()
	world._living=live
	world.add_child(live)
	live.set_physics_process(false)
	guild=live.conjure
	check(guild.profile(live).xp==1 and not guild.cast(live),'bond and recovery survive reload')
	check(live.mana==live.max_mana and not live.mana_dirty,'clean reload at full mana')
	var remaining:float=guild.profile(live).cooldown
	advance(3)
	check(live.mana_dirty and remaining>3,'cooldown progress pending without an active spirit')
	world.flush_dirty()
	var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(live.path))
	check(not live.mana_dirty and is_equal_approx(saved.conjuration.cooldown,remaining-3),'partial cooldown flushed at full mana')
	advance(45)
	check(guild.profile(live).cooldown==0 and guild.profile(live).xp==1,'idle never trains')
	# Earn both new forms through combat; no level injection in the gameplay test.
	live.add_actor('witch','town','witch',FEET+Vector3.LEFT)
	live.add_actor('mage','citizen','sorcerer',FEET+Vector3.FORWARD)
	live.add_actor('pet','animal','dog',FEET+Vector3.LEFT*2)
	live.add_actor('foe','enemy','bandit',FEET+Vector3.RIGHT*2)
	check(guild.cast(live),'cast after recovery')
	var body:Node3D = guild.ally.node
	advance(9)
	check(guild.profile(live).xp==1,'same encounter after reload cannot be farmed')
	live.add_actor('rogue','enemy','witch',FEET+Vector3.RIGHT*4)
	advance(5)
	check(guild.profile(live).level==2 and guild.choose(live,'Spectral Beast'),'second fight unlocks beast')
	check(guild.ally.node==body and guild.ally.form=='Spirit Knight','selection affects next summon only')
	advance(3)
	await process_frame
	await process_frame
	check(not is_instance_valid(body) and not guild.cast(live),'expired before cooldown, no residual body')
	advance(15)
	for key in ['rogue','foe']:
		if live.actors.has(key): live.remove_actor(key)
	live.mana=100
	check(guild.cast(live),'beast cast')
	check(guild.ally.node.has_node('Body/Neck/Head'),'quadruped rig')
	for i in 3:
		var key := 'slime'+str(i)
		live.add_actor(key,'enemy','slime',FEET+Vector3.RIGHT*(4+i))
		advance(4)
		check(not live.actors.has(key),'beast hunts '+key)
	print('After beast ',guild.profile(live))
	check(guild.profile(live).level==3 and guild.choose(live,'Ghost Monster'),'five distinct fights unlock ghost')
	advance(20)
	live.mana=100
	check(guild.cast(live),'ghost cast')
	body = guild.ally.node
	var spawn := body.position
	live.add_actor('warden','boss','necromancer',spawn+Vector3.RIGHT*4.8)
	var boss:Dictionary=live.actors.warden
	advance(1.5)
	check(boss.hp<boss.max_hp and spawn.distance_to(body.position)<.3,'ghost ranged strike')
	advance(16)
	check(guild.profile(live).xp==1 and live.xp==0,'boss gives one training point, not per hit')
	for key in ['witch','mage','pet']:
		check(live.actors[key].hp==live.actors[key].max_hp,'spared '+key)
	live.origin=world.player.position
	live.damage(100,'test')
	advance(.1)
	check(guild.ally.is_empty(),'same-place respawn interrupts the spirit')
	safeguards()
	commitment()
	train_mid_cast()
	await cohort()
	defenders()
	patrol()
	moving_enemies()
	await controls()
	print('CONJURE_TEST failures=',failures)
	world.free()
	await process_frame
	await process_frame
	quit(int(failures>0))

func commitment():
	live.remove_actor('boss')
	live.state.conjuration = {joined=true,level=1}
	live.mana=100
	check(guild.cast(live),'commitment cast')
	var body:Node3D=guild.ally.node
	var spot := body.position
	live.add_actor('duelist','enemy','bandit',spot+Vector3.FORWARD*1.36)
	var foe:Dictionary=live.actors.duelist
	advance(.43)
	check(guild.ally.has('aim') and foe.hp==foe.max_hp,'windup before damage')
	live.add_actor('decoy','enemy','bandit',body.position+Vector3.LEFT*.95)
	advance(.27)
	check(foe.hp<foe.max_hp and live.actors.decoy.hp==live.actors.decoy.max_hp,'nearer decoy cannot steal a committed swing')
	check(foe.get('challenger')==body.get_instance_id() and not live.actors.decoy.has('challenger'),'only real damage provokes')
	live.remove_actor('duelist')
	advance(1.6)
	check(live.actors.decoy.hp<live.actors.decoy.max_hp,'switch after target leaves')
	live.remove_actor('decoy')
	guild.dismiss()

func train_mid_cast():
	live.state.conjuration={joined=true,level=1}
	live.mana=100
	check(guild.cast(live),'cast before learning')
	advance(1)
	check(live.arcana.learn(live,'cohort'),'learn cohort during summon')
	advance(2.1)
	check(guild.cast(live) and guild.profile(live).active==2,'newly opened slot uses short recovery')
	guild.dismiss()
	live.state.erase('arcana')

func cohort():
	live.state.conjuration={joined=true,level=3}
	var base:Dictionary=guild.profile(live)
	check(base.get('active')==0 and base.get('capacity')==1 and base.duration==20 and base.get('recovery')==30.0,'untrained bond uses legacy limits')
	for key in ['duration','cohort','duration','duration','cohort']:
		check(live.arcana.learn(live,key),'learn '+key)
		if key=='cohort' and live.arcana.rank(live,key)==1:
			var mid:Dictionary=guild.profile(live)
			check(mid.get('capacity')==2 and mid.duration==30,'first ranks')
	var p:Dictionary=guild.profile(live)
	check(p.get('capacity')==3 and p.duration==50 and p.get('recovery',30.0)<=3.0,'full cohort and duration')
	live.mana=100
	check(guild.cast(live) and live.mana==65,'first knight')
	var first:Node3D=guild.ally.node
	check(p.recovery>0 and not guild.cast(live) and live.mana==65,'no rapid recast')
	advance(p.recovery+.1)
	check(guild.cast(live) and live.mana==30,'second knight')
	var second:Node3D=guild.ally.node
	check(first.position.distance_to(second.position)>.9,'separate bodies')
	advance(p.recovery+.1)
	guild.choose(live,'Ghost Monster')
	check(not guild.cast(live) and guild.profile(live).active==2 and live.mana==30,'each slot requires mana')
	live.mana=100
	check(guild.cast(live) and live.mana==65 and guild.profile(live).active==3,'mixed cohort')
	var third:Node3D=guild.ally.node
	advance(p.recovery+.1)
	check(not guild.cast(live) and live.mana==65,'capacity refusal after delay')
	var xp_before:int = live.xp
	live.add_actor('cohortBoss','boss','troll',FEET+Vector3.FORWARD*7)
	var boss:Dictionary=live.actors.cohortBoss
	advance(2)
	check(first.position.distance_to(second.position)>.8,'knights take separate attack positions')
	check(first.has_meta('swing_start') or guild.allies[0].attack>live.clock,'first knight attacks')
	check(second.has_meta('swing_start') or guild.allies[1].attack>live.clock,'second knight attacks')
	check(guild.allies[2].look.beam!=null,'ghost attacks alongside knights')
	advance(9)
	check(boss.hp<boss.max_hp-25 and boss.hp>=boss.max_hp*.5,'cohort supports but cannot soften a boss to a free kill')
	check(guild.profile(live).xp==1 and live.xp==xp_before,'one shared bond and no passive hero XP')
	live.player_hit(boss,1)
	advance(4)
	check(boss.hp>=boss.max_hp*.5-1,'tagging once does not buy the boss kill')
	if live.actors.has('cohortBoss'): live.remove_actor('cohortBoss')
	advance(p.duration-3*(p.recovery+.1)-15+.1)
	check(first.is_queued_for_deletion() and guild.profile(live).active==2,'independent expiry')
	third.free()
	advance(.1)
	check(guild.profile(live).active==1 and guild.ally.node==second,'lost body leaves survivor')
	check(guild.cast(live),'refill freed slot')
	var last:Node3D=guild.ally.node
	live.hurt_until=0
	live.damage(100,'test')
	advance(.1)
	await process_frame
	await process_frame
	check(not is_instance_valid(last) and not is_instance_valid(second) and guild.ally.is_empty() and guild.profile(live).active==0,'death clears cohort')
	live.state.erase('arcana')
	print('SPIRIT_COHORT slots=',p.capacity,' duration=',p.duration,' recovery=',p.recovery)

func defenders():
	live.state.conjuration={joined=true,level=3}
	live.state.arcana={cohort=2}
	live.mana=100
	check(guild.cast(live),'tank cast')
	var knight:Dictionary=guild.ally
	live.add_actor('wild','animal','wolf',knight.node.position+Vector3.FORWARD*1.3)
	var wolf:Dictionary=live.actors.wild
	wolf.quarry='sheep'
	wolf.max_hp=40
	wolf.hp=40
	advance(.75)
	check(wolf.hp==40,'leave ordinary hunting animals alone')
	wolf.quarry='@ally/knight'
	advance(.7)
	check(wolf.hp<40 and wolf.get('challenger')==knight.node.get_instance_id(),'defend allies from predators')
	wolf.quarry='@player'
	var before:int=wolf.hp
	advance(1.2)
	check(wolf.hp<before,'defend hero from predators')
	wolf.quarry=''
	before=wolf.hp
	advance(1.2)
	check(wolf.hp==before and guild.profile(live).xp==0,'stop on disengage; no wildlife training farm')
	live.remove_actor('wild')
	for form in ['Spectral Beast','Ghost Monster']:
		live.mana=100
		check(guild.choose(live,form) and guild.cast(live),'defender '+form)
		advance(2.1)
	var group:Array = guild.defenders()
	check(group.size()==3 and is_same(group[0],knight),'actual live defender records')
	for member in group:
		check(member.hp==member.max_hp and member.hp>0 and is_instance_valid(member.node),'healthy '+member.kind)
	var beast_box:AABB=live.spells._companion_body(live,group[1].node)
	check(is_equal_approx(beast_box.size.y,1.08) and beast_box.size.y<live.spells._companion_body(live,knight.node).size.y,'beast hurtbox matches scaled wolf, not knight')
	check(knight.hp>group[1].hp and knight.hp>group[2].hp,'knight has the best endurance')
	check(not guild.harm(live,knight,0) and not guild.harm(live,knight.duplicate(),1),'reject zero damage and stale copies')
	check(guild.harm(live,knight,5) and knight.hp==knight.max_hp-5,'tank absorbs damage')
	advance(.06)
	check(absf(knight.node.rotation.x)>.05,'visible recoil')
	advance(.35)
	check(is_zero_approx(knight.node.rotation.x),'settle after injury')
	check(guild.harm(live,group[1],999) and guild.harm(live,group[2],999),'remove other defenders')
	live.add_actor('interrupted','enemy','bandit',knight.node.position+Vector3.FORWARD*1.1)
	for i in 30:
		advance(1.0/60)
		if knight.has('aim'): break
	check(knight.has('aim') and guild.harm(live,knight,knight.hp),'lethal hit during windup')
	check(knight.hp==0 and knight.node.is_queued_for_deletion() and guild.defenders().is_empty() and not guild.harm(live,knight,1),'immediate removal and no repeat hits')
	advance(.7)
	var enemy:Dictionary=live.actors.interrupted
	check(enemy.hp==enemy.max_hp and guild.ally.is_empty(),'no posthumous damage')
	live.remove_actor('interrupted')
	live.state.erase('arcana')

func patrol():
	live.state.conjuration={joined=true,level=3}
	live.state.arcana={cohort=1,duration=1}
	live.mana=100
	world.wall=true
	check(guild.cast(live),'patrol lead')
	advance(2.1)
	check(guild.cast(live),'patrol wing')
	var pair:Array = guild.defenders()
	if pair.size()!=2: return
	var walked := [0.0,0.0]
	var limit := 0.0
	var step := 0.0
	var spread := INF
	var safe := true
	var turning := 0.0
	for i in 480:
		var a:Vector3=pair[0].node.position
		var b:Vector3=pair[1].node.position
		var yaw:float=pair[0].node.rotation.y
		advance(1.0/60)
		turning=maxf(turning,absf(angle_difference(yaw,pair[0].node.rotation.y)))
		for j in 2:
			var at:Vector3=pair[j].node.position
			var moved:=at.distance_to(a if j==0 else b)
			walked[j]+=moved
			step=maxf(step,moved)
			limit=maxf(limit,at.distance_to(FEET))
			safe=safe and at.x<2.65 and live.clear_body(at,.36)
		spread=minf(spread,a.distance_to(b))
	print('SPIRIT_PATROL travel=',walked,' radius=',limit,' step=',step,' separation=',spread,' yaw=',turning)
	check(walked.min()>5 and limit<=4.0 and spread>.72,'distinct bounded idle patrols')
	check(safe and step<.12 and turning<.28,'smooth steps and turns behind a wall')
	world.wall=false
	# Move the feet, not velocity. A short walk inside the old follow radius
	# must interrupt a patrol before the player runs out of sight.
	for pass_index in 2:
		var start:Vector3=pair[0].node.position
		var dir:=Vector3.BACK if pass_index==0 else Vector3.LEFT
		for i in 15:
			world.player.position += dir*.06
			advance(1.0/60)
		check(pair[0].node.position.distance_to(start)>.55,'immediate follow on walk '+str(pass_index))
		var stop:Vector3=pair[0].node.position
		advance(3.0)
		check(pair[0].node.position.distance_to(stop)>.55,'resume patrol on stop '+str(pass_index))
	var start:Vector3=pair[0].node.position
	live.add_actor('ambush','enemy','bandit',start+Vector3.FORWARD*3.5)
	advance(.25)
	check(is_same(pair[0].target,live.actors.ambush) and pair[0].node.position.z<start.z,'break patrol to protect')
	live.remove_actor('ambush')
	guild.dismiss()
	world.player.position=FEET+Vector3.UP*.84
	live.state.erase('arcana')

func moving_enemies():
	var ring := preload('res://tests/combat_balance.gd').Ring.new()
	root.add_child(ring)
	ring.player.free()
	ring.player = preload('res://tests/combat_balance.gd').Player.new()
	ring.add_child(ring.player)
	ring.add_child(ring._inventory)
	ring.player.add_child(Camera3D.new())
	ring.regions[Vector2i.ONE] = {}
	var feet := Vector3(128,80,128)
	ring.player.position = feet+Vector3.UP*.84
	var sim := Living.new()
	ring.add_child(sim)
	sim.set_physics_process(false)
	sim.next_scan=INF
	var service = sim.conjure
	service.join(sim)
	sim.state.conjuration.level = 3
	for form in service.profile(sim).unlocked:
		var start := feet+Vector3.FORWARD*9
		sim.add_actor(form,'enemy','zombie',start)
		var enemy:Dictionary=sim.actors[form]
		sim.mana=100
		check(service.choose(sim,form) and service.cast(sim),'live cast '+form)
		for i in 270:
			sim._physics_process(1.0/60)
			if enemy.hp<=0: break
		print('LIVE_CONJURE ',form,' vs zombie ',enemy.max_hp,' -> ',enemy.hp,' moved ',enemy.node.position.distance_to(start))
		check(enemy.node.position.distance_to(start)>1 and enemy.hp<enemy.max_hp,form+' intercepts a moving foe')
		check(enemy.hp<=0,form+' defeats ordinary zombie within 4.5s')
		if form=='Spirit Knight':
			check(service.ally.hp<service.ally.max_hp and sim.health==sim.max_health,'Knight draws and absorbs actual counterattacks')
		if sim.actors.has(form): sim.remove_actor(form)
		sim.clock += 31
		service.tick(sim,feet)
	service.choose(sim,'Spirit Knight')
	# Free targeting: a flanking bandit should turn to fight the Knight,
	# so unlike the controlled chase it will stop moving to counterattack.
	sim.add_actor('raider','enemy','bandit',feet+Vector3.FORWARD*6)
	var raider:Dictionary=sim.actors.raider
	sim.mana=100
	check(service.cast(sim),'intercept flanking bandit')
	var tank:Dictionary=service.ally
	var strafe := 0.0
	for frame in 270:
		sim._physics_process(1.0/60)
		strafe=maxf(strafe,absf(raider.node.position.x-feet.x))
		if raider.hp<=0: break
	print('SPIRIT_INTERCEPT bandit HP=',raider.hp,' strafe=',strafe,' knight HP=',tank.hp,'/',tank.max_hp,' player=',sim.health)
	check(strafe>.3 and tank.hp<tank.max_hp and raider.hp<=0 and sim.health==sim.max_health,'intercept, take hits and defeat raider')
	sim.clock+=31
	service.tick(sim,feet)
	sim.aggro=HeroChase.new()
	for lane in ['bandit0','bandit1','giant_spider']:
		chase(sim,feet,lane)
	service.choose(sim,'Spectral Beast')
	chase(sim,feet,'bandit2')
	ring.free()

# Retreat at a walk while an actual bandit circles in, then chases. Check
# movement immediately BEFORE damage: a stationary finish isn't an intercept.
func chase(sim,feet:Vector3,key:String):
	var hero:Node3D = sim.world.player
	hero.position = feet+Vector3.UP*.84
	var kind := 'bandit' if key.begins_with('bandit') else key
	sim.add_actor(key,'enemy',kind,feet+Vector3.FORWARD*5.8)
	var enemy:Dictionary = sim.actors[key]
	sim.mana=100
	check(sim.conjure.cast(sim),'pursuit cast '+key)
	var knight:Node3D = sim.conjure.ally.node
	var hits := 0
	var first := -1
	var moved := false
	var lateral := 0.0
	var turn := 0.0
	var speed := 0.0
	for i in 240:
		hero.position += Vector3.BACK*3.8/60
		var before:Vector3 = enemy.node.position
		var old_hp:int = enemy.hp
		var start := knight.position
		var yaw := knight.rotation.y
		sim._physics_process(1.0/60)
		turn = maxf(turn,absf(angle_difference(yaw,knight.rotation.y)))
		if i<12: speed += start.distance_to(knight.position)*5
		if moved and enemy.hp<old_hp:
			hits += 1
			if first<0: first = i+1
		if enemy.hp<=0: break
		moved = before.distance_to(enemy.node.position)>.01
		lateral = maxf(lateral,absf(enemy.node.position.x-feet.x))
	print('SPIRIT_CHASE ',sim.conjure.ally.form,' ',key,' flank=',enemy.flank,' lateral=',lateral,' speed=',speed,' moving_hits=',hits,' first_frame=',first,' max_turn=',turn)
	check(lateral>.3 and hits>=3 and first in range(1,85),key+' intercept and sustain moving hits')
	check(speed>5.5 and turn<.38,key+' closes faster than prey without snapping')
	if sim.actors.has(key): sim.remove_actor(key)
	sim.clock += 31
	sim.conjure.tick(sim,feet)

func safeguards():
	advance(32)
	live.remove_actor('warden')
	live.mana=100
	live.add_actor('bound','enemy','ghost',FEET+Vector3.RIGHT*4)
	var bound:Dictionary=live.actors.bound
	bound.no_reward=true
	check(guild.cast(live),'fresh cast after defeat')
	advance(.55)
	world.wall=true
	advance(1.0)
	check(bound.hp==bound.max_hp,'new cover interrupts a cast')
	world.wall=false
	advance(6)
	check(bound.hp<=0 and guild.profile(live).xp==1,'bound minions give no XP')
	live.add_actor('marked','enemy','goblin',FEET+Vector3.RIGHT*4)
	var marked:Dictionary=live.actors.marked
	live.player_hit(marked,marked.hp-2)
	advance(2.5)
	check(marked.hp<=0 and live.xp==preload('res://scripts/progression.gd').reward(marked) and guild.profile(live).xp==1,'one assisted payout and no bond for a tap')
	live.add_actor('boss','boss','troll',FEET+Vector3.RIGHT*4)
	var boss:Dictionary=live.actors.boss
	advance(2)
	world._day+=1
	advance(3)
	check(guild.profile(live).xp==2,'one boss cannot train twice across midnight')
	var body:Node3D=guild.ally.node
	body.free()
	advance(.25)
	check(guild.ally.is_empty(),'external body cleanup drops all pending attacks')
	advance(32)
	var previous:int=boss.hp
	world._inventory.set_creative(true)
	live.mana=0
	check(guild.cast(live) and live.mana==0,'free Creative preview')
	world._inventory.set_creative(false)
	advance(4)
	check(boss.hp<previous and guild.profile(live).xp==2,'Creative cast never trains')
	guild.dismiss()
	live.state.conjuration={joined=true,level=2.5,xp=99,selected=[],cooldown=INF}
	var p:Dictionary=guild.profile(live)
	check(p.level==1 and p.xp==0 and p.selected=='Spirit Knight' and p.cooldown==0,'invalid save fields')

func _press(action:String):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = Bindings.key(action)
		event.pressed = down
		root.push_input(event,true)
	await process_frame

func _tap(sheet, id:String):
	var button:Button = sheet.card.get_node(id)
	var pos:Vector2 = button.get_global_transform_with_canvas()*(button.size*.5)
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = pos
		event.pressed = down
		root.push_input(event,true)
	await process_frame

func controls():
	live.state.conjuration={joined=true,level=5,selected='Spirit Knight'}
	check(guild.profile(live).threshold==0,'max bond displays Max level')
	live.mana=100
	world.sealed=true
	await _press('summon')
	check(live.mana==100 and guild.ally.is_empty(),'no debit without clear ground')
	world.sealed=false
	set_meta('audio_probe',true)
	await _press('summon')
	check(live.mana==65 and not guild.ally.is_empty(),'hotkey uses production service')
	check(Living.Audio.deadlines.has('trail.summon'),'cast cue dispatched')
	remove_meta('audio_probe')
	advance(32)
	await _press('character')
	var sheet = live.get_node_or_null('CharacterSheet')
	check(sheet!=null,'open Character with binding')
	if sheet:
		await _tap(sheet,'Conjuration')
		await _tap(sheet,'Summon_2')
		await _tap(sheet,'Cast')
		check(not paused and live.mana==30 and guild.ally.get('form')=='Ghost Monster','sheet chooses and casts')
	await create_timer(1.55).timeout
