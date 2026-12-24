extends RefCounted
## A blue trail between a real clearing and a wayside aid post. A survivor
## advances one checked foot cell at a time, never warps to a distant player.
const Sites=preload('res://scripts/writ_sites.gd')
const Props=preload('res://scripts/writ_props.gd')
const Stride=preload('res://scripts/stride.gd')
const DIRECTIONS=[Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]
const BLUE='29708b'

static func prepare(live,q:Dictionary) -> Array:
	var home=live.homes.get(q.town,live.hamlets.get(q.town))
	if not is_instance_valid(home): return []
	var center:Vector3=home.position
	for attempt in 12:
		var radius:=50 if live.cities.has(q.town) else (16 if live.hamlets.has(q.town) else 34)
		var aid:=Sites.meadow(live,q,center,radius,radius+24,100+attempt)
		if aid==Vector3.INF: continue
		var trail:=path(live,q,center,aid,attempt>=6)
		if trail.is_empty(): continue
		q.trail=trail
		q.cursor=0
		if q.field=='kin': q.slain=[false,false]
		return [trail.back().duplicate(),trail.front().duplicate()]
	return []

# Prefer an uninterrupted walking route. In rugged country allow single
# block steps. Search cells are never reused and stay inside the loaded region.
static func path(live,q:Dictionary,center:Vector3,aid:Vector3,steps:bool) -> Array:
	var trail:=[Sites.pack(aid)]
	var at:=aid
	var seen:={aid:true}
	var last_good:=0
	var length:=30 if q.field=='kin' else 19
	var inward:=(center-aid).normalized()
	var previous:=-inward
	for i in length:
		var best:=Vector3.ZERO
		var weight:=-.35
		for d:Vector3 in DIRECTIONS:
			var n:=at+d
			var score:float=-inward.dot(d)+previous.dot(d)*.4
			if score<=weight or Sites.region(n)!=Sites.region(aid): continue
			n.y=live.floor_at(floori(n.x),roundi(at.y),floori(n.z),steps)
			if n.y<1 or (not steps and n.y!=at.y) or seen.has(n): continue
			if not Sites.free_space(live,n,.39) or not Sites.available(live,n,q.id): continue
			if n.y!=at.y and not live.clear_body((at if n.y>at.y else n)+Vector3.UP,.32): continue
			best=n
			weight=score
		if best==Vector3.ZERO: break
		previous=best-at
		at=best
		seen[at]=true
		trail.append(Sites.pack(at))
		if i<11 or not Sites.diggable(live,at): continue
		if DIRECTIONS.all(func(d): return Sites.free_space(live,at+d)):
			last_good=trail.size()
	if last_good<13: return []
	trail.resize(last_good)
	trail.reverse()
	return trail

static func valid(q:Dictionary) -> bool:
	if not q.get('trail') is Array or q.trail.size()<13 or q.trail.size()>31: return false
	if not (q.get('cursor') is int or q.get('cursor') is float): return false
	if not is_finite(q.cursor) or q.cursor!=floorf(q.cursor) or q.cursor<0 or q.cursor>=q.trail.size(): return false
	if q.trail.front()!=q.route[1] or q.trail.back()!=q.route[0]: return false
	var prior:=Vector3.INF
	for cell in q.trail:
		if not cell is Array or cell.size()!=3: return false
		for n in cell:
			if not (n is float or n is int) or not is_finite(n): return false
		var p:=Sites.pos(cell)
		if prior!=Vector3.INF:
			var d:Vector3=(p-prior).abs()
			if d.x+d.z!=1 or d.y>1: return false
		prior=p
	return true

static func escorting(q:Dictionary) -> bool: return q.stage==(4 if q.field=='kin' else 2)
static func arrived(q:Dictionary) -> bool: return q.cursor==q.trail.size()-1
static func member(q:Dictionary,i:int) -> Vector3:
	var camp:=Sites.pos(q.route[1])
	return camp+Vector3.RIGHT*(-1 if i==0 else 1) if q.field=='kin' else camp

static func destination(live,q:Dictionary) -> Vector3:
	if not escorting(q) or arrived(q): return Sites.pos(q.target)
	var person:=Sites.pos(q.trail[int(q.cursor)])
	if person.distance_to(live.world.player.global_position)>6: return person
	return Sites.pos(q.trail[mini(int(q.cursor)+4,q.trail.size()-1)])

static func label(q:Dictionary) -> String:
	if escorting(q): return 'Aid post' if arrived(q) else 'Escort'
	if q.field=='lost': return 'Nell' if q.stage==0 else 'Owen'
	return ['Scout','Camp','Mira','Ket'][int(q.stage)]

static func objective(q:Dictionary) -> String:
	if escorting(q):
		if arrived(q): return 'Speak to the waiting rescuer at the blue flag'
		return 'Stay close • Walk the blue trail   %d / %d'%[q.cursor,q.trail.size()-1]
	if q.field=='lost': return 'Ask Nell at the blue flag' if q.stage==0 else 'Open the snare holding Owen'
	return ['Meet the scout at the blue flag','Defeat the two captors   %d / 2'%q.slain.count(true),'Untie Mira, the bowyer','Free Ket, her brother'][int(q.stage)]

static func clue(q:Dictionary) -> String:
	if escorting(q):
		if arrived(q): return 'Everyone made it back. Report to the rescuer before you leave.'
		var end:=Sites.pos(q.route[0])
		return 'Walk beside the survivors to X %d, Z %d. They wait if you get ahead; the compass then points back to them. Clear any blocked steps.'%[floori(end.x),floori(end.z)]
	if q.field=='lost': return 'Look for Nell’s blue pennant outside town. She knows where her brother was last seen.' if q.stage==0 else 'Nell saw him take the blue trail to check his snares. Look for a sprung iron trap at his feet.'
	return ['Leave by the gate and follow the outside of the walls. A scout waits under the blue pennant with news of the missing bowyer.',
		'Travel from the blue flag to the camp. Strike both captors yourself. Allies can help finish the fight.',
		'The captors have fallen. Cut the cords on the western post. Mira can tell you who ordered the arrows.',
		'“Not without my brother.” Cut Ket free from the eastern post before setting off.'][int(q.stage)]

static func person(live,root:Node3D,q:Dictionary,id:String,role:String,at:Vector3) -> Node3D:
	var actor:Node3D=live.People.create(role,live.gen._seed,(q.id+id).hash())
	if (q.field=='lost' and id=='Rescuer') or (q.field=='kin' and id=='Kin0'):
		var beard:Node=actor.torso.get_node_or_null('Head/Beard')
		if beard: beard.free()
		actor.profile.beard=false
	actor.name=id
	root.add_child(actor)
	actor.global_position=at
	return actor

static func dress(live,root:Node3D,q:Dictionary) -> void:
	var kin:bool=q.field=='kin'
	var aid:=Sites.pos(q.route[0])
	var camp:=Sites.pos(q.route[1])
	root.position=Vector3.ZERO
	person(live,root,q,'Rescuer','knight' if kin else 'healer',aid+Vector3.RIGHT*.93)
	var pole:=aid+Vector3.LEFT*.85
	Props.block(root,pole+Vector3.UP*1.19,Vector3(.09,2.4,.09),Props.OAK)
	Props.block(root,pole+Vector3(-.34,1.96,0),Vector3(.7,.77,.067),BLUE)
	Props.block(root,pole+Vector3(-.34,2,0),Vector3(.42,.113,.085),Props.LINEN)
	Props.block(root,pole+Vector3(-.34,2,0),Vector3(.11,.52,.09),Props.LINEN)
	for i in range(3,q.trail.size()-1,4):
		var peg:=Sites.pos(q.trail[i])+Vector3(.35,0,.35)
		Props.block(root,peg+Vector3.UP*.28,Vector3(.063,.59,.063),Props.OAK)
		Props.block(root,peg+Vector3.UP*.51,Vector3(.14,.21,.14),BLUE)
		Props.block(root,peg+Vector3.UP*.61,Vector3(.16,.04,.16),Props.LINEN)
	if q.stage==0: return
	for i in (2 if kin else 1):
		var point:=member(q,i)
		var bound:bool=q.stage<((3+i) if kin else 2)
		if kin:
			Props.block(root,point+Vector3(0,.88,-.32),Vector3(.16,1.76,.14),Props.OAK)
			if bound:
				for y in [.79,.88,.97]:
					Props.block(root,point+Vector3.UP*y,Vector3(.8,.063,.64),'b2834a')
				Props.block(root,point+Vector3(0,.88,.35),Vector3(.13,.15,.11),Props.LINEN)
		else:
			for s in [-1,1]:
				var trap:=point+Vector3(.26*s,.085,0)
				Props.block(root,trap,Vector3(.09,.15,.57),'41404b')
				for z in range(-2,3):
					Props.block(root,trap+Vector3(0,.1,.11*z),Vector3(.045,.14,.044),'bab2ab').rotation.z=s*.37
			Props.block(root,point+Vector3(0,.07,.28),Vector3(.62,.11,.09),'51423b')
		if escorting(q) and q.cursor>0: point=Sites.pos(q.trail[int(q.cursor)-i])
		person(live,root,q,'Kin'+str(i),('merchant' if i==0 else 'villager') if kin else 'farmer',point)

static func guide(live,q:Dictionary,root:Node3D,p:Vector3,dt:float) -> void:
	var rescuer:Node3D=root.get_node('Rescuer')
	var d:=p-rescuer.position
	if d.length()<6: rescuer.rotation.y=atan2(d.x,d.z)
	if q.field=='lost' and q.stage==1 and not root.has_meta('found'):
		var owen:Node3D=root.get_node('Kin0')
		if p.distance_to(owen.position)>5 or not owen.is_visible_in_tree(): return
		if live.clock<live.until or live.clock<live.speech.quiet_until or not live.world.player.captured(): return
		if not live.unobstructed(p+Vector3.UP*1.45,owen.position+Vector3.UP): return
		root.set_meta('found',true)
		if not live.speech.recent(live,'snare/'+q.id,true):
			live.say('Owen: Here! Mind the spring. It nearly took my foot off.')
			live.until=live.clock+3.6
			live.speech.own(live,{key=q.id,node=owen})
	if not escorting(q): return
	escort(live,q,root,p,dt,q.trail)

static func escort(live,q:Dictionary,root:Node3D,p:Vector3,dt:float,steps:Array) -> void:
	var next:int=mini(q.cursor+1,q.trail.size()-1)
	var lead:Node3D=root.get_node('Kin0')
	var near:=p.distance_to(lead.position)<6.4
	if p.distance_to(lead.position)>7 and root.get_meta('together',false) and not arrived(q):
		if live.clock>=root.get_meta('wait_after',0) and not live.speech.danger:
			root.set_meta('wait_after',live.clock+10)
			var call:String={'witness':'Kit: I can’t see you!', 'collier':'Giles: Wait for me!', 'lost':'Owen: My ankle! Wait!', 'bowyers':'Mira: Wait for Ket!'}.get(q.kind,'Wait!')
			if p.distance_to(lead.position)>10 or not live.unobstructed(p+Vector3.UP,lead.position+Vector3.UP): call='Lost contact'
			live.say(call+' • Follow the compass back')
	if near or p.distance_to(lead.position)>7: root.set_meta('together',near)
	var walk:bool=not arrived(q) and near and not live.world._inventory.is_creative()
	# Keep the player in front, including at a bend in the trail.
	if walk:
		var here:=Sites.pos(steps[int(q.cursor)])
		walk=false
		for j in range(next,mini(next+6,q.trail.size())):
			if p.distance_to(Sites.pos(steps[j]))<here.distance_to(p)-.1:
				walk=true
				break
	var reached:=walk
	for i in (2 if q.field=='kin' else 1):
		var actor:Node3D=root.get_node('Kin'+str(i))
		# A pause or reload on a trail peg can put our camera inside a
		# follower's head. Cull only the overlapping model; a small gap
		# between thresholds prevents flicker as we walk together.
		actor.visible=actor.position.distance_to(p)>(.55 if actor.visible else .68)
		Stride.track(actor,dt)
		if not walk: continue
		var goal:=Sites.pos(steps[next-i])
		if actor.position.distance_to(goal)<.035: continue
		reached=false
		if not Sites.free_space(live,goal,.3):
			if live.clock>=root.get_meta('warn_again',0):
				root.set_meta('warn_again',live.clock+8)
				live.say('Path blocked • Restore the step at '+live.writs.where(goal))
			continue
		var delta:=goal-actor.position
		actor.rotation.y=lerp_angle(actor.rotation.y,atan2(delta.x,delta.z),minf(1,dt*10))
		actor.position=actor.position.move_toward(goal,dt*3.9)
	if reached:
		q.cursor=next
		live.mana_dirty=true
		if arrived(q):
			live.say(('Kit' if q.kind=='witness' else 'Giles')+': Ring the bell! We can go home.' if q.field=='hollow' else 'Safe at the blue flag • Speak to the rescuer')
			live.save()

static func hint(field,live,q:Dictionary,use:bool,bind:String) -> String:
	var kin:bool=q.field=='kin'
	var camp:=Sites.pos(q.route[1])
	var aid:=Sites.pos(q.route[0])
	if q.stage==0:
		if use:
			field.advance(live,q,camp,'Scout: Two captors. Follow the blue pegs.' if kin else 'Nell: Follow the blue pegs. Please bring Owen back!')
		return bind+('   Question the scout' if kin else '   Ask Nell about Owen')
	if escorting(q):
		if not arrived(q): return 'Walk beside the family • Follow the blue pegs'
		if use: field.advance(live,q,Sites.pos(q.origin),'Scout: They’re safe. Take their testimony to the King.' if kin else 'Nell: You brought him home! Your pay is at the board.')
		return bind+('   Give the scout the all-clear' if kin else '   Reunite the siblings')
	if not kin:
		if use: field.advance(live,q,aid,'Owen: Pins and needles. I can walk. Stay close on the blue trail.')
		return bind+'   Pry open Owen’s snare'
	if q.stage==1: return 'Defeat both captors • Strike each yourself'
	if q.stage==2:
		if use: field.advance(live,q,member(q,1),'Mira: They forced me to make those arrows. Free Ket too!')
		return bind+'   Cut Mira’s bonds'
	if use: field.advance(live,q,aid,'Ket: I know that crest. Walk with us to the blue flag!')
	return bind+'   Cut Ket’s bonds'
