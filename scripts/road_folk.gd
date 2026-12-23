extends "res://scripts/party_aggro.gd"
## Local road traffic lives outside actors: never a resident, quest, pickup or tame.
const Model = preload('res://scripts/road_folk_model.gd')
const Coach = preload('res://scripts/road_folk_coach.gd')
const Audio = preload('res://scripts/play_audio.gd')
const Predators = preload('res://scripts/predators.gd')
var party_only = preload('res://scripts/party_aggro.gd').new()
var respite := 0.0
var travelers:Array[Dictionary] = []
var last := 0.0
var next_scan := 0.0

func tick(live,p:Vector3):
	var dt := clampf(live.clock-last,0,.1)
	last = live.clock
	for i in range(travelers.size()-1,-1,-1):
		var t := travelers[i]
		var rd:Variant = live.world.regions.get(t.region)
		var q:Vector3 = t.node.position
		if not rd is Dictionary or not is_same(rd.get('king_roads'),t.roads) or q.distance_to(p)>70 or t.get('done',false):
			t.node.queue_free()
			travelers.remove_at(i)
			respite = live.clock+42
			continue
		if not t.armed or not _fight(live,t,p,dt): _travel(live,t,dt)
		var now:Vector3 = t.node.position
		t.node.pose(live,dt,Vector2(now.x-q.x,now.z-q.z).length(),now.distance_to(p)<20)
	if live.clock>=next_scan:
		next_scan = live.clock+1.2
		if travelers.is_empty() and live.clock>=respite: _scan(live,p)

func _lane(road:PackedVector3Array,i:int,dir:int) -> Vector3:
	var tangent := road[mini(i+1,road.size()-1)]-road[maxi(i-1,0)]
	return road[i]+Vector3(tangent.z,0,-tangent.x).normalized()*.76*dir

func _horse_radius(role:String) -> float:
	# Reach the first tread before the nose (1.21 + .28) meets the next
	# riser, but stay within the lane when centered on a block.
	return .495 if role=='carriage' else .39

func _ground(live,q:Vector3,mounted:bool,mounted_radius:=.39) -> Vector3:
	var h:int = live.floor_at(floori(q.x),roundi(q.y),floori(q.z),true)
	if h<0: return Vector3.INF
	q.y = h
	var radius := mounted_radius if mounted else .27
	if not live.clear_body(q,radius):
		q.y += 1
		if not live.clear_body(q,radius): return Vector3.INF
	if mounted and not live.clear_body(q+Vector3.UP,radius): return Vector3.INF
	return q

func _scan(live,p:Vector3):
	for region in live.world.regions:
		if absf(p.x-region.x*256-128)>172 or absf(p.z-region.y*256-128)>172: continue
		var rd:Variant = live.world.regions[region]
		if not rd is Dictionary: continue
		var roads:Array = rd.get('king_roads',[])
		for road:PackedVector3Array in roads:
			if road.size()<6: continue
			# The seam identifies the branch even if another route was omitted.
			var seam := road[-1]
			var slot := floori(live.clock/38.0)
			var roll := WorldGen._hash2(live.gen._seed+slot,floori(seam.x),floori(seam.z))
			var draw := roll%100
			if draw<25: continue
			var role := 'carriage'
			if draw<37: role = 'knight'
			elif draw<42: role = 'scout'
			elif draw<54: role = 'family'
			elif draw<78: role = 'merchant'
			var dir := 1 if (roll>>8)%2 else -1
			var best := INF
			var choice := -1
			for i in range(1,road.size()-1):
				if role in ['carriage','family'] and (i-dir*5<0 or i-dir*5>=road.size()): continue
				var d := road[i].distance_to(p)
				if d<14 or d>44 or absf(road[i].y-p.y)>9: continue
				var ahead := road[clampi(i+dir*10,0,road.size()-1)]
				if road[i].distance_to(ahead)<5: continue
				var score := absf(d-22-(roll>>12)%10)+ahead.distance_to(p)-d
				if score<best:
					best = score
					choice = i
			if choice>=0 and _spawn(live,region,roads,road,choice,dir,role,roll): return

func _spawn(live,region:Vector2i,roads:Array,road:PackedVector3Array,choice:int,dir:int,role:String,roll:int) -> bool:
	var mounted := role in ['knight','carriage']
	var armed := role in ['knight','scout']
	var q := _ground(live,_lane(road,choice,dir) if armed else road[choice],mounted,_horse_radius(role))
	if not q.is_finite(): return false
	var node := Model.new()
	node.dress(role,live.gen._seed,roll)
	live.add_child(node)
	node.position = q
	var heading := road[choice+dir]-road[choice]
	node.rotation.y = atan2(heading.x,heading.z)
	var t := {armed=armed,key='road/'+str(roll),role=role,node=node,person=node.person,horse=node.horse,mounted=mounted,
		region=region,roads=roads,road=road,i=choice+dir,dir=dir,wait=0.0,
		kind='wayfarer',hp=32 if mounted else 22,attack=0.0,look=0.0,target='',
		speed=(3.15 if mounted else 1.55)+float((roll>>9)%6)*.05}
	if not armed and not _formation(live,t,q):
		node.free()
		return false
	node.pose(live,0,0,false)
	travelers.append(t)
	return true

# Trace the actual survey backwards, rather than swinging a rigid trailer
# through the parapet at turns. Distances are horizontal, including on steps.
func _behind(t:Dictionary,q:Vector3,length:float) -> Vector3:
	var i:int = t.i-t.dir
	while i>=0 and i<t.road.size():
		var prev:Vector3 = t.road[i]
		var d := Vector2(prev.x-q.x,prev.z-q.z).length()
		if d>=length: return q.lerp(prev,length/d)
		length -= d
		q = prev
		i -= t.dir
	return Vector3.INF

func _axle(live,axle:Vector3,across:Vector3) -> Vector3:
	axle = _ground(live,axle,true,Coach.RADIUS)
	if not axle.is_finite() or not live.clear_body(axle+Vector3.UP,.75): return Vector3.INF
	# Graded shoulders can rise together before the centerline. Both rims
	# must be able to climb; one raised block can't lift a rigid axle.
	var left := _ground(live,axle+across,true,Coach.RADIUS)
	var right := _ground(live,axle-across,true,Coach.RADIUS)
	if not left.is_finite() or not right.is_finite(): return Vector3.INF
	if maxf(left.y,right.y)>axle.y:
		if left.y!=right.y: return Vector3.INF
		axle.y = left.y
		if not live.clear_body(axle+Vector3.UP,.75): return Vector3.INF
	return axle

func _formation(live,t:Dictionary,q:Vector3) -> bool:
	if t.role=='merchant': return true
	var lead:Node3D = t.node
	if t.role=='family':
		# The chord shortens at bends. Close ranks together so the inside
		# walker cannot take a shortcut through another member of the group.
		var back := _behind(t,q,2.76)
		if not back.is_finite(): return false
		var spread := smoothstep(2.15,2.76,Vector2(back.x-q.x,back.z-q.z).length())
		var poses:Array[Transform3D] = []
		for i in 2:
			var trail := _behind(t,q,1.38) if i==0 else back
			var forward := _behind(t,q,.65+i*1.38)-trail
			forward.y = 0
			var facing := Basis.looking_at(-forward,Vector3.UP)
			var feet := _ground(live,trail+facing.x*spread*(.56 if i==0 else -.41),false)
			if not feet.is_finite() or feet.distance_to(q)<.76: return false
			poses.append(Transform3D(facing.scaled(Vector3.ONE*lead.family[i].profile.height),feet))
		for i in 2:
			lead.family[i].transform = poses[i]
		return true
	var nose := q+lead.basis.z*1.21
	if not live.clear_body(nose+Vector3.UP,.28): return false
	var front := _behind(t,q,2.18)
	var rear := _behind(t,q,3.74)
	if not rear.is_finite(): return false
	var across := Vector3(front.z-rear.z,0,rear.x-front.x).normalized()*.757
	front = _axle(live,front,across)
	rear = _axle(live,rear,across)
	if not front.is_finite() or not rear.is_finite(): return false
	var center := (front+rear)*.5
	var axis := front-rear
	if axis.length()<.9 or q.distance_to(center)<1.98: return false
	# Independent world pose also keeps the coach still while the horse turns.
	lead.coach.transform = Transform3D(Basis.looking_at(-axis,Vector3.UP),center)
	return true

func _travel(live,t:Dictionary,dt:float):
	var node:Node3D = t.node
	var goal:Vector3 = _lane(t.road,t.i,t.dir) if t.armed else t.road[t.i]
	goal.y = node.position.y
	if node.position.distance_to(goal)<.07:
		if t.i+t.dir<0 or t.i+t.dir>=t.road.size():
			t.done = true
			return
		t.i += t.dir
		return
	_move(live,t,goal,t.speed,dt)

func _move(live,t:Dictionary,goal:Vector3,speed:float,dt:float):
	var node:Node3D = t.node
	var delta := goal-node.position
	var yaw := atan2(delta.x,delta.z)
	node.rotation.y = rotate_toward(node.rotation.y,yaw,dt*6)
	if absf(angle_difference(node.rotation.y,yaw))>1: return
	var q := _ground(live,node.position.move_toward(goal,speed*dt),t.mounted,_horse_radius(t.role))
	var clear := q.is_finite() and absf(q.y-node.position.y)<=1
	if clear and travelers.size()>1:
		clear = not travelers.any(func(b): return b.node!=node and b.node.position.distance_to(q)<1.14)
	if clear and (t.armed or _formation(live,t,q)):
		node.position = q
		t.wait = 0.0
	else:
		t.wait += dt
		if not t.armed:
			t.done = t.wait>12
		elif t.wait>1.1:
			t.wait = 0.0
			t.dir *= -1
			t.i = clampi(t.i+t.dir,0,t.road.size()-1)

# Keep the game's existing enemy turns, charge/bolt resolution, predator bites,
# party priority and per-target windups. No simulated counter-damage here.
func _hostile(a:Dictionary) -> bool:
	if a.is_empty() or a.get('quest',false) or a.get('no_reward',false) or a.get('friendly',false): return false
	if a.group=='animal':
		return a.kind in Predators.BREEDS and not a.get('tamed',false) and not a.get('tame',false)
	return a.group=='enemy' and not a.key.begins_with('vault/') and not a.key.begins_with('briar/')

func pick_filtered(live,foe:Dictionary,player:Vector3,radius:float,eligible:Callable) -> Node3D:
	if not _hostile(foe) or not travelers.any(func(t): return t.armed and t.node.position.distance_to(foe.node.position)<8):
		return party_only.pick_filtered(live,foe,player,radius,eligible)
	return super.pick_filtered(live,foe,player,radius,eligible)

# Focus can reference these transient records without registering town actors.
func merchants() -> Array:
	var result := []
	for t in travelers:
		if t.role!='merchant' or t.get('mounted',false) or t.get('armed',false): continue
		if t.hp>0 and not t.get('done',false) and _alive(t.node): result.append(t)
	return result

func defenders(live) -> Array:
	var result := super.defenders(live)
	for t in travelers:
		if t.armed and t.hp>0 and _alive(t.node): result.append(t.node)
	return result

func harm(live,node:Node3D,amount:int) -> bool:
	if amount<=0 or not _alive(node): return false
	for t in travelers:
		if t.node!=node: continue
		if not t.armed: return false
		t.hp -= amount
		Audio.emit(live.field,'combat.flesh',node.position+Vector3.UP,.33)
		var fall := node.create_tween()
		if t.hp>0:
			fall.tween_property(node,'rotation:x',-.16,.055)
			fall.tween_property(node,'rotation:x',0,.2)
		else:
			travelers.erase(t)
			respite = live.clock+60
			fall.tween_property(node,'rotation:z',PI*.5,.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			fall.parallel().tween_property(node,'position:y',node.position.y+.4,.55)
			fall.tween_interval(2.5)
			fall.tween_callback(node.queue_free)
		return true
	return super.harm(live,node,amount)

func _visible(live,t:Dictionary,a:Dictionary,player:Vector3) -> bool:
	if not _hostile(a) or a.hp<=0 or not _alive(a.node): return false
	var q:Vector3 = a.node.position
	# LivingWorld and Predators suspend the foe's turn beyond 60 blocks.
	if q.distance_to(player)>60: return false
	var here:Vector3 = t.node.position
	if absf(here.y-q.y)>1.05 or q.distance_to(t.road[t.i])>6: return false
	var height := .55 if a.group=='animal' else .95
	return live.unobstructed(here+Vector3.UP,q+Vector3.UP*height)

func _fight(live,t:Dictionary,player:Vector3,dt:float) -> bool:
	var node:Node3D = t.node
	var target:Dictionary = live.actors.get(t.target,{})
	if not _visible(live,t,target,player):
		if t.has('aim'):
			t.erase('aim')
			node.remove_meta('swing_start')
		t.target = ''
		if live.clock<t.look: return false
		t.look = live.clock+.25
		var best := 6.0
		for a in live.actors.values():
			var distance := node.position.distance_to(a.node.position)
			if distance<best and _visible(live,t,a,player):
				best = distance
				t.target = a.key
				target = a
		if t.target=='': return false
	t.goal = target.node.position
	var delta:Vector3 = t.goal-node.position
	if delta.length()>(1.91 if t.mounted else 1.55) or absf(delta.y)>.84:
		if t.has('aim'):
			t.erase('aim')
			node.remove_meta('swing_start')
		_move(live,t,Vector3(t.goal.x,node.position.y,t.goal.z),3.4,dt)
		return true
	var yaw := atan2(delta.x,delta.z)
	node.rotation.y = rotate_toward(node.rotation.y,yaw,dt*10)
	if live.clock<t.attack or absf(angle_difference(node.rotation.y,yaw))>.25: return true
	node.low = target.group=='animal'
	if live.contact(t,str(target.node.get_instance_id())):
		Audio.emit(live.field,'combat.blade',node.position+Vector3.UP,.35)
		var power := 7 if t.mounted else 5
		live.hit(target,power,false)
		provoke(live,target,node,power)
		t.attack = live.clock+1.08
	return true