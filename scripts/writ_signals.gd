extends RefCounted
## The journal keeps the whole code. A single pennant means the western pull;
## two mean the eastern pull. The answer relies on neither color nor hearing.
const S=preload('res://scripts/writ_sites.gd')
const P=preload('res://scripts/writ_props.gd')
const H=preload('res://scripts/hollow_props.gd')
const Foes=preload('res://scripts/writ_foes.gd')
const TYPES=['signal','wake','sting']

static func legendary(q:Dictionary) -> bool:
	return q.get('channel')=='board' and q.get('tier')==3 and q.field in ['signal','sting']

static func prepare(live,q:Dictionary) -> Array:
	if legendary(q): q.wave=1
	if q.field!='wake': q.slain=[false,false]
	if q.field!='sting':
		var roll:=hash([live.gen._seed,q.id])
		# Match the number types in a JSON-restored array (as with S.pack).
		q.code=[-1.0,1.0] if roll&1 else [1.0,-1.0]
		q.code.append(-1.0 if roll&2 else 1.0)
		if q.field=='signal': q.code.append(-1.0 if roll&4 else 1.0)
		q.beat=0
	return S.cache(live,q)

static func valid(q:Dictionary) -> bool:
	if legendary(q):
		if q.get('wave')!=1 and q.get('wave')!=2: return false
		if (q.stage<2 and q.wave!=1) or (q.stage>2 and q.wave!=2): return false
	if q.field!='wake':
		if not q.get('slain') is Array or q.slain.size()!=2: return false
		for dead in q.slain:
			if not dead is bool or (dead and q.stage<2): return false
		if (q.stage>=3)!=q.slain.all(func(dead): return dead): return false
	if q.field=='sting': return true
	if not q.get('code') is Array or q.code.size()!=(4 if q.field=='signal' else 3): return false
	for side in q.code:
		if not (side is int or side is float) or (side!=1 and side!=-1): return false
	if not (q.get('beat') is int or q.get('beat') is float) or not is_finite(q.beat): return false
	if q.beat!=floorf(q.beat) or q.beat<0 or q.beat>q.code.size() or (q.stage==0 and q.beat!=0): return false
	return (q.stage>=2)==(q.beat==q.code.size())

static func code(q:Dictionary) -> String:
	var parts:=PackedStringArray()
	for s in q.code: parts.append('I' if s==-1 else 'II')
	return '  /  '.join(parts)

static func label(q:Dictionary) -> String:
	if q.stage==2 and legendary(q): return 'Wave %d/2'%q.wave
	if q.field=='sting': return ['Bait','Flag','Tollmen','Papers'][int(q.stage)]
	if q.stage==1: return 'Signal %d/%d'%[q.beat,q.code.size()]
	return ['Orders','','Raiders','Reply'][int(q.stage)]

static func objective(q:Dictionary) -> String:
	if q.stage==2 and legendary(q): return 'Wave %d/2   •   Defeat the guard   %d / 2'%[q.wave,q.slain.count(true)]
	if q.stage==2: return 'Stop the ambush   %d / 2'%q.slain.count(true)
	if q.field=='sting': return ['Collect the decoy strongbox','Set the bait under the pennant','','Search the box for a toll warrant'][int(q.stage)]
	if q.stage==0: return 'Read the signal strip on the red pennant'
	if q.stage==1: return 'Send   %s      •      %d / %d'%[code(q),q.beat,q.code.size()]
	return 'Read the answering lights at the beacon'

static func clue(q:Dictionary) -> String:
	if q.stage==2: return 'Strike both attackers yourself. Allies can help once you draw blood. Return to the ambush site if you lose them.'
	if q.field=='sting': return ['Ysabel left a brass-bound box of lead slugs in the grass. Pick it up. There’s a false bottom.',
		'The collectors meet at a torn flag. Set the box down there and be ready for a fight.', '',
		'A seal pokes out from under the lead. Check the false bottom before you leave.'][int(q.stage)]
	if q.stage==0: return 'Look for the red pennant outside town. Read the notches on the strip pinned to the staff.'
	if q.stage==1: return 'Stand by a rope and Interact once per mark. I = west (one flag), II = east (two). A slip resets the tune.'+(' Expect a fight.' if q.field=='signal' else '')
	return 'A reply at last. Someone is signalling from below the ridge. Read the lanterns before the light goes out.'

static func dress(root:Node3D,q:Dictionary) -> void:
	if q.field=='sting':
		if q.stage!=1: P.coffer(root)
		if q.stage!=0: P.pennant(H.group(root,Vector3.LEFT*.5))
		return
	if q.stage==0:
		P.pennant(root)
		return
	# Oak yoke with weighted pulls. Repeat the number on both faces.
	for s in [-1,1]:
		var foot:=H.group(root,Vector3.RIGHT*s*.68)
		P.block(foot,Vector3.UP*.1,Vector3(.37,.2,.43),H.IRON)
		P.block(foot,Vector3.UP*1.05,Vector3(.15,2.1,.15),P.OAK)
		for y in [.28,1.63,2.06]: P.block(foot,Vector3.UP*y,Vector3(.19,.08,.18),H.COPPER)
		var tint:=H.HONEY if s==-1 else H.SKY
		var rope:=H.group(foot,Vector3.RIGHT*s*.34)
		P.block(rope,Vector3.UP*1.44,Vector3(.035,1.21,.035),P.LINEN)
		P.block(rope,Vector3.UP*.85,Vector3(.081,.24,.085),H.IRON)
		P.block(rope,Vector3.UP*.82,Vector3(.26,.066,.11),P.BRASS)
		for i in (1 if s==-1 else 2):
			# Repeat the count above the hand silhouette, on both approaches.
			var stripe:=Vector3(s*.26+i*.15,1.95,0)
			P.block(foot,stripe,Vector3(.085,.19,.19),tint)
			var pos:=Vector3(0,1.56-.27*i,0)
			P.block(foot,pos,Vector3(.27,.22,.17),tint)
			P.block(foot,pos+Vector3.DOWN*.12,Vector3(.17,.06,.17),tint)
		H.shine(foot,Vector3.UP*2.22,Vector3(.18,.24,.18),tint)
		P.block(foot,Vector3.UP*2.36,Vector3(.24,.06,.23),H.IRON)
	P.block(root,Vector3.UP*1.95,Vector3(2.29,.14,.17),P.OAK)
	P.block(root,Vector3.UP*1.71,Vector3(1.21,.32,.115),H.IRON)
	for i in q.code.size():
		var pos:=Vector3((i-(q.code.size()-1)*.5)*.27,1.71,0)
		if q.beat>i: H.shine(root,pos,Vector3(.16,.16,.13),H.HONEY if q.code[i]==-1 else H.SKY)
		else: P.block(root,pos,Vector3(.16,.16,.13),'675947')
	if q.stage>=2:
		H.light(root,2.15,H.HONEY,6)
		for i in 3: H.shine(root,Vector3(.11*(i-1),2.15,0),Vector3(.1,.68 if i==1 else .39,.15),H.HONEY)

static func ambush(live,q:Dictionary,p:Vector3) -> void:
	var at:=S.pos(q.route[1])
	if p.distance_to(at)>30:
		Foes.clear(live,q.id)
		return
	if p.distance_to(at)>12: return
	var call:=false
	for i in 2:
		if q.slain[i] or live.actors.has(Foes.key(q.id,i)): continue
		var side:=Vector3.RIGHT if i else Vector3.LEFT
		var other:Dictionary=live.actors.get(Foes.key(q.id,1-i),{})
		for offset:Vector3 in [side*4,side*3,side*2,side,Vector3.FORWARD,Vector3.BACK,-side]:
			var pos:=at+offset
			if p.distance_to(pos)<1.5: continue
			if not other.is_empty() and other.node.position.distance_to(pos)<.95: continue
			Foes.spawn(live,q,pos,'dark_knight' if q.field=='signal' or q.has('channel') else 'bandit',i)
			var a:Dictionary=live.actors.get(Foes.key(q.id,i),{})
			if a.is_empty(): continue
			a.erase('on_watch')
			a.stagger_until=live.clock+1.75
			a.attack=live.clock+2.1
			call=true
			break
	if call:
		live.Audio.emit(live.field,'combat.warning',at+Vector3.UP,.45)
		live.say('Under attack! • Strike each raider yourself')

static func hint(field,live,q:Dictionary,p:Vector3,use:bool,bind:String) -> String:
	var at:=S.pos(q.target)
	var bait:bool=q.field=='sting'
	if q.stage==0:
		if use: field.advance(live,q,S.pos(q.route[1]),'Box secured • Set the trap at the flag' if bait else 'Signal: '+code(q)+' • I west, II east')
		return bind+('   Take the decoy box' if bait else '   Read the signal strip')
	if q.stage==2: return objective(q)
	if q.stage==3:
		if use:
			var reply:='Warrant secured • Return to the board' if bait else '“KIT ALIVE” • Report to the King'
			if q.has('channel'): reply='Proof secured • Return to '+q.issuer
			field.advance(live,q,S.pos(q.origin),reply)
		return bind+('   Search the false bottom' if bait else '   Read the reply')
	if bait:
		if use: field.advance(live,q,at,'Under attack! • Strike both guards' if q.has('channel') else 'Under attack! • Strike both tollmen')
		return bind+'   Set bait • Expect a fight'
	if absf(p.x-at.x)<.3: return 'Stand near I (west) or II (east) • '+code(q)
	var side:=-1 if p.x<at.x else 1
	var prompt:=bind+('   Pull I' if side==-1 else '   Pull II')+'   •   '+code(q)+'   (%d/%d)'%[q.beat,q.code.size()]
	if use:
		var old:int=q.beat
		q.beat=old+1 if q.code[old]==side else 0
		if q.beat==q.code.size():
			var attack:bool=q.field=='signal'
			var warning:='Under attack! • Strike both guards' if q.has('channel') else 'Under attack! • Strike both knights'
			field.advance(live,q,at if attack else S.pos(q.origin),warning if attack else 'Three lights answered • Return to the board')
			if q.stage==1: q.beat=old
		elif not live.try_save():
			q.beat=old
			live.say('Could not save the signal. Pull again.')
		else:
			field.clear(live,q.id)
			field.sync(live,q,p)
			live.Audio.emit(live.field,'workshop.planks' if q.beat==0 else 'ui.select',at,.48)
			live.say('Missed the beat • Start again' if q.beat==0 else 'Light %d of %d • '%[q.beat,q.code.size()]+code(q))
	return prompt
