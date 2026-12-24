extends 'res://tests/warden_patterns.gd'
const Recorded=preload('res://scripts/writ_audio.gd')

func release(style:String,id:String,fallback:String):
	var sim:=trial('sorcerer',2.0)
	var a:Dictionary=sim.actors[KEY]
	if style=='smash':
		sim.remove_actor(KEY)
		sim.add_actor('jaw','enemy','chimejaw',HERE+Vector3.FORWARD*2,2)
		a=sim.actors.jaw
	elif style=='brand': a.hp=floori(a.max_hp*.55)
	else: a.beat=1
	Audio.deadlines.clear()
	cues.clear()
	sim.field.child_entered_tree.connect(record)
	frames(sim,1)
	assert(a.tell.style==style and not a.tell.released)
	assert(cues.get('magic.frost.ogg' if style=='brand' else 'combat.warning.ogg')==1)
	assert(not cues.has(id+'.ogg') and not cues.has(fallback))
	frames(sim,ceili(a.tell.delay/DT)+3)
	assert(a.tell.released and sim.health<sim.max_health)
	var installed:=id in Recorded.Bank.TAKES.values()
	print('RELEASE ',style,' ',cues)
	assert(cues.get(id+'.ogg',0)==int(installed) and cues.get(fallback,0)==int(not installed))
	cleanup(sim)

func snap(cancel:bool)->bool:
	var sim:=arena(204)
	sim.world.player.position=HERE+Vector3.UP*.84
	sim.add_actor('mite','enemy','silex_mite',HERE+Vector3.FORWARD*1.5,4)
	sim.Orders.drill(sim,'mite',4)
	var a:Dictionary=sim.actors.mite
	Audio.deadlines.clear()
	cues.clear()
	sim.field.child_entered_tree.connect(record)
	frames(sim,70)
	assert(a.tell.style=='snap' and not a.tell.released)
	assert(cues.has('combat.warning.ogg') and not cues.has('mite_snap_v2.ogg'))
	if cancel: sim.remove_actor('mite')
	frames(sim,36)
	print('SNAP cancel=',cancel,' ',cues)
	var ok:bool=cues.get('mite_snap_v2.ogg',0)==(0 if cancel else 1) and not cues.has('giant_spider.attack.ogg')
	if not cancel:
		assert(a.tell.released and sim.health<sim.max_health)
		var at:Vector3=a.tell.global_position
		assert(not Recorded.effect(sim,'snap',a.kind,at,'giant_spider.attack',.4))
		Audio.deadlines.clear()
		assert(not Recorded.effect(sim,'snap',a.kind,at+Vector3.DOWN,'giant_spider.attack',.4))
		assert(Recorded.effect(sim,'snap','unknown',at,'giant_spider.attack',.4).stream.resource_path.ends_with('/giant_spider.attack.ogg'))
	cleanup(sim)
	return ok

func run():
	set_meta('audio_probe',true)
	var ok:=snap(true) and snap(false)
	release('smash','jaw_slam','mining.stone_break.ogg')
	release('brand','brand_flare','magic.ember.ogg')
	release('reprisal','frost_ring','magic.cast_start.ogg')
	remove_meta('audio_probe')
	await create_timer(.4).timeout
	if ok: print('WRIT_IMPACTS_OK')
	quit(0 if ok else 1)
