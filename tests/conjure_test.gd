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
	moving_enemies()
	await controls()
	print('CONJURE_TEST failures=',failures)
	world.free()
	await process_frame
	await process_frame
	quit(int(failures>0))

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
		if sim.actors.has(form): sim.remove_actor(form)
		sim.clock += 31
		service.tick(sim,feet)
	ring.free()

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
