extends RefCounted
## One course for the party. Only actual travel changes it; neither the view
## nor the player's requested velocity is a movement command for companions.
const FILES := [Vector3(-5.15,0,.7),Vector3(-2.2,0,5.2),Vector3(2.2,0,5.2),Vector3(5.15,0,.7)]
var course := Basis.IDENTITY
var feet := Vector3.INF
var pivot := Vector3.INF
var sampled := -INF
var pace := 0.0
var step := Vector3.ZERO
var departing := true
var reverse := false
var bearing := Vector3.ZERO
var turning := false
var last_motion := -INF

func _track(now:float,p:Vector3,dt:float):
	if sampled==now: return
	sampled=now
	p.y=0
	if not feet.is_finite() or feet.distance_to(p)>3:
		feet=p
		pivot=p
	step=p-feet
	pace=step.length()/dt if dt>0 else 0.0
	feet=p
	if pace<=.1:
		pivot=feet
		departing=true
		step=Vector3.ZERO
		pace=0.0
		# One near-zero sample is common midway through a reversal.
		if now-last_motion>.3:
			bearing=Vector3.ZERO
			turning=false
		return
	last_motion=now
	# A brief strafe or a tight circle is not a new marching order. Translate
	# alongside the player until travel holds a consistent heading.
	var direction:=step.normalized()
	if bearing.is_zero_approx(): bearing=direction
	elif bearing.dot(direction)<.91:
		bearing=direction
		pivot=feet-step
		turning=true
		departing=true
	var leg:=feet-pivot
	var commit:=4.6 if turning or pace<4.5 else 2.25
	if leg.length()<commit: return
	pivot=feet
	turning=false
	departing=false
	var ahead:=leg.normalized()
	bearing=ahead
	if ahead.dot(course.z)>.5: reverse=not reverse
	course=Basis.looking_at(ahead)

func _clear(live,p:Vector3,q:Vector3)->bool:
	q.y=live.floor_at(floori(q.x),roundi(p.y),floori(q.z),true)
	return q.y!=-9999 and live.clear_body(q,.36) and live.unobstructed(p+Vector3.UP*.8,q+Vector3.UP*.8)

func _station(live,member:Dictionary,p:Vector3,slot:int)->Vector3:
	# Cache world offsets briefly. In a narrow pass fall into single file.
	if live.clock>=member.get('check_at',0) or member.get('course')!=course:
		member.check_at=live.clock+.32
		member.course=course
		member.place=Vector3.ZERO
		var offset:Vector3=FILES[slot]
		for local in [offset,Vector3(0,0,3.0+1.6*slot),offset*.6,offset*.35]:
			var place:Vector3=course*local
			if _clear(live,p,p+place):
				member.place=place
				break
	if member.place.is_zero_approx() and member.node.position.distance_to(p)<3: return member.node.position
	# A recall can start on the wrong side. Cross behind the owner instead
	# of running through their feet and getting caught in the use ray.
	var here:Vector3=member.node.position-p
	here.y=0
	if member.place.length()>3 and Geometry3D.get_closest_point_to_segment(Vector3.ZERO,here,member.place).length()<1.5:
		var behind:=p+course.z*2.75
		if _clear(live,p,behind): return behind
	return p+member.place

func interrupt(member:Dictionary):
	if member.erase('stroll'): member.erase('waypoints')

func _sample(live,p:Vector3,here:Vector3,previous:Vector3,slot:int,rng:RandomNumberGenerator,wolf:bool)->Vector3:
	# Disjoint patches leave room between walkers, even if two set off at once.
	var flank:=slot==0 or slot==3
	var side:float=signf(FILES[slot].x)
	for attempt in (14 if wolf else 32):
		var angle:=rng.randf_range(-.24,.47) if flank else rng.randf_range(.89,1.39)
		var radius:=rng.randf_range(4.55,7.25 if flank else 6.35)
		if wolf:
			# Range out for a scent, then find a closer place to lie down.
			radius=rng.randf_range(4.55,5.1) if here.distance_to(p)>6 else rng.randf_range(6.65,7.25)
		var q:=p+course*Vector3(side*cos(angle),0,sin(angle))*radius
		var distance:=here.distance_to(q)
		if distance<1.65 or distance>3.65: continue
		# Avoid pacing straight back over the last set of footprints.
		if attempt<(10 if wolf else 22) and previous.distance_to(q)<1.1: continue
		if not _clear(live,p,q): continue
		if live.unobstructed(here+Vector3.UP*.8,q+Vector3.UP*.8): return q
	return here

# Each member owns its random stream, world-space destination and rest clock.
# Nothing from an idle excursion is serialized or allowed to override a fight.
func follow(live,member:Dictionary,p:Vector3,index:int,dt:float,wait:=false)->float:
	_track(live.clock,p,dt)
	var here:Vector3=member.node.position
	var slot:=3-index if reverse else index
	var wolf:=index==3
	var gap:=here.distance_to(p)
	if not member.has('rng'):
		member.rng=RandomNumberGenerator.new()
		member.rng.seed=hash([live.gen._seed,index,live.clock])
	var rng:RandomNumberGenerator=member.rng
	member.action=''
	if pace>.1 or wait or gap<4 or gap>7.8 or not member.has('stroll'):
		interrupt(member)
		# Start walking in the same direction straight away. Don't reverse
		# toward a nominal post while the player is still taking a first step.
		if departing and pace>.1 and gap>=3.6 and gap<=8:
			# A position correction isn't a request to sprint.
			if not wolf and pace>10:
				member.goal=here
				return 0.0
			member.goal=here+(step.normalized()*.5 if wolf else step)
			return minf(pace,9.6)
		member.goal=_station(live,member,p,slot)
		var offset:Vector3=member.goal-here
		offset.y=0
		if pace>.1:
			# Close real gaps, then match the owner's speed rather than
			# sprinting for a frame and hitting the walker's stop threshold.
			var lag:=offset.length()-pace*dt-(.45 if wolf else 0.0)
			var limit:=9.6 if wolf or gap>8 else clampf(pace*1.95,2.25,9.6)
			return minf(limit,pace+maxf(0,lag)*9)
		if not wait and gap>=4 and gap<=7.8 and offset.length()<.65:
			member.goal=here
			member.stroll={target=here,pause=live.clock+rng.randf_range(.32,1.05),until=0.0,pose=''}
		if not wolf and gap<8.5: return 2.25
		return 9.6 if gap>7.8 or gap<4 else 3.0
	var walk:Dictionary=member.stroll
	if live.clock>=walk.pause:
		walk.target=_sample(live,p,here,walk.get('from',Vector3.INF),slot,rng,wolf)
		walk.from=here
		walk.pause=INF
		walk.until=live.clock+(2.55 if wolf else 2.8)
	var remaining:Vector3=walk.target-here
	remaining.y=0
	if walk.pause==INF and (remaining.length()<(.45 if wolf else .09) or live.clock>=walk.until):
		member.erase('waypoints')
		walk.target=here
		walk.pose='sniff' if gap>6 else 'rest'
		walk.pause=live.clock+rng.randf_range(.55,1.45)
		if not wolf:
			# After a brief survey, spend most of the time standing watch.
			walk.survey=walk.get('survey',0.0)+here.distance_to(walk.from)
			if walk.survey>=7: walk.pause=live.clock+rng.randf_range(4.0,6.0)
	member.goal=walk.target
	if walk.pause!=INF: member.action=walk.pose
	elif not wolf:
		# A shallow bend avoids marching in a straight line and snapping back.
		member.goal+=remaining.cross(Vector3.UP)*(.13 if slot==0 else -.13)
	return 1.85 if wolf else 1.55
