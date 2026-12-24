extends Node
## One-shot players belong to their scene, never the process or a save file.
const DIR='res://assets/field_audio/'
const CREATURE_DIR = 'res://assets/audio/creature56/'
const NONVERBAL = ['giant_spider','slime','dragon','troll','orc','goblin']
static var deadlines:Dictionary={}
static var speaker:WeakRef
static var hoof_index := 0
static var random:=RandomNumberGenerator.new()
var current:AudioStreamPlayer3D
var previous:String=''
var next_call:=0.0
var next_scan:=0.0
var next_thunder:=0.0
var next_bell:=0.0

# Shared pickup cooldown includes coins and recovered stacks. Keep the
# recorded trade cue for chest/kiln operations, not ground collections.
static var notes := {}

static func pickup(host:Node, experience:=false) -> void:
	var bus := AudioServer.get_bus_index('Effects')
	if AudioServer.is_bus_mute(0) or (bus >= 0 and AudioServer.is_bus_mute(bus)): return
	var cue := 'reward.xp' if experience else 'trade.pickup'
	if not notes.has(cue): notes[cue] = _note(experience)
	emit(host, cue, Vector3.INF, .085, false, notes[cue])

static func _note(experience:bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var frames := 4400 if experience else 1650
	var data := PackedByteArray()
	data.resize(frames * 2)
	var phase := 0.0
	for i in frames:
		var t := float(i) / wav.mix_rate
		var hz := lerpf(520, 1040, smoothstep(.012, .108, t)) if experience else 780 - 210 * exp(-120*t)
		phase += TAU * hz / wav.mix_rate
		var envelope := smoothstep(0, .004, t) * pow(1.0 - float(i)/frames, 1.6)
		var tone := sin(phase) + .21 * sin(phase * 2.003) * exp(-32*t)
		data.encode_s16(i * 2, int(9500 * envelope * tone))
	wav.data = data
	return wav

static func emit(host:Node,cue:String,at:Vector3=Vector3.INF,delay:=.13,street:=false,generated:AudioStream=null):
	if cue == 'bard.work': return null # Lute belongs exclusively to frontier_score.
	if not is_instance_valid(host) or not host.is_inside_tree():return null
	if AudioServer.get_driver_name()=='Dummy' and not host.get_tree().has_meta('audio_probe'):return null
	var now:=Time.get_ticks_msec()
	const Trail = preload('res://scripts/trail_audio.gd')
	if cue in Trail.SHAPES:
		if not notes.has(cue): notes[cue] = Trail.make(cue)
		generated = notes[cue]
	var path:=DIR+('court/' if cue.begins_with('voice.court.') else '')+cue+'.ogg'
	if cue.begins_with('rpg.') or cue == 'potion.drink':
		var take := 'drink' if cue == 'potion.drink' else cue.trim_prefix('rpg.')
		if cue == 'rpg.hoof': take = ['hoof','hoof2','hoof3'][hoof_index]
		path = 'res://assets/audio/rpg513/' + take + '.ogg'
	var effect := cue.trim_prefix('voice.')
	var creature := effect.get_slice('.',0) in NONVERBAL
	if creature:
		# Enemy AI rolls dialogue separately. Never layer a taunt on the bite,
		# or let the dialogue roll change the physical reaction's cooldown.
		if effect.ends_with('.taunt'): return null
		cue = effect
		if cue.ends_with('.hurt'): delay = .55
		path = CREATURE_DIR + cue + '.ogg'
	if now<deadlines.get(cue,0) or (not generated and not ResourceLoader.exists(path)):return null
	var voice:=cue.begins_with('voice.') or cue.begins_with('rpg.lesson')
	var alarm:=cue.ends_with('.alarm') and voice
	if voice:
		var chatter=host.get_tree().get_nodes_in_group('street_voice')
		if alarm:
			for source in chatter:
				source.stop()
				source.queue_free()
		elif chatter.size()>=(2 if street else 1): return null
	if voice and speaker and is_instance_valid(speaker.get_ref()):
		if not alarm:return null
		speaker.get_ref().stop()
		speaker.get_ref().queue_free()
	if host.get_tree().get_node_count_in_group('field_sound')>=16:return null
	var player
	if at.is_finite():
		player=AudioStreamPlayer3D.new()
		player.max_distance=26 if voice else 34
		player.unit_size=5 if voice else 3
	else:player=AudioStreamPlayer.new()
	player.bus='Dialogue' if voice else 'Effects'
	player.volume_db=-4 if voice else (-13 if cue.begins_with('ui.') else -8)
	player.stream=generated if generated else load(path)
	player.process_mode=Node.PROCESS_MODE_ALWAYS
	host.add_child(player)
	player.add_to_group('field_sound')
	if at.is_finite():player.global_position=at
	if street:
		player.add_to_group('street_voice')
		player.max_db=-4
	elif voice:speaker=weakref(player)
	elif creature or cue == 'rpg.hoof' or cue.begins_with('steps.') or cue.begins_with('trail.'):player.pitch_scale=random.randf_range(.95,1.05)
	if cue == 'rpg.hoof': hoof_index = (hoof_index + 1) % 3
	player.finished.connect(player.queue_free)
	deadlines[cue]=now+int(delay*1000)
	player.play()
	return player

func bed(cue:String,at:Vector3):
	if cue==previous and is_instance_valid(current):
		current.global_position=at
		return
	if is_instance_valid(current):
		var fade:=create_tween()
		fade.tween_property(current,'volume_linear',0.0,1.4)
		fade.tween_callback(current.queue_free)
	previous=cue
	current=AudioStreamPlayer3D.new()
	var stream:AudioStreamOggVorbis=load(DIR+cue+'.ogg')
	stream.loop=true
	current.stream=stream
	current.bus='Ambience'
	current.max_distance=37
	current.unit_size=8
	current.max_db=-12
	current.volume_linear=0
	add_child(current)
	current.global_position=at
	current.play()
	create_tween().tween_property(current,'volume_linear',.22,1.6)

var last_pos:=Vector3.INF
var wet_feet:=false
var grounded:=false
var stride:=0.0
var fall:=0.0

func travel(pos:Vector3,floor_now:bool,wet:bool,block:int) -> String:
	var delta:=pos-last_pos
	last_pos=pos
	var landed:=floor_now and not grounded and fall>.48
	var jumped:=grounded and not floor_now and delta.y>.04
	var entered:=wet and not wet_feet
	wet_feet=wet
	grounded=floor_now
	if not delta.is_finite() or delta.length()>4:
		stride=0
		fall=0
		return ''
	fall=0 if floor_now else fall+maxf(0,-delta.y)
	if entered:return 'water.splash'
	if jumped and not wet:return 'steps.jump'
	if not floor_now and not wet:return ''
	stride+=Vector2(delta.x,delta.z).length()
	if not landed and stride<1.85:return ''
	stride=0
	if wet:return 'steps.water'
	if block==Blocks.Id.GRAVEL:return 'steps.gravel'
	if block in [Blocks.Id.IRON_BLOCK,Blocks.Id.GOLD_BLOCK]:return 'steps.metal'
	if Blocks.required_tool(block)=='axe':return 'steps.timber'
	if Blocks.required_tool(block)=='pickaxe':return 'steps.rock'
	return 'steps.grass'

static func work_sound(a:Dictionary)->String:
	if a.get('title','') == 'Child': return ''
	if a.title=='Smith' and a.node.task==0:return 'workshop.forge'
	if a.activity=='Supper':return 'innkeeper.work'
	if a.watch and a.node.task==6:return 'guard.work'
	return ''

func listen(live,p:Vector3,dark:bool):
	if live.horse_ride.mounted or live.rowboat.mounted:
		# Mounts bypass move_and_slide. Rebase on the first sample after dismount.
		last_pos=Vector3.INF
		stride=0
		fall=0
		grounded=false
		wet_feet=false
	else:
		var foot:=Vector3i((p+Vector3.UP*.1).floor())
		var step:=travel(p,live.world.player.is_on_floor(),live.world.get_block_world(foot.x,foot.y,foot.z)==Blocks.Id.WATER,live.world.get_block_world(foot.x,foot.y-1,foot.z))
		if step!='':emit(self,step)
	if live.clock<next_scan:return
	next_scan=live.clock+.55
	var w=live.world
	var source:=p
	var cue:='wilds.insects' if dark else 'weather.wind'
	var cell:=Vector3i(p.floor())
	var here:int=w.get_block_world(cell.x,cell.y+1,cell.z)
	var height:int=live.ground(cell.x,cell.z)
	var wet:bool=w._weather!=null and w._weather.wet>.1
	if here==Blocks.Id.WATER:cue='water.submerged'
	elif height>cell.y+5 and not live.homes.values().any(func(v):
		var local:Vector3=p-v.position
		return local.y>=-.25 and absf(local.x)<=36 and local.z>=-59 and local.z<=38
	):cue='wilds.cave'
	elif wet:
		cue='weather.roof_rain' if w._weather.sheltered(w._eye_pos(),w.regions) else 'weather.rain'
	else:
		if not dark:
			for offset in [Vector3i(0,4,0),Vector3i(3,4,0),Vector3i(-3,4,0),Vector3i(0,4,3),Vector3i(0,4,-3)]:
				var sample:Vector3i=cell+offset
				if w.get_block_world(sample.x,sample.y,sample.z)==Blocks.Id.LEAF:
					cue='wilds.forest'
					break
		var best:=18.0
		for village in live.homes.values():
			if not dark and p.distance_to(village.position)<best:
				cue='village.market'
				source=village.position
				best=p.distance_to(source)
		for dist in [2,5,9]:
			if dist>=best:break
			for dir in [Vector3i.RIGHT,Vector3i.LEFT,Vector3i.FORWARD,Vector3i.BACK]:
				var c:Vector3i=cell+dir*dist
				for dy in [0,-1,-2]:
					if w.get_block_world(c.x,c.y+dy,c.z)==Blocks.Id.WATER:
						cue='water.river'
						source=Vector3(c)
						best=dist
						break
				if best==dist:break
	if cue=='village.market' and live.clock>next_bell and absf(w._time-.5)<.015:
		emit(self,'village.bell',source+Vector3.UP*3,60)
		next_bell=live.clock+90
	if wet and w._weather.wet>.8 and live.clock>next_thunder and cue=='weather.rain':
		emit(self,'weather.thunder',p+Vector3(5,5,-6),40)
		next_thunder=live.clock+random.randf_range(50,95)
	bed(cue,source)
	if live.clock<next_call:return
	var candidates=[]
	var talking=live.speech.owner!='' or live.clock<live.speech.quiet_until or not live.street.pair.is_empty() or (speaker and is_instance_valid(speaker.get_ref()))
	for a in live.actors.values():
		if a.group not in ['town','animal','citizen'] or a.get('sleeping',false) or not a.node.is_visible_in_tree():continue
		if a.get('title','') == 'Child': continue
		if a.kind == 'bard' and a.node.get_meta('playing_lute', false): continue
		var d:float=p.distance_to(a.node.position)
		if d>17 or a.get('next_vocal',0)>live.clock:continue
		if a.group!='animal' and (d>8 or live.alarms.get(a.village,0)>live.clock):continue
		if a.group!='animal' and talking:continue
		if a.group=='citizen' and work_sound(a)=='':continue
		if live.unobstructed(p+Vector3.UP,a.node.position+Vector3.UP):candidates.append(a)
	if candidates.is_empty():return
	var a:Dictionary=candidates[random.randi_range(0,candidates.size()-1)]
	var options:Array
	if a.group=='citizen':options=[work_sound(a)]
	elif a.group=='town':
		options=['reaction.'+a.kind]
		if live.until<=live.clock and live.speech.WORK.has(a.kind) and live.world.player.captured(): options.append('voice.'+a.kind+'.work')
		if a.kind != 'bard' and a.node.task>=0 and ResourceLoader.exists(DIR+a.kind+'.work.ogg'):options.append(a.kind+'.work')
	else:
		var feed := preload('res://scripts/agendas.gd').feed_cue(a)
		options = []
		if feed != '': options.append(feed)
		if a.kind == 'robin' and not dark: options.append('robin.dawn_song')
		if a.kind == 'horse': options.append_array(['rpg.neigh','rpg.snort'])
		elif ResourceLoader.exists(DIR+a.kind+'.idle.ogg'):options.append(a.kind+'.idle')
		if options.is_empty(): return
	if options.size()>1:options.erase(a.get('last_vocal',''))
	var pick:String=options[random.randi_range(0,options.size()-1)]
	var take=emit(self,pick,a.node.position+Vector3.UP,16)
	if take:
		if pick.begins_with('voice.'): live.speech.work(live,a,take)
		a.last_vocal=pick
		a.next_vocal=live.clock+random.randf_range(22,45)
		next_call=live.clock+random.randf_range(6,12)
