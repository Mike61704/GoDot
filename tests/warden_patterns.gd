extends 'res://tests/combat_balance.gd'
const KEY='vault/(0, 0)/warden'
const HERE=Vector3(128.5,80,128.5)
const Audio=preload('res://scripts/play_audio.gd')
var cues:={}
func record(n:Node):
	if n is AudioStreamPlayer3D and n.stream:
		var cue:String=n.stream.resource_path.get_file()
		cues[cue]=cues.get(cue,0)+1

func trial(kind:='necromancer',distance:=3.0,rank:=5)->Live:
	var sim:=arena(204)
	sim.world.player.position=HERE+Vector3.UP*.84
	sim.level=9
	sim.health=sim.max_health
	sim.add_actor(KEY,'boss',kind,HERE+Vector3.FORWARD*distance,rank)
	return sim

func frames(sim,n:int):
	for i in n: sim._physics_process(DT)

func dodge(mute:bool):
	var sim:=trial()
	var a:Dictionary=sim.actors[KEY]
	Audio.deadlines.clear()
	AudioServer.set_bus_mute(0,mute)
	cues.clear()
	sim.field.child_entered_tree.connect(record)
	frames(sim,1)
	assert(a.tell.style=='lance' and a.tell.delay>.85)
	var locked:Transform3D=a.tell.global_transform
	var hp:int=a.hp
	assert('Sidestep' in sim.hud.tell_text and sim.hud.last[13]==a.max_hp)
	frames(sim,34)
	assert(sim.health==sim.max_health and sim.hud.tell_meter>100)
	sim.world.player.position.x+=1.2
	frames(sim,1)
	assert('Clear' in sim.hud.tell_text)
	frames(sim,28)
	assert(a.tell.released and a.tell.global_transform==locked and sim.health==sim.max_health)
	assert('Opening' in sim.hud.tell_text and a.open_until>sim.clock+1)
	assert(cues.get('combat.warning.ogg')==1 and cues.get('mining.stone_break.ogg')==1)
	# A projectile or a carried block must not spend the melee opening.
	for item in [205,571,575,580,581,Blocks.Id.PLANKS]:
		sim.player_hit(a,2,item)
		hp-=2
		assert(not a.punished and a.hp==hp)
	var cam:Camera3D=sim.world.player.get_child(0)
	cam.look_at(sim.body_bounds(a).get_center())
	assert(sim.strike(cam,4,true) and hp-a.hp==sim.attack_power(204)*2)
	frames(sim,30)
	assert(sim.strike(cam,4,true) and hp-a.hp==sim.attack_power(204)*3)
	assert(a.node.position==a.home and sim.hud.tell_text=='Staggered')
	print('ORDERS_MISS muted=',mute,' cues=',cues,' opening=',a.open_until-sim.clock)
	AudioServer.set_bus_mute(0,false)
	cleanup(sim)
	return true

func phases():
	var sim:=trial()
	var a:Dictionary=sim.actors[KEY]
	cues.clear()
	Audio.deadlines.clear()
	sim.field.child_entered_tree.connect(record)
	frames(sim,1)
	var maximum:int=a.max_hp
	sim.player_hit(a,ceili(.41*maximum),204)
	assert(a.order_phase==1 and a.tell.style=='lance')
	frames(sim,60)
	assert(sim.health<sim.max_health and not a.has('open_until'))
	for i in 80:
		frames(sim,1)
		if a.order_phase==2: break
	assert(a.order_phase==2 and a.tell.style=='brand' and a.max_hp==maximum)
	var center:Vector3=a.tell.to_global(a.tell.center)
	assert(center.distance_to(HERE)<.01)
	sim.world.player.position.x+=2.45
	frames(sim,90)
	assert(a.tell.released and a.tell.to_global(a.tell.center)==center and a.open_until>sim.clock)
	assert(cues.get('magic.frost.ogg')==1)
	sim.hit(a,ceili(.38*maximum),true)
	Audio.deadlines.erase('magic.frost')
	for i in 120:
		frames(sim,1)
		if a.order_phase==3: break
	assert(a.order_phase==3 and a.tell.style=='hollow' and cues.get('magic.frost.ogg')==2)
	for d in [0,1.95,2.05,5.95,6.05]: assert(a.tell.contains(Vector3.BACK*d)==(d>=2 and d<=6))
	var before:=sim.health
	sim.world.player.position=a.node.position+Vector3.BACK*1.5+Vector3.UP*.84
	frames(sim,1)
	assert('Inside' in sim.hud.tell_text)
	frames(sim,89)
	assert(sim.health==before and sim.hud.tell_open and cues.get('magic.frost.ogg')==2)
	var xp:=sim.xp
	sim.Life.guard_hit(sim,a,9999)
	assert(sim.xp==xp+sim.Progression.reward(a) and not a.has('tell'))
	sim.hit(a,9999,true)
	assert(sim.xp==xp+sim.Progression.reward(a))
	print('ORDERS_PHASES I II III xp=',sim.xp-xp)
	cleanup(sim)

func defend():
	var sim:=trial('dark_knight')
	sim.world._inventory.equipped.shield=568
	var event:=InputEventKey.new()
	event.keycode=Bindings.key('guard')
	event.pressed=true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	frames(sim,62)
	print('ORDERS_GUARD key=',event.keycode,' pressed=',Input.is_key_pressed(event.keycode),' active=',sim.guarding,' blocked=',sim.blocked,' hp=',sim.health,' stamina=',sim.stamina,' source=',sim.impact_direction)
	assert(sim.guarding and sim.blocked and sim.health==sim.max_health and sim.stamina<=sim.max_stamina-18)
	var knight:Dictionary=sim.actors[KEY]
	sim.player_hit(knight,ceili(knight.max_hp*.45),204)
	frames(sim,46)
	assert(knight.order_phase==2 and knight.tell.style=='brand')
	frames(sim,85)
	assert(sim.guarding and not sim.blocked and sim.health<sim.max_health)
	print('ORDERS_FLOOR shield raised; brand damage=',sim.max_health-sim.health)
	event=event.duplicate()
	event.pressed=false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	cleanup(sim)
	sim=trial('witch')
	frames(sim,25)
	var cell:=Vector3i(128,80,127)
	sim.decor.records[str(cell)]=sim.decor.plan(500,cell,Vector3.BACK)
	sim.decor.mount(str(cell))
	await physics_frame
	frames(sim,56)
	assert(sim.health==sim.max_health and sim.actors[KEY].tell.released)
	cleanup(sim)
	sim=trial('sorcerer',7)
	frames(sim,15)
	assert(sim.spells.charges.has(KEY))
	sim.player_hit(sim.actors[KEY],10,204)
	frames(sim,15)
	assert(sim.spells.charges.is_empty() and sim.spells.bolts.is_empty() and sim.actors[KEY].hp==sim.actors[KEY].max_hp-20)
	cleanup(sim)
	print('ORDERS_DEFENCE guard cover interrupt')

func squad(tier:int)->bool:
	var sim:=arena(202)
	var v:={key='vault/(0, 0)/',base=Vector3.ZERO,plan={style=0,entry=HERE,boss=HERE,tier=tier,spawns=[HERE+Vector3.FORWARD*4,HERE+Vector3.RIGHT*5]}}
	sim.vaults.spawn(sim,v,HERE)
	var a:Dictionary=sim.actors[v.key+'guard0']
	var b:Dictionary=sim.actors[v.key+'guard1']
	Audio.deadlines.clear()
	cues.clear()
	sim.field.child_entered_tree.connect(record)
	frames(sim,25)
	var warned:bool=a.node.position==a.home and b.node.position==b.home and sim.spells.charges.is_empty() and 'Watch' in sim.message
	if tier>=3 and warned:
		print('ORDERS_PACK ',sim.message,' warnings=',cues.get('combat.warning.ogg',0))
		assert('Skeleton' in sim.message and 'Witch' in sim.message and cues.get('combat.warning.ogg')==1)
		assert(a.advance_at+.3<b.advance_at and a.special[0]=='sunder')
		frames(sim,60)
		assert(a.has('tell') and sim.spells.charges.has(b.key))
		frames(sim,62)
		assert(sim.health<sim.max_health)
	cleanup(sim)
	return warned

func run():
	set_meta('audio_probe',true)
	if not dodge(false) or not dodge(true):
		quit(1)
		return
	for muted in [false,true]:
		AudioServer.set_bus_mute(0,muted)
		phases()
	AudioServer.set_bus_mute(0,false)
	remove_meta('audio_probe')
	await defend()
	assert(not squad(2))
	set_meta('audio_probe',true)
	if not squad(5):
		print('ORDERS_MISSING_RALLY')
		quit(1)
		return
	remove_meta('audio_probe')
	await create_timer(.3).timeout
	print('WARDEN_PATTERNS_OK')
	quit()
