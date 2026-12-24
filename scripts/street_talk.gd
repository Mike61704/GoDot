extends RefCounted
# Street voices belong to their own exchanges. Audio.speaker is reserved for
# direct dialogue and warnings. Never hold streamed actor nodes between ticks.
const Audio=preload('res://scripts/play_audio.gd')
const Lines=preload('res://scripts/town_lines57.gd')
const Lane=preload('res://scripts/lane_voices.gd')
const Scale=preload('res://scripts/hud_scale.gd')

class Chat:
	var pair:=[]
	var words:=[]
	var beat:=0
	var who:=''
	var own:WeakRef
	var next:=0.0
	var lost_since:=-1.0
	var reacted:=false

	func sound(): return own.get_ref() if own else null

var chats:Array[Chat]=[]
var front:=Chat.new()
var caption:Label
var caption_view:=Vector2.ZERO
var rolls:={}
var scan:=0.0
var laugh_after:=0.0
var next:=0.0
# Existing interaction and caption callers see the foreground exchange.
var pair:Array:
	get: return front.pair
var words:Array:
	get: return front.words
var beat:int:
	get: return front.beat
var who:String:
	get: return front.who
var own:WeakRef:
	get: return front.own

func setup(canvas):
	caption=Label.new()
	caption.name='StreetConversation'
	canvas.add_child(caption)
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	caption.add_theme_color_override('font_color',Color('ffebbd'))
	caption.add_theme_constant_override('outline_size',4)
	var box:=StyleBoxFlat.new()
	box.bg_color=Color(.07,.04,.025,.83)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(6)
	caption.add_theme_stylebox_override('normal',box)
	caption.hide()

func _drop(chat:Chat,now):
	var source=chat.sound()
	if is_instance_valid(source):
		source.stop()
		source.remove_from_group('street_voice')
		source.remove_from_group('field_sound')
		source.queue_free()
	chats.erase(chat)
	next=now+4.0
	if chats.is_empty():
		front=Chat.new()
		caption.hide()

func stop(now):
	for chat in chats.duplicate(): _drop(chat,now)
	next=now+4.0

func _available(live,a)->bool:
	return (a.group in ['town','citizen'] and is_instance_valid(a.node)
		and not a.node.is_queued_for_deletion()
		and live.alarms.get(a.village,0)<=live.clock and a.get('talk_after',0)<=live.clock)

func _awake(a)->bool:
	return a.node.visible and not a.get('sleeping',false)

func close_enough(live,a,p)->bool:
	return _available(live,a) and _awake(a) and a.node.position.distance_squared_to(p)<90

func audible(live,a,p)->bool:
	return live.unobstructed(p+Vector3.UP*1.45,a.node.position+Vector3.UP)

func role(a)->String:
	return preload('res://scripts/court_dialogue.gd').display_role(a)

func topic(a,b)->String:
	if role(a)=='Child' or role(b)=='Child':
		return 'trouble' if 'trouble' in [a.get('social_topic'),b.get('social_topic')] or role(a)!=role(b) else 'play'
	for actor in [a,b]:
		if actor.get('social_topic','')!='': return actor.social_topic
		if actor.get('agenda')=='meal': return 'meal'
		if actor.get('agenda')=='market': return 'shopping'
	return 'work' if a.group=='town' or b.group=='town' else 'friends'

func begin(live,p):
	if chats.size()>=2:return
	var chat:=Chat.new()
	var nearby=[]
	for a in live.actors.values():
		if not chats.is_empty() and a.key in chats[0].pair: continue
		if close_enough(live,a,p) and audible(live,a,p): nearby.append(a)
	var best:=INF
	for a in nearby:
		for b in nearby:
			if a.key==b.key or a.village!=b.village: continue
			var gap:float=a.node.position.distance_to(b.node.position)
			if gap>3.5 or gap<.25: continue
			var score:float=gap+a.node.position.distance_to(p)+b.node.position.distance_to(p)
			if a.get('social_partner')==b.key: score-=10
			if a.get('last_chat',-60)+25>live.clock: score+=15
			if score<best and live.unobstructed(a.node.position+Vector3.UP,b.node.position+Vector3.UP):
				chat.pair=[a.key,b.key]
				best=score
	if chat.pair.is_empty(): return
	# Keep family voices on the same side of paired exchanges as direct talk.
	if role(live.actors[chat.pair[0]])=='Neighbor' or role(live.actors[chat.pair[1]])=='Parent': chat.pair.reverse()
	var first=live.actors[chat.pair[0]]
	var second=live.actors[chat.pair[1]]
	var subject:=topic(first,second)
	var roll:int=rolls.get(subject,posmod(first.key.hash(),100))
	rolls[subject]=roll+1
	chat.words=Lines.exchange(role(first),role(second),subject,roll)
	if live.world is WorldRoot and subject=='play' and role(first)=='Child' and role(second)=='Child':
		var order:Dictionary=live.writs.active(live).get('royal/beacons',{})
		if order.get('town')==first.village and not live.speech.recent(live,'play/writ',true):
			chat.words=['You be the King. I’ll bring the writ.', 'What’s it say?', 'You owe me three apples and a horse.']
	chats.append(chat)
	first.last_chat=live.clock
	second.last_chat=live.clock
	if chats.size()==1:front=chat

func _advance(live,chat:Chat,p):
	var a=live.actors[chat.pair[0]]
	var b=live.actors[chat.pair[1]]
	# Let a take finish even when the simulation clock outruns the mixer.
	if is_instance_valid(chat.sound()):return
	# A silent visual response to selected final jokes, never an extra voice.
	if chat.beat==3 and not chat.reacted and (chat.own or live.clock>=chat.next):
		chat.reacted=true
		if (_awake(a) and _awake(b) and live.clock>=laugh_after and Lane.INDEX.get(chat.words.back()) in [210,213,219,228,255,270,273,276,303,309,327,330]
			and a.node.position.distance_to(b.node.position)<=4.5 and live.unobstructed(a.node.position+Vector3.UP,b.node.position+Vector3.UP)):
			b.react_until=live.clock+1.2
			b.reaction='laugh'
			laugh_after=live.clock+28
	if live.clock<chat.next:return
	if chat.beat>=chat.words.size():
		_drop(chat,live.clock)
		return
	if not _in_contact(live,a,b,p):
		if chat.lost_since<0:chat.lost_since=live.clock
		if live.clock-chat.lost_since>1.25:_drop(chat,live.clock)
		return
	chat.lost_since=-1
	chat.who=chat.pair[chat.beat%2]
	var line:String=chat.words[chat.beat]
	var sound=Lane.speak(live,live.actors[chat.who],line,true)
	chat.next=live.clock+clampf(line.length()*.062,2.6,4.8)
	chat.own=weakref(sound) if sound else null
	if sound:
		chat.next=maxf(chat.next,live.clock+sound.stream.get_length()+.28)
	chat.beat+=1

func tick(live,p:Vector3,blocked:bool):
	if blocked or (Audio.speaker and is_instance_valid(Audio.speaker.get_ref())):
		if not chats.is_empty():stop(live.clock)
		return
	var changed:=false
	for chat in chats.duplicate():
		for key in chat.pair:
			if not live.actors.has(key) or not _available(live,live.actors[key]):
				_drop(chat,live.clock)
				changed=true
				break
	if live.clock<scan and not changed:return
	scan=live.clock+.25
	if chats.size()<2 and live.clock>=next and live.until<=live.clock:
		begin(live,p)
		next=live.clock+.9
	for chat in chats.duplicate():_advance(live,chat,p)
	if chats.is_empty():return
	var best:=INF
	var selected:Chat
	for chat in chats:
		if chat.beat==0 or chat.lost_since>=0:continue
		var source=chat.sound()
		# A null owner means text-only; an expired weak reference means a finished take.
		if chat.own and (not is_instance_valid(source) or not source.playing):continue
		var actor=live.actors[chat.who]
		var pos:Vector3=actor.node.position
		if source and _awake(actor):source.global_position=pos+Vector3.UP
		if not _in_contact(live,live.actors[chat.pair[0]],live.actors[chat.pair[1]],p):continue
		var distance:=p.distance_to(pos)
		if distance<best:
			selected=chat
			best=distance
	for chat in chats:
		var source=chat.sound()
		if is_instance_valid(source):
			source.volume_db=-4 if chat==selected else -14
			source.max_db=source.volume_db
	# Keep pair populated for interaction cancellation during gaps between takes.
	front=selected if selected else chats[0]
	if selected:_show_caption(live.actors[who])
	else:caption.hide()

func _in_contact(live,a,b,p)->bool:
	return (_awake(a) and _awake(b)
		and a.node.position.distance_to(p)<=11 and b.node.position.distance_to(p)<=11
		and a.node.position.distance_to(b.node.position)<=4.5
		and audible(live,a,p) and audible(live,b,p))

func _show_caption(actor):
	show_line(role(actor)+'  ·  '+words[beat-1])

func show_line(text:String):
	var screen:=caption.get_viewport_rect().size
	if caption.visible and caption.text==text and screen==caption_view: return
	caption_view=screen
	# Reserve both HUD wings, even when the stats dock under the clock.
	var map:=minf(172*Scale.factor('hud/minimap',screen),minf(screen.y*.34,screen.x*.27))
	caption.offset_left=maxf(-330,map+20-screen.x*.5)
	caption.offset_right=minf(330,screen.x*.5-20-254*Scale.stats(screen))
	caption.offset_top=maxf(Scale.status_top(screen),minf(screen.y*.17,165))
	caption.offset_bottom=caption.offset_top+1
	caption.add_theme_constant_override('line_spacing',0)
	caption.add_theme_font_size_override('font_size',clampi(int(screen.y/40),13,22))
	caption.text=text
	caption.show()
