extends RefCounted
## One foreground line. Street pairs still own their independent background mix.
## Keep keys, not streamed actors. Only recent line fingerprints go to disk.
const Audio=preload('res://scripts/play_audio.gd')
const Recorded=preload('res://scripts/writ_audio.gd')
const Court=preload('res://scripts/court_dialogue.gd')
const Rumours=preload('res://scripts/writ_rumours.gd')
const WORK={
	'bard':'No, no. A little softer.', 'blacksmith':'Hear that ring? Good iron.',
	'farmer':'One more row before supper.', 'guard':'All quiet on the west road.',
	'healer':'Crush the leaves, not the stems.', 'hunter':'Fresh tracks, down by the water.',
	'innkeeper':'That stew needs another hour.', 'knight':'A loose strap can cost a life.',
	'merchant':'Short a copper. Count it again.', 'sorcerer':'The runes keep changing places.',
	'villager':'I sweep this step twice a day.', 'witch':'Three drops. Not four.'
}
const GREET={
	'bard':'Know a rhyme for silver?', 'blacksmith':'Come closer. Mind the sparks.',
	'farmer':"You've brought the sunshine with you.", 'guard':'Easy there, traveler.',
	'healer':'Sit down. Let me see.', 'hunter':'Quiet. Hear that?',
	'innkeeper':"Come in, there's room by the fire.", 'knight':'Well met, friend.',
	'merchant':'Looking to buy, or looking to bargain?', 'sorcerer':"You've a question. I can tell.",
	'villager':'Mind the loose stone by the well.', 'witch':'Oh, you found me.'
}
const FAREWELL={
	'bard':"There's a verse in that goodbye.", 'blacksmith':'Keep your edge dry.',
	'farmer':'Watch the seedlings on your way out.', 'guard':'Stay out of trouble.',
	'healer':"Rest tonight. That's an order.", 'hunter':'Keep the wind in your face.',
	'innkeeper':'Safe roads and a warm bed.', 'knight':'May your shield hold.',
	'merchant':'Spend the change wisely.', 'sorcerer':'Take nothing for granted.',
	'villager':"Come by again, won't you?", 'witch':"Don't follow the lights home."
}
const HURT={
	'bandit':'You cut me!', 'dark_knight':'My armor holds.', 'ghost':'I remember the pain.',
	'necromancer':'The bond weakens!', 'skeleton':'That was my good arm!', 'zombie':'It burns!'
}
const ALARM={
	'guard':'Drop your weapon! Now!', 'knight':'To arms! Defend the town!',
	'merchant':"Guards! I'm under attack!", 'farmer':'Guards! Help me!',
	'healer':'Guards! Please, hurry!', 'blacksmith':'Guards! By the forge!',
	'innkeeper':'Guards! Trouble at the inn!', 'hunter':'Guards! This way!',
	'witch':'Guards! Get them away from me!', 'sorcerer':'Guards! To my aid!'
}
const DETECT={
	'ghost':'You can see me?', 'dark_knight':'You trespass on sworn ground.',
	'necromancer':'Another heartbeat in my hall.'
}
const OATH={
	'dark_knight':'I kept my oath. Your king broke his.',
	'necromancer':'Up, all of you. Court is in session.',
	'witch':'Even your shadow burns.', 'sorcerer':'My seal. My law.'
}
var owner:=''
var words:=''
var danger:=false
var incidental:=false
var expires:=0.0
var quiet_until:=0.0
var challenge_after:=0.0
var sound:WeakRef
var speaker_node:WeakRef
var next_local:=3.0

func stop(live):
	var source=sound.get_ref() if sound else null
	if is_instance_valid(source):
		Recorded.retire(source)
	if words!='' and live.message==words: live.until=live.clock
	if live.street.caption.text==words: live.street.caption.hide()
	sound=null
	speaker_node=null
	words=''
	owner=''
	danger=false
	incidental=false

func own(live,a:Dictionary,take=null,urgent:=false):
	owner=a.key
	speaker_node=weakref(a.node)
	words=live.message
	expires=live.until
	sound=weakref(take) if take else null
	danger=urgent
	incidental=false

func can_hail(live)->bool:
	# Arrival takes priority over a passing conversation, never over a
	# deliberate interaction, a lesson, a reward or an attack warning.
	if owner!='': return incidental and words==live.message
	if live.until>live.clock: return false
	if not live.street.chats.is_empty(): return true
	return not live.street.caption.visible and not (Audio.speaker and is_instance_valid(Audio.speaker.get_ref()))

func interrupt(live):
	if not danger and owner!='': stop(live)
	if not live.street.chats.is_empty(): live.street.stop(live.clock)
	# A work greeting has no actor callback. Leave actual alarms alone.
	var source=Audio.speaker.get_ref() if Audio.speaker else null
	if is_instance_valid(source) and source.get_parent()==live.field and not danger and not source.stream.resource_path.ends_with('.alarm.ogg'):
		Recorded.retire(source)

func tick(live,p:Vector3,threat:bool):
	if threat:
		quiet_until=live.clock+4
		interrupt(live)
	if owner=='': return
	var actor=speaker_node.get_ref()
	if not is_instance_valid(actor) or actor.is_queued_for_deletion() or live.clock>=expires or not actor.is_visible_in_tree() or p.distance_to(actor.global_position)>(25 if danger else 11) or (danger and words!=live.message):
		stop(live)
		return
	if sound and is_instance_valid(sound.get_ref()): sound.get_ref().global_position=actor.global_position+Vector3.UP
	if not danger:
		if live.world.player.captured(): live.street.show_line(words)
		else: stop(live)

func recent(live,token:String,remember:=false)->bool:
	var history=live.state.get('recent_speech')
	var id:=str(hash([token,live.world._day]))
	if history is Array and id in history: return true
	if remember:
		if not history is Array or history.size()>32: history=[]
		if history.size()==32: history.pop_front()
		history.append(id)
		live.state.recent_speech=history
		live.mana_dirty=true
	return false

func greet(live,kind:String,node:Node3D)->String:
	interrupt(live)
	if danger or not GREET.has(kind): return ''
	var take=Audio.emit(live.field,'voice.'+kind+'.greet',node.global_position+Vector3.UP,10)
	return GREET[kind] if take else ''

func farewell(live,kind:String,key:String,node):
	if owner!='' or not FAREWELL.has(kind) or not is_instance_valid(node): return
	if not node.is_visible_in_tree() or live.is_queued_for_deletion(): return
	if not is_instance_valid(live.field) or not live.field.is_inside_tree() or not is_instance_valid(live.world.player): return
	if live.clock<live.until or live.clock<quiet_until or live.world.player.global_position.distance_to(node.global_position)>4: return
	var take=Audio.emit(live.field,'voice.'+kind+'.farewell',node.global_position+Vector3.UP,14)
	if not take: return
	live.say(kind.capitalize()+': '+FAREWELL[kind])
	live.until=live.clock+maxf(3,take.stream.get_length()+.4)
	own(live,{key=key,node=node},take)
	incidental=true

func work(live,a:Dictionary,take):
	if not WORK.has(a.kind): return
	live.say(Court.display_role(a)+': '+WORK[a.kind])
	live.until=live.clock+maxf(3.0,take.stream.get_length()+.4)
	own(live,a,take)
	incidental=true
	a.rumour_after=live.clock+30
	next_local=live.clock+16

# Keep caption ownership even on a bank miss, a muted bus or a busy mixer.
func deliver(live,a:Dictionary,event:String,role:String,line:String,urgent:=false):
	var take=Recorded.speak(live.field,event,role,line,a.node.global_position+Vector3.UP)
	if take: live.until=maxf(live.until,live.clock+take.stream.get_length()+.4)
	own(live,a,take,urgent)

func local(live,a:Dictionary,line:String):
	var role:=Court.display_role(a)
	recent(live,line,true)
	live.say(role+': '+line)
	live.until=live.clock+clampf(line.length()*.07,3.6,6)
	deliver(live,a,'local',role,line)
	a.talk_after=live.until
	a.rumour_after=live.clock+30
	next_local=live.clock+16
	if a.group=='citizen' and not a.watch: a.pause=maxf(a.pause,live.until)
	a.next_vocal=maxf(a.get('next_vocal',0),a.rumour_after)

func ask(live,a:Dictionary)->bool:
	if not live.world is WorldRoot: return false
	if danger or live.clock<a.get('talk_after',0): return true
	if live.clock<a.get('rumour_after',0) or (Audio.speaker and is_instance_valid(Audio.speaker.get_ref())): return false
	var line:=Rumours.choose(live,a,false)
	if line=='' or recent(live,line): return false
	local(live,a,line)
	return true

func nearby(live,p:Vector3):
	if live.clock<next_local or live.clock<quiet_until or owner!='' or live.clock<live.until: return
	if not live.street.chats.is_empty() or live.street.caption.visible or (Audio.speaker and is_instance_valid(Audio.speaker.get_ref())): return
	next_local=live.clock+1.25
	var best:=8.0
	var speaker:Dictionary
	var choice:=''
	for a in live.actors.values():
		if a.group not in ['town','citizen'] or a.get('sleeping',false) or not a.node.is_visible_in_tree(): continue
		var dist:float=a.node.position.distance_to(p)
		if dist>=best or live.clock<a.get('rumour_after',0) or live.clock<a.get('talk_after',0): continue
		if live.alarms.get(a.village,0)>live.clock or not live.street.audible(live,a,p): continue
		var line:=Rumours.choose(live,a,true)
		if line=='' or recent(live,line): continue
		best=dist
		speaker=a
		choice=line
	if choice!='':
		local(live,speaker,choice)
		incidental=true

func hurt(live,a,at:Vector3)->bool:
	if not HURT.has(a.sound) or owner!='' or live.clock<challenge_after: return false
	# A reply to a counterblow may share the damage line, never replace it.
	var damage:String=live.message if live.until>live.clock else ''
	if damage!='' and not damage.ends_with(' HP'): return false
	var ear:Vector3=live.world.player.global_position
	if at.distance_to(ear)>16 or not live.unobstructed(at,ear): return false
	var take=Audio.emit(live.field,'voice.'+a.sound+'.hurt',at,9)
	if not take: return false
	live.say(('' if damage=='' else damage+'   •   ')+a.title+': '+HURT[a.sound])
	own(live,a,take,true)
	return true

func defend(live,a,foe):
	if danger or live.clock<challenge_after or a.get('sleeping',false) or not a.node.visible: return
	if foe.has('writ') or foe.get('drilled',false) or foe.group=='boss': return
	var at:Vector3=a.node.position+Vector3.UP
	var ear:Vector3=live.world.player.global_position
	if ear.distance_to(at)>8 or not live.unobstructed(ear,at) or not live.unobstructed(at,foe.node.position+Vector3.UP): return
	interrupt(live)
	if live.until>live.clock: return
	var line:='Get behind me. I’ll take the first blow.'
	if a.get('ranged',false): line='Mind the line of fire!'
	elif foe.kind=='giant_spider': line='Watch those legs! It’ll come round the side.'
	elif foe.kind in ['witch','sorcerer','necromancer']: line='Break their sight! Get behind stone.'
	elif foe.kind=='bandit': line='Steel in the street! Inside, all of you!'
	challenge_after=live.clock+12
	live.say(Court.display_role(a)+': '+line)
	own(live,a,null,true)

func alarm(live,a):
	if live.clock<a.get('alarm_after',0): return
	a.alarm_after=live.clock+8
	interrupt(live)
	if danger: stop(live)
	var role:=Court.display_role(a)
	var line:='Watch! Over here, quickly!'
	var take=null
	# Do not give the King, a household or a child the generic villager voice.
	if a.group=='town' and ALARM.has(a.kind):
		line=ALARM[a.kind]
		take=Audio.emit(live.field,'voice.'+a.kind+'.alarm',a.node.position+Vector3.UP,8)
	elif a.get('watch',false): line='Back away from them. Now.'
	elif role=='King': line='Guards! Clear the hall!'
	live.say(role+': '+line)
	own(live,a,take,true)

func challenge(live,a,player:Vector3):
	var pos:Vector3=a.node.position
	if pos.distance_to(player)>24 or not a.node.visible or live.world._inventory.is_creative(): return
	if not live.unobstructed(pos+Vector3.UP,player+Vector3.UP): return
	interrupt(live)
	if a.get('drilled',false) or a.get('camp_alert',false): return # One warning owns the whole pack.
	# A rapid return with both seals lit can leave the entry hint on screen.
	if a.group=='boss' and a.key.begins_with('vault/') and live.message==live.writs.field.Vault.ARRIVAL:
		live.until=live.clock
	var line:=''
	var voiced:=false
	if live.clock>=challenge_after and live.until<=live.clock and not recent(live,a.key):
		match a.kind:
			'bandit':
				line='You can pay the toll in steel.'
				for other in live.actors.values():
					if other.key!=a.key and other.kind=='bandit' and other.hp>0 and pos.distance_to(other.node.position)<7 and live.unobstructed(pos+Vector3.UP,other.node.position+Vector3.UP):
						line='Take the far side. I’ll keep them here.'
						break
			'witch': line='Keep still. I’m counting your bones.'
			'sorcerer': line='A little frost will seal that armour shut.'
			'dark_knight':
				if a.group=='boss': line='Who put a crown above my door?'
				elif a.has('writ'): line='By order of the steward. Put out those lights!'
				else: voiced=true
			'necromancer':
				if a.group=='boss': line='Walk softly. I’ve only just laid them down.'
				elif a.key.begins_with('vault/'): voiced=true
				else: line='Another name for my roll.'
			'ghost': voiced=true
	var take=null
	if voiced:
		line=DETECT[a.kind]
		take=Audio.emit(live.field,'voice.'+a.kind+'.detect',pos+Vector3.UP,12)
	elif line!='' and not recent(live,line):
		take=Recorded.speak(live.field,'challenge',a.kind,line,pos+Vector3.UP)
		if take: recent(live,line,true)
	if not voiced and not take and (not a.has('order_phase') or pos.distance_to(player)>5):
		# The point-blank Warden already has a timed attack warning.
		Recorded.effect(live,'detect',a.kind,pos+Vector3.UP,a.sound+'.detect',12)
	if line=='': return
	challenge_after=live.clock+7
	recent(live,a.key,true)
	live.say(a.title+': '+line)
	live.until=live.clock+3.2
	if take: live.until=maxf(live.until,live.clock+take.stream.get_length()+.4)
	own(live,a,take,true)

func phase(live,a):
	if owner!='': stop(live)
	interrupt(live)
	if a.order_phase==2:
		var line:String=OATH.get(a.kind,'The wax runs hot!')
		live.say(a.kind.capitalize()+': '+line+'  •  Leave ring!')
		deliver(live,a,'phase',a.kind,line,true)
		return
	live.say('Last oath • Watch the floor!')
	own(live,a,null,true)
