extends RefCounted
## A job owns these specific actors. Never pay per spawn or reconstruct a
## victory by looking for absent nodes. Allies can help after a player hit.
const Sites=preload('res://scripts/writ_sites.gd')

static func key(id:String,i:int) -> String: return 'field/'+id+'/'+str(i)

# Empty means keep the encounter's own monster. Captors always stay human.
static func species(tier:int,i:int) -> String:
	if tier==3 and i==0: return 'bell_revenant'
	if (tier==2 and i==0) or (tier==3 and i==1): return 'wicker_wisp'
	return ''

static func clear(live,id:String) -> void:
	for i in 2:
		var k:=key(id,i)
		if not live.actors.has(k): continue
		var a:Dictionary=live.actors[k]
		live.Tactics.cancel(a)
		if is_same(live.focused_enemy,a): live.focused_enemy={}
		live.remove_actor(k)

static func spawn(live,q:Dictionary,at:Vector3,kind:String,i:int) -> void:
	var k:=key(q.id,i)
	if q.slain[i] or live.actors.has(k): return
	if not Sites.free_space(live,at): return
	var replacement:=species(q.get('tier',0),i) if kind!='bandit' else ''
	if replacement!='': kind=replacement
	live.add_actor(k,'enemy',kind,at,1+i)
	if not live.actors.has(k): return
	var actor:Dictionary=live.actors[k]
	actor.quest=true
	actor.no_reward=true
	actor.writ=q.id
	actor.slot=i
	# A Hard ambush keeps its original second attacker. Coordinate both
	# warnings, but don't treat normal melee-only creatures as casters.
	if kind!='bandit' and q.get('tier',0) in [2,3] and not actor.special.is_empty():
		actor.writ_peer=key(q.id,1-i)
	var toward:Vector3=live.world.player.global_position-at
	actor.node.rotation.y=atan2(toward.x,toward.z)
	actor.stagger_until=live.clock+.95
	actor.attack=live.clock+1.35
	if kind=='bandit':
		actor.on_watch=true
		actor.stagger_until=INF

static func brood(live,q:Dictionary,p:Vector3) -> void:
	var nest:=Sites.pos(q.route[0])
	if p.distance_to(nest)>24:
		clear(live,q.id)
		return
	if p.distance_to(nest)>8: return
	var front:Vector3=(Sites.pos(q.route[1])-nest).normalized()
	for i in 2:
		if q.slain[i] or live.actors.has(key(q.id,i)): continue
		# Keep the doorway free for retreat. Prefer two flanks, but a bed
		# can take up most of one wall in a furnished house.
		var side:=Vector3.RIGHT*(-1 if i==0 else 1)
		var other:Dictionary=live.actors.get(key(q.id,1-i),{})
		var best:=Vector3.INF
		var score:=-INF
		for offset:Vector3 in [side-front,side,-front,-side-front,-side,front,Vector3.ZERO]:
			var at:=nest+offset
			var gap:=at.distance_to(p)
			var spread:=2.0 if other.is_empty() else at.distance_to(other.node.position)
			if spread<.9 or not Sites.free_space(live,at): continue
			var weight:=minf(gap,2.5)+minf(spread,2)*1.2
			if weight>score:
				score=weight
				best=at
		if best!=Vector3.INF: spawn(live,q,best,'giant_spider',i)

static func captors(live,q:Dictionary,p:Vector3) -> void:
	var camp:=Sites.pos(q.route[1])
	if p.distance_to(camp)>36:
		clear(live,q.id)
		return
	# Let the player see the prisoners and hear the scout before the charge.
	# Ranged attacks break the watch even outside the approach radius.
	# A lethal opening shot removes the marked actor before this scan. Only
	# credited kills set slain; unloading an actor must not sound the alarm.
	var alert:bool=p.distance_to(camp)<9 or q.slain.has(true)
	var sentries:=[]
	for i in 2:
		if p.distance_to(camp)<25: spawn(live,q,camp+Vector3.BACK*(-1 if i==0 else 1),'bandit',i)
		var a:Dictionary=live.actors.get(key(q.id,i),{})
		if a.is_empty(): continue
		if a.get('guard_assist',false) or not a.has('on_watch'): alert=true
		if a.has('on_watch'): sentries.append(a)
	if not alert or sentries.is_empty(): return
	live.speech.interrupt(live)
	var mira:=camp+Vector3.LEFT+Vector3.UP
	if p.distance_to(mira)<11 and live.unobstructed(p+Vector3.UP,mira):
		live.say('Mira: Watch out! Both captors have blades!' if sentries.size()==2 else 'Mira: Watch out for the last blade!')
	else:
		live.say('Camp alerted • Watch for the captors')
	live.Audio.emit(live.field,'combat.warning',camp+Vector3.UP,.45)
	for a in sentries:
		a.camp_alert=true
		a.erase('on_watch')
		a.stagger_until=live.clock+1.25
		a.attack=live.clock+1.65

static func credit(live,a:Dictionary) -> bool:
	var q:Dictionary=live.writs.active(live).get(a.writ,{})
	if q.is_empty() or not is_same(live.actors.get(a.key),a) or a.key!=key(q.id,a.slot): return false
	if not a.get('guard_assist',false) or q.slain[a.slot]: return false
	q.slain[a.slot]=true
	return true
