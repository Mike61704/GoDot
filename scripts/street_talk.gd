extends RefCounted
# One conversation within earshot. Keep only keys across streaming boundaries.
const Audio=preload('res://scripts/play_audio.gd')
const Lines=preload('res://scripts/town_lines57.gd')
var caption:Label
var who:=''
var pair:=[]
var words:=[]
var beat:=0
var next:=0.0
var scan:=0.0
var rolls:={}
var own:WeakRef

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

func stop(now):
	if own and is_instance_valid(own.get_ref()):
		own.get_ref().stop()
		own.get_ref().queue_free()
	if own and Audio.speaker==own: Audio.speaker=null
	own=null
	pair.clear()
	who=''
	caption.hide()
	next=now+4.0

func close_enough(live,a,p)->bool:
	return a.group in ['town','citizen'] and a.node.visible and not a.get('sleeping',false) and a.node.position.distance_squared_to(p)<90 and live.alarms.get(a.village,0)<=live.clock and a.get('talk_after',0)<=live.clock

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
	var nearby=[]
	for a in live.actors.values():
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
				pair=[a.key,b.key]
				best=score
	if pair.is_empty(): return
	# Keep family voices on the same side of paired exchanges as direct talk.
	if role(live.actors[pair[0]])=='Neighbor' or role(live.actors[pair[1]])=='Parent': pair.reverse()
	var first=live.actors[pair[0]]
	var second=live.actors[pair[1]]
	var subject:=topic(first,second)
	var roll:int=rolls.get(subject,posmod(first.key.hash(),100))
	rolls[subject]=roll+1
	words=Lines.exchange(role(first),role(second),subject,roll)
	beat=0
	first.last_chat=live.clock
	second.last_chat=live.clock

func tick(live,p:Vector3,blocked:bool):
	if blocked or live.until>live.clock or (Audio.speaker and Audio.speaker!=own and is_instance_valid(Audio.speaker.get_ref())):
		if not pair.is_empty(): stop(live.clock)
		return
	for key in pair:
		if not live.actors.has(key) or not close_enough(live,live.actors[key],p):
			stop(live.clock)
			return
	if live.clock<scan:return
	scan=live.clock+.25
	if not pair.is_empty():
		var a=live.actors[pair[0]]
		var b=live.actors[pair[1]]
		if a.node.position.distance_to(b.node.position)>4.5 or not audible(live,a,p) or not audible(live,b,p):
			stop(live.clock)
			return
	if live.clock<next or (own and is_instance_valid(own.get_ref())):return
	if pair.is_empty():
		scan=live.clock+.85
		begin(live,p)
		if pair.is_empty():return
	if beat>=words.size():
		stop(live.clock)
		return
	who=pair[beat%2]
	var actor=live.actors[who]
	var screen=caption.get_viewport_rect().size
	var width:=minf(660,screen.x*.8)
	caption.offset_left=-width*.5
	caption.offset_right=width*.5
	caption.offset_top=clampf(screen.y*.17,72,165)
	caption.offset_bottom=caption.offset_top+1
	caption.add_theme_font_size_override('font_size',clampi(int(screen.y/40),14,22))
	caption.text=role(actor)+'  ·  '+words[beat]
	caption.show()
	next=live.clock+clampf(words[beat].length()*.062,2.6,4.8)
	var sound=preload('res://scripts/lane_voices.gd').speak(live,actor,words[beat])
	if sound:
		own=Audio.speaker
		next=maxf(next,live.clock+sound.stream.get_length()+.28)
	beat+=1
