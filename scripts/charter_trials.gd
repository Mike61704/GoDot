extends RefCounted
## A writ owns the stations and earned steps. The moving lens and any
## unfinished concentration belong to its disposable field scene.
const S=preload('res://scripts/writ_sites.gd')
const P=preload('res://scripts/writ_props.gd')
const H=preload('res://scripts/hollow_props.gd')
const Foes=preload('res://scripts/writ_foes.gd')
const END=4
const BOOK={
	'trial0a': {title='One coal for the winter',field='trial',gold=48,xp=100,needs=[],
		story='The night watch has a lamp that burns for a year. Its last coal went out this morning.',
		clue='Learn Flame Fan in the Grimoire. Aim it at the amber glass, then catch the spark.',
		ending='The watch will see the first snow by your light.'},
	'trial0b': {title='The orchard sleeps',field='trial',gold=52,xp=105,needs=[],
		story='Our bees hover over bare twigs. A sleeping spell still clings to the blossom in the nursery glass.',
		clue='Learn Sanctuary in the Grimoire. Cast by the green prism, then keep watch over the water.',
		ending='The bees were on the flowers before I could open the gate.'},
	'trial1a': {title='A mirror for the ferryman',field='trial',gold=96,xp=195,needs=[],
		story='Fog has cost the ferryman his landing light. His mirror must take a skin of ice before it will hold a flame.',
		clue='Learn Frost Nova and Flame Fan in the Grimoire. Freeze the blue prism first. Save the fire for your return.',
		ending='We saw the ferry flash twice from the far bank. The crossing is open.'},
	'trial1b': {title='The iron rain',field='trial',gold=105,xp=215,needs=[],
		story='A storm of iron filings ruined the herb beds. It takes a suit of living mail to draw out the last splinter.',
		clue='Learn Bound Armor and Sanctuary in the Grimoire. Arm at the prism, then catch the last spark.',
		ending='No more iron in the mint. The infirmary can brew its tea again.'},
	'trial2a': {title='The thorn gate',field='trial',gold=185,xp=390,item=664,needs=[],
		story='Two voices in the hedge have learned the names of our novices. Mark the gate so neither can follow you home.',
		clue='Learn Rune Trap and Sanctuary in the Grimoire. Aim down at the marked tile. Breaking the circle brings two foes.',
		ending='At dawn the hedge asked my name. This time it waited for an answer.'},
	'trial2b': {title='A furnace gone cold',field='trial',gold=198,xp=410,item=664,needs=[],
		story='The smith drew a bar of ice from a red furnace. Something in the coals is drinking the heat.',
		clue='Learn Frost Nova and Flame Fan in the Grimoire. Freeze the first prism. Fire at the second will flush out two foes.',
		ending='The smith sent back the first warm horseshoe, with every nail hole punched clean.'},
	'trial3a': {title='The two mouths of winter',field='trial',gold=385,xp=810,item=665,needs=[],
		story='The bell at the pass has two mouths. One cries fire, the other ice. Riders turn back at the sound.',
		clue='Learn Bound Armor, Flame Fan and Frost Nova in the Grimoire. Arm at the prism. Two foes will answer the bell.',
		ending='A rider crossed the pass this morning. She heard nothing but hoofbeats.'},
	'trial3b': {title='The fifth wind',field='trial',gold=410,xp=850,item=665,needs=[],
		story='Four winds turn the mill. A fifth turns the stones backwards and calls the dead to feed them.',
		clue='Learn Sanctuary and Rune Trap in the Grimoire. Bless the green prism. Expect two foes at the last wind.',
		ending='The miller came by with a loaf. No grit, no ashes, just rye.'},
}
const STEPS={
	'trial0a':['fire','catch','still','lamp'],
	'trial0b':['ward','still','runes','bloom'],
	'trial1a':['frost','runes','catch','fire'],
	'trial1b':['armor','catch','ward','still'],
	'trial2a':['trap','runes','fight','ward'],
	'trial2b':['frost','fire','fight','catch'],
	'trial3a':['armor','weave','fight','still'],
	'trial3b':['ward','runes','fight','trap'],
}
const CIRCUIT={'trial0b':'NS','trial1a':'WNE','trial2a':'ENWS','trial3b':'SENWS'}
const PADS={'N':Vector3.FORWARD,'E':Vector3.RIGHT,'S':Vector3.BACK,'W':Vector3.LEFT}
const SIDES={'N':'north','E':'east','S':'south','W':'west'}
const LABELS={
	'ward':'Grove','trap':'Rune','frost':'Ice','runes':'Winds','bloom':'Bloom',
	'weave':'Weave','armor':'Armor','fight':'Echoes','fire':'Prism',
	'catch':'Spark','still':'Focus','lamp':'Lamp','home':'Guild',
}

static func matching_tier(q:Dictionary) -> bool:
	return (q.get('tier') is int or q.get('tier') is float) and q.tier==int(q.kind[5])

static func prepare(live,q:Dictionary) -> Array:
	if not BOOK.has(q.kind): return []
	if not q.has('tier'): q.tier=int(q.kind[5])
	if not matching_tier(q): return []
	if q.tier>=2: q.slain=[false,false]
	if q.kind=='trial3a' or CIRCUIT.has(q.kind): q.beat=0
	var a:=seek(live,q,S.pos(q.origin),40,78,0)
	if a==Vector3.INF: return []
	var b:=seek(live,q,a,16,42,1)
	return [] if b==Vector3.INF else [S.pack(a),S.pack(b)]

# Keep battle outside the home keep, market and guild street. Filter live
# columns before probing for physical furniture; never stream for an offer.
static func seek(live,q:Dictionary,center:Vector3,inner:int,outer:int,index:int,avoid:=Vector3.INF) -> Vector3:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash([live.gen._seed,q.id,index,q.stage,center])
	var origin:=S.pos(q.origin)
	var cell:=S.region(origin)
	var site:Dictionary=live.Sites.plan(live.gen,cell.x,cell.y)
	var town:=Vector3(site.center)+Vector3(cell.x*256+.5,1,cell.y*256+.5)
	for attempt in 720:
		var d:=Vector2.RIGHT.rotated(rng.randf_range(0,TAU))*rng.randf_range(inner,outer)
		var x:=floori(center.x+d.x)
		var z:=floori(center.z+d.y)
		if Rect2(-45,-67,94,110).has_point(Vector2(x+.5-town.x,z+.5-town.z)): continue
		var h:int=live.ground(x,z)
		if h<1: continue
		var at:=Vector3(x+.5,h,z+.5)
		if S.region(at)!=cell or at.distance_to(avoid)<10 or at.distance_to(origin)<34: continue
		if open(live,at,q,index) and S.available(live,at,q.id): return at
	return Vector3.INF

# A non-solid plant can still prevent Rune Trap from finding a top face.
# Keep each marked tile on resident ground with room to stand on it.
static func open(live,at:Vector3,q:Dictionary,index:int) -> bool:
	if not S.diggable(live,at): return false
	for off:Vector3 in PADS.values():
		var p:=at+off
		var c:=Vector3i(p.floor())
		if S.region(p)!=S.region(at): return false
		var marked:bool=index==1 and (CIRCUIT.has(q.kind) or (q.kind=='trial3a' and off.x!=0))
		if index==0 and off==Vector3.BACK and 'trap' in STEPS[q.kind]: marked=true
		if marked and live.world.get_block_world(c.x,c.y,c.z)!=Blocks.Id.AIR: return false
		if not S.free_space(live,p,.41): return false
	return true

static func repair(live,q:Dictionary) -> Array:
	var at:=S.pos(q.target)
	var index:=station(q,q.stage)
	if open(live,at,q,index): return []
	var route:Array=q.route.duplicate(true)
	var p:=seek(live,q,at,5,32,index,S.pos(route[1-index]))
	if p==Vector3.INF: return []
	route[index]=S.pack(p)
	return route

static func action(q:Dictionary) -> String:
	return STEPS[q.kind][int(q.stage)] if q.stage<END else 'home'

static func station(q:Dictionary,stage:int) -> int:
	if q.tier>=2 or q.kind=='trial1a': return 0 if stage==0 or stage==3 else 1
	return 0 if stage<2 else 1

static func destination(q:Dictionary,stage:int) -> Array:
	return q.origin if stage==END else q.route[station(q,stage)]

static func valid(q:Dictionary) -> bool:
	if not BOOK.has(q.get('kind')) or not matching_tier(q): return false
	if not q.get('target') is Array: return false
	if q.stage<0 or q.stage!=floorf(q.stage) or q.get('target')!=destination(q,q.stage): return false
	var origin:=S.pos(q.origin)
	if S.pos(q.route[0]).distance_to(S.pos(q.route[1]))<10: return false
	for point in q.route:
		var p:=S.pos(point)
		if not p.is_finite() or p.y<1 or p.y>=WorldGen.REGION_HEIGHT: return false
		if p!=p.floor()+S.CENTER or S.region(p)!=S.region(origin): return false
		if p.distance_to(origin)<34: return false
	if q.tier>=2:
		if not q.get('slain') is Array or q.slain.size()!=2: return false
		for dead in q.slain:
			if not dead is bool or (dead and q.stage<2): return false
		if (q.stage>=3)!=(q.slain.count(true)==2): return false
	if q.kind=='trial3a' or CIRCUIT.has(q.kind):
		if not (q.get('beat') is float or q.get('beat') is int) or not is_finite(q.beat): return false
		if q.beat!=floorf(q.beat) or q.beat<0: return false
		if action(q)=='weave': return q.beat<2
		if action(q)=='runes': return q.beat<CIRCUIT[q.kind].length()
		return q.beat==0
	return true

static func weave(q:Dictionary) -> String:
	return 'From west: aim Flame Fan at prism' if q.beat==0 else 'From east: Frost Nova • Expect battle'

static func label(q:Dictionary) -> String:
	return LABELS[action(q)]

static func objective(q:Dictionary) -> String:
	match action(q):
		'ward': return 'Cast Sanctuary by the green prism'
		'trap': return 'Place Rune Trap on the marked tile'
		'frost': return 'Cast Frost Nova by the blue prism'
		'bloom': return 'Lift the spell from the blossom'
		'runes':
			var code:String=CIRCUIT[q.kind]
			var warning:=' • Battle!' if q.tier>=2 and q.beat==code.length()-1 else ''
			return 'Wind %d/%d • Stand on %s tile'%[q.beat+1,code.length(),SIDES[code[int(q.beat)]]]+warning
		'armor': return 'Cast Bound Armor by the prism'
		'weave': return weave(q)
		'fight': return 'Wound and defeat both echoes   %d / 2'%q.slain.count(true)
		'fire': return 'Aim Flame Fan at the prism'+(' • Battle!' if q.tier>=2 else '')
		'catch': return 'Catch the spark between the brass jaws'
		'still': return 'Focus at the font • Stand still for 3s'
		'lamp': return 'Light the watch lamp'
	return 'Report to the Mages Guild'

static func clue(q:Dictionary) -> String:
	if q.stage>0 and action(q)=='ward': return 'Stand beside the green prism. Cast Sanctuary from your Grimoire to seal it.'
	if q.stage==3 and action(q)=='fire': return 'Return to the frozen mirror. Aim Flame Fan at its heart to set the light.'
	match action(q):
		'runes':
			var danger:=' Ready for battle.' if q.tier>=2 else ''
			return 'Winds: %s. Stand on each compass tile and Interact. Follow the lit diamond. A wrong step resets the circle.'%CIRCUIT[q.kind]+danger
		'trap': return 'Grimoire: Rune Trap. Look down at the glowing tile one pace south of the plinth and cast from beside it.'
		'bloom': return 'The pattern of spring is complete. Interact with the flower to lift the sleeping spell.'
		'home': return BOOK[q.kind].ending
		'weave': return 'Stand on the lit tile a pace west and aim Flame Fan at the prism. Cross to the east tile and cast Frost Nova. Prepare to fight.'
		'fight': return 'Hit each echo yourself. Allies can finish the fight. If the echoes slip away, return to the broken seal.'
		'catch': return 'Watch the spark rise and fall. Interact when it passes between the gold bands. Missed? Wait for the next pass.'
		'still': return 'Interact once by the font. Stay still until all three drops rise. Moving or taking a blow breaks your focus.'
		'lamp': return 'The coal is cool enough to touch. Interact to trim the wick and pass the spark to the lamp.'
	return BOOK[q.kind].clue

static func advance(field,live,q:Dictionary,committed:=false) -> void:
	var next:=q.duplicate()
	next.stage+=1
	var at:=S.pos(destination(q,next.stage))
	var lead:='Follow the marker • ' if at!=S.pos(q.target) and next.stage<END else ''
	field.advance(live,q,at,lead+objective(next),committed)

static func near(live,p:Vector3,at:Vector3) -> bool:
	return p.distance_to(at)<=2.75 and live.world.regions.get(S.region(at)) is Dictionary \
		and live.unobstructed(p+Vector3.UP*1.5,at+Vector3.UP*1.2)

# Only after the regular spell service accepted the cast and debited mana.
static func cast(field,live,key:String) -> void:
	if field.scenes.is_empty() or not live.world._inv_loaded: return
	var player=live.world.player
	var p:Vector3=player.global_position-Vector3.UP*.85
	for q in live.writs.active(live).values():
		if q.get('field')!='trial' or not field.scenes.has(q.id): continue
		var at:=S.pos(q.target)
		if not near(live,p,at): continue
		var step:=action(q)
		if step=='weave':
			if key!=('fire' if q.beat==0 else 'frost'): continue
			var pad:=Vector3.LEFT if q.beat==0 else Vector3.RIGHT
			if p.distance_to(at+pad)>.8:
				live.say('Stand on the lit tile • '+weave(q))
				return
		elif step!=key: continue
		if key=='fire':
			var eye:Camera3D=player.get_node('Camera3D')
			if -eye.global_basis.z.dot(eye.global_position.direction_to(at+Vector3.UP*1.2))<cos(live.school_magic.FAN_ANGLE):
				live.say('Face the prism before casting Flame Fan')
				return
		if key=='trap':
			var rune:Node3D=live.bound_magic.rune
			if not is_instance_valid(rune) or rune.global_position.distance_to(at+Vector3.BACK)>.1:
				live.say('Aim down at the tile south of the rune stand')
				return
		if step=='weave': light(field,live,q,true,true)
		else: advance(field,live,q,true)
		return

static func light(field,live,q:Dictionary,correct:bool,committed:=false) -> void:
	var prior:int=q.beat
	var length:int=2 if action(q)=='weave' else CIRCUIT[q.kind].length()
	q.beat=prior+1 if correct else 0
	if q.beat==length:
		var old:int=q.stage
		q.beat=0
		advance(field,live,q,committed)
		if q.stage==old: q.beat=prior
		return
	var saved:bool=live.try_save()
	if not saved and not committed:
		q.beat=prior
		live.say('Could not save • Touch the tile again')
		return
	if not saved: live.mana_dirty=true
	field.clear(live,q.id)
	field.sync(live,q,live.world.player.global_position)
	if not committed and correct: live.Audio.emit(live.field,'ui.select',S.pos(q.target),.48)
	live.say(('' if correct else 'Circle broken • ')+objective(q)+('' if saved else ' • Save pending'))

# The credited kill is saved by LivingWorld.hit. Retire only the prop here;
# the caller still owns the dying actor's fall and dictionary removal.
static func defeated(field,live,q:Dictionary) -> void:
	if q.slain.has(false):
		live.say('One echo left • Wound it yourself')
		return
	q.stage=3
	q.target=destination(q,3).duplicate()
	if field.scenes.has(q.id):
		field.scenes[q.id].queue_free()
		field.scenes.erase(q.id)
	field.next_scan=0
	live.say('Silence • Follow the marker • '+objective(q))

static func ambush(field,live,q:Dictionary,p:Vector3) -> void:
	var at:=S.pos(q.target)
	if p.distance_to(at)>30:
		Foes.clear(live,q.id)
		return
	if p.distance_to(at)>12: return
	var warn:=false
	for i in 2:
		var key:=Foes.key(q.id,i)
		if q.slain[i] or live.actors.has(key): continue
		var side:=Vector3.LEFT if i==0 else Vector3.RIGHT
		var other:Dictionary=live.actors.get(Foes.key(q.id,1-i),{})
		# Every new meadow has four open shoulders. Prefer the outer line
		# for warning distance, but don't strand a pursuer behind a wall.
		for delta:Vector3 in [side*4,side*3,side*2,Vector3.FORWARD*2,Vector3.BACK*2,side,Vector3.FORWARD,Vector3.BACK,-side]:
			var spawn:=at+delta
			if p.distance_to(spawn)<1.4 or not live.unobstructed(at+Vector3.UP,spawn+Vector3.UP): continue
			if not other.is_empty() and other.node.position.distance_to(spawn)<.95: continue
			field.spawn_trial_foe(live,q,spawn,i)
			if not live.actors.has(key): continue
			live.actors[key].stagger_until=live.clock+1.75
			live.actors[key].attack=live.clock+2.1
			warn=true
			break
	if warn:
		live.Audio.emit(live.field,'combat.warning',at+Vector3.UP,.45)
		live.say('The seal breaks! • Wound each echo yourself')

# Use the same phase for motion, prompt and the actual catch.
static func offset(live) -> float:
	return .405*sin(live.clock*1.2)

static func hint(field,live,q:Dictionary,p:Vector3,use:bool,bind:String) -> String:
	var root:Node3D=field.scenes[q.id]
	match action(q):
		'runes':
			var target:String=CIRCUIT[q.kind][int(q.beat)]
			for side in PADS:
				if p.distance_to(root.position+PADS[side])>.71: continue
				var prompt:=bind+'   Touch '+str(SIDES[side])+' • '+objective(q)
				if use: light(field,live,q,side==target)
				return prompt
			return objective(q)
		'catch':
			if absf(offset(live))>.19:
				if use:
					live.say('Missed • Wait for the gap')
					live.until=live.clock+.45
				return 'Wait for the spark to cross the bands'
			if use: advance(field,live,q)
			return bind+'   Catch now!'
		'still':
			if root.has_meta('focus'):
				return 'Hold still • %.1f s'%maxf(0,root.get_meta('focus').finish-live.clock)
			if use:
				root.set_meta('focus',{start=live.world.player.global_position,finish=live.clock+3,hurt=live.hurt_until})
				live.until=live.clock
			return bind+'   Focus • Stand still for 3s'
		'lamp','bloom':
			var prompt:=bind+'   '+objective(q)
			if use:
				var before:=q.duplicate()
				advance(field,live,q)
				if q.stage==END: release(live,before)
			return prompt
	var spell:=action(q)
	if spell=='weave': spell='fire' if q.beat==0 else 'frost'
	if live.arcana.SPELLS.has(spell) and live.arcana.rank(live,spell)==0:
		var learn:String='Grimoire • Learn '+live.arcana.SPELLS[spell].name
		return learn+(' • Retrain at Archmage' if live.arcana.points(live)==0 else '')
	return objective(q)

static func tick(field,live,q:Dictionary,p:Vector3) -> void:
	var root:Node3D=field.scenes[q.id]
	if action(q)=='catch':
		root.get_node('Spark').position.y=1.4+offset(live)
	if not root.has_meta('focus'): return
	var hold:Dictionary=root.get_meta('focus')
	var left:float=hold.finish-live.clock
	var moved:bool=hold.start.distance_to(live.world.player.global_position)>.18
	var broken:bool=moved or hold.hurt!=live.hurt_until or live.world._inventory.is_creative() or not near(live,p,root.position)
	for i in 3:
		root.get_node('Drop%d'%i).position.y=.94 if broken else .94+(.14+i*.21)*clampf(2.9-left-i,0,1)
	if broken or left<=0:
		root.remove_meta('focus')
		if not broken: advance(field,live,q)
		elif live.health>0 and live.hurt_until==hold.hurt: live.say('Focus broken • Try again')

static func tile(root:Node3D,at:Vector3,tint:String,lit:bool) -> void:
	var plate:=H.group(root,at)
	P.block(plate,Vector3.UP*.02,Vector3(.8,.04,.8),H.IRON)
	P.block(plate,Vector3.UP*.046,Vector3(.67,.024,.67),H.COPPER if lit else P.OAK)
	P.block(plate,Vector3.UP*.064,Vector3(.55,.018,.55),H.IRON)
	if lit:
		H.shine(plate,Vector3.UP*.082,Vector3(.35,.024,.35),tint).rotation.y=PI/4
		P.block(plate,Vector3.UP*.102,Vector3(.16,.023,.16),H.IRON).rotation.y=PI/4
	else: P.block(plate,Vector3.UP*.082,Vector3(.18,.024,.18),P.BRASS)

# A transient after the successful checkpoint, never on reload or failure.
static func release(live,before:Dictionary) -> void:
	var echo:=H.group(live,S.pos(before.target))
	echo.name='TrialAfterglow'
	dress(echo,before,true)
	var fade:=echo.create_tween()
	fade.tween_interval(1.65)
	fade.tween_property(echo,'scale',Vector3.ONE*.01,.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade.tween_callback(echo.queue_free)

static func dress(root:Node3D,q:Dictionary,released:=false) -> void:
	var step:=action(q)
	var tint:=H.HONEY
	if step in ['still','frost'] or (step=='weave' and q.beat==1): tint=H.SKY
	elif step in ['ward','bloom']: tint='5cda76'
	elif step in ['trap','armor']: tint='c884ff'
	elif step=='fight': tint='ff5533'
	P.block(root,Vector3.UP*.11,Vector3(.83,.22,.83),H.IRON)
	P.block(root,Vector3.UP*.49,Vector3(.39,.62,.39),P.OAK)
	for y in [.26,.71]: P.block(root,Vector3.UP*y,Vector3(.45,.08,.45),H.COPPER)
	P.block(root,Vector3.UP*.83,Vector3(.74,.12,.74),H.IRON)
	if step!='lamp' or released: H.light(root,1.28,tint,4 if released else 3)
	if step=='weave':
		tile(root,Vector3.LEFT,H.HONEY,q.beat==0)
		tile(root,Vector3.RIGHT,H.SKY,q.beat==1)
	elif step=='runes':
		var target:String=CIRCUIT[q.kind][int(q.beat)]
		for side in PADS: tile(root,PADS[side],tint,side==target)
	elif step=='trap': tile(root,Vector3.BACK,tint,true)
	if step=='bloom':
		P.block(root,Vector3.UP*1.06,Vector3(.065,.37,.065),'488857')
		for side:Vector3 in PADS.values():
			P.block(root,Vector3.UP*1.24+side*.19,Vector3.ONE*.21,'ec679a')
			P.block(root,Vector3.UP*1.38+side*.24,Vector3.ONE*.128,'ffc8b9')
		H.shine(root,Vector3.UP*1.35,Vector3.ONE*.21,H.HONEY)
		if released:
			for side:Vector3 in PADS.values():
				var seed:=H.shine(root,Vector3.UP*1.38,Vector3.ONE*.09,'ffdb98')
				seed.create_tween().tween_property(seed,'position',Vector3.UP*2.55+side*.87,1.45)
	elif step=='still':
		P.block(root,Vector3.UP*.898,Vector3(.59,.025,.59),'30809e')
		for i in 3:
			var drop:=H.shine(root,Vector3.UP*.94,Vector3.ONE*.104,tint)
			drop.name='Drop%d'%i
			drop.rotation.z=PI/4
	elif step=='fight':
		for s in [-1,1]:
			H.shine(root,Vector3(s*.19,1.15,0),Vector3(.12,.45,.12),'f33530').rotation.z=-s*.35
	elif step=='runes':
		var pointer:=H.group(root,Vector3.UP*1.16)
		var dir:Vector3=PADS[CIRCUIT[q.kind][int(q.beat)]]
		pointer.rotation.y=atan2(dir.x,dir.z)
		P.block(pointer,Vector3.ZERO,Vector3(.18,.17,.71),P.BRASS)
		for i in 3: H.shine(pointer,Vector3(0,0,.23+.1*i),Vector3(.48-.17*i,.19,.11),tint)
	elif step=='catch':
		H.shine(root,Vector3.UP*1.4,Vector3.ONE*.18,tint).name='Spark'
	elif step=='lamp':
		P.block(root,Vector3.UP*1.24,Vector3(.45,.65,.45),'993b22')
		if released: H.shine(root,Vector3.UP*1.24,Vector3(.47,.33,.47),tint)
		else: P.block(root,Vector3.UP*1.24,Vector3(.47,.33,.47),'4f6173')
		for s in [-1,1]:
			P.block(root,Vector3(s*.24,1.24,0),Vector3(.03,.38,.034),P.BRASS)
			P.block(root,Vector3(0,1.24,s*.24),Vector3(.034,.38,.03),P.BRASS)
		P.block(root,Vector3.UP*1.56,Vector3(.86,.1,.86),H.COPPER)
		P.block(root,Vector3.UP*1.66,Vector3(.57,.11,.57),H.IRON)
		P.block(root,Vector3.UP*1.79,Vector3(.23,.16,.23),P.BRASS)
	else:
		var gem:=H.group(root,Vector3.UP*1.28)
		gem.rotation.z=PI/4
		P.block(gem,Vector3.ZERO,Vector3.ONE*.41,'622744')
		P.block(gem,Vector3.ZERO,Vector3.ONE*.35,'f86728').rotation.y=PI/4
		for i in 3:
			var axis:=Vector3.ZERO
			axis[i]=.31
			H.shine(gem,Vector3.ZERO,Vector3.ONE*.21+axis,tint)
	for x in [-1,1]:
		for z in [-1,1]:
			var side:=H.group(root,Vector3(x,0,z)*.32)
			var top:=1.93 if step=='catch' else (1.07 if step in ['still','runes','bloom'] else 1.54)
			P.block(side,Vector3.UP*(top+.83)*.5,Vector3(.09,top-.83,.09),H.COPPER)
			for y in [.9,top]: P.block(side,Vector3.UP*y,Vector3.ONE*.13,P.BRASS)
			if step=='catch':
				for y in [1.18,1.62]:
					P.block(side,Vector3(-x*.05,y,-z*.05),Vector3(.23,.065,.23),P.BRASS)
