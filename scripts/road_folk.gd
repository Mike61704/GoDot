extends "res://scripts/party_aggro.gd"
## Local road traffic lives outside actors: never a resident, quest, pickup or tame.
const Model = preload('res://scripts/road_folk_model.gd')
const LIMIT = 4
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
		if not rd is Dictionary or not is_same(rd.get('king_roads'),t.roads) or q.distance_to(p)>70:
			t.node.queue_free()
			travelers.remove_at(i)
			continue
		if not _fight(live,t,p,dt): _travel(live,t,dt)
		var now:Vector3 = t.node.position
		t.node.pose(live,dt,Vector2(now.x-q.x,now.z-q.z).length(),now.distance_to(p)<20)
	if live.clock>=next_scan:
		next_scan = live.clock+1.2
		if travelers.size()<LIMIT and live.clock>=respite: _scan(live,p)

func _lane(road:PackedVector3Array,i:int,dir:int) -> Vector3:
	var tangent := road[mini(i+1,road.size()-1)]-road[maxi(i-1,0)]
	return road[i]+Vector3(tangent.z,0,-tangent.x).normalized()*.76*dir

func _ground(live,q:Vector3,mounted:bool) -> Vector3:
	var h:int = live.floor_at(floori(q.x),roundi(q.y),floori(q.z),true)
	if h<0: return Vector3.INF
	q.y = h
	var radius := .39 if mounted else .27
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
		for index in roads.size():
			var road:PackedVector3Array = roads[index]
			if road.size()<6: continue
			var roll := WorldGen._hash2(live.gen._seed+index,region.x,region.y)
			for lane in 2:
				var key := '%s/%d/%d' % [region,index,lane]
				if travelers.any(func(t): return t.key==key): continue
				var dir := 1 if lane==0 else -1
				var mounted := lane==roll%2
				var best := INF
				var choice := -1
				for i in range(1,road.size()-1):
					var d := road[i].distance_to(p)
					if d<10 or d>44 or absf(road[i].y-p.y)>9: continue
					var score := absf(d-15-(roll>>4)%9)+road[i+dir].distance_to(p)-d
					if score>=best or travelers.any(func(t): return t.node.position.distance_to(road[i])<9): continue
					best = score
					choice = i
				if choice<0: continue
				var q := _ground(live,_lane(road,choice,dir),mounted)
				if not q.is_finite(): continue
				var node := Model.new()
				node.dress(mounted,live.gen._seed,key.hash())
				live.add_child(node)
				node.position = q
				var heading := road[choice+dir]-road[choice]
				node.rotation.y = atan2(heading.x,heading.z)
				node.pose(live,0,0,false)
				travelers.append({key=key,node=node,person=node.person,horse=node.horse,mounted=mounted,
					region=region,roads=roads,road=road,i=choice+dir,dir=dir,wait=0.0,
					kind='wayfarer',hp=32 if mounted else 22,attack=0.0,look=0.0,target='',
					speed=(3.15 if mounted else 1.55)+float((roll>>9)%6)*.05})
				return

func _travel(live,t:Dictionary,dt:float):
	var node:Node3D = t.node
	var goal := _lane(t.road,t.i,t.dir)
	goal.y = node.position.y
	if node.position.distance_to(goal)<.07:
		if t.i+t.dir<0 or t.i+t.dir>=t.road.size(): t.dir *= -1
		t.i += t.dir
		return
	_move(live,t,goal,t.speed,dt)

func _move(live,t:Dictionary,goal:Vector3,speed:float,dt:float):
	var node:Node3D = t.node
	var delta := goal-node.position
	var yaw := atan2(delta.x,delta.z)
	node.rotation.y = rotate_toward(node.rotation.y,yaw,dt*6)
	if absf(angle_difference(node.rotation.y,yaw))>1: return
	var q := _ground(live,node.position.move_toward(goal,speed*dt),t.mounted)
	if q.is_finite() and absf(q.y-node.position.y)<=1 and not travelers.any(func(b): return b.node!=node and b.node.position.distance_to(q)<1.14):
		node.position = q
		t.wait = 0.0
	else:
		t.wait += dt
		if t.wait>1.1:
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
	if not _hostile(foe) or not travelers.any(func(t): return t.node.position.distance_to(foe.node.position)<8):
		return party_only.pick_filtered(live,foe,player,radius,eligible)
	return super.pick_filtered(live,foe,player,radius,eligible)

func defenders(live) -> Array:
	var result := super.defenders(live)
	for t in travelers:
		if t.hp>0 and _alive(t.node): result.append(t.node)
	return result

func harm(live,node:Node3D,amount:int) -> bool:
	if amount<=0 or not _alive(node): return false
	for t in travelers:
		if t.node!=node: continue
		t.hp -= amount
		Audio.emit(live.field,'combat.flesh',node.position+Vector3.UP,.33)
		var fall := node.create_tween()
		if t.hp>0:
			fall.tween_property(node,'rotation:x',-.16,.055)
			fall.tween_property(node,'rotation:x',0,.2)
		else:
			travelers.erase(t)
			respite = live.clock+24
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