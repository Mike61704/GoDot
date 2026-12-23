extends RefCounted

# Permanent keys, transient relationships. Keep headroom under the global 80
# actor limit for patrols, wildlife and enemies. Never modify terrain or stock.
static func populate(live,key:String,base:Vector3,small:bool) -> void:
	if not live.world.player or base.distance_squared_to(live.world.player.global_position)>48*48: return
	if not live.Agendas._loaded(live,base): return
	for i in (4 if small else 6):
		var id := 'family/'+str(i)
		if live.actors.has(key+id): continue
		if live.actors.size()>=64: return
		var slot := mini(i,2) if small else i>>1
		var side := i%2
		var offset := Vector3(side*2-1,0,slot*2)
		if small: offset = Vector3(i*2-3,0,1)
		var pos := base+offset
		if not live.Agendas._loaded(live,pos): continue
		if live.floor_at(floori(pos.x),roundi(pos.y),floori(pos.z),false)!=roundi(pos.y) or not live.clear_body(pos,.28): continue
		live.Life.recruit(live,key,base,id,'villager',['Crofter','Miller','Child'][slot],[offset])
		if not live.actors.has(key+id): continue
		var a:Dictionary = live.actors[key+id]
		a.household = key+'house/'+str(0 if small else side)
		a.friend = key+'family/'+str(i^1)
		a.seat = i
		a.small = small

# Use the same walker, obstacle budget and stalled-route retry as other citizens.
static func _go(live,a:Dictionary,dt:float,label:String,target:Vector3,speed:=2.25) -> bool:
	var plan:Dictionary = a.get('plan',{})
	if plan.get('slot') != label or live.clock >= plan.get('retry',INF):
		live.Agendas._begin(live,a,label,target)
	elif a.agenda != 'wait' and a.goal.distance_squared_to(target)>.25:
		a.goal = target
		plan.best = a.node.position.distance_to(target)
		plan.check = live.clock+3
	var arrived:bool = live.Agendas._move(live,a,dt,speed)
	a.activity = 'Waiting for a clear path' if a.agenda == 'wait' else label
	return arrived

static func _near(live,a:Dictionary,b:Dictionary,topic:String) -> bool:
	if b.is_empty() or not b.node.visible or b.get('sleeping',false): return false
	var p:Vector3 = a.node.position
	var q:Vector3 = b.node.position
	if p.distance_squared_to(q)>6.25: return false
	# Short sight checks are cached; no actor scans or raycasts per frame.
	if live.clock >= a.get('sight_at',0) or a.get('sight_key') != b.key:
		a.sight_at = live.clock+.35
		a.sight_key = b.key
		a.sight_clear = live.unobstructed(p+Vector3.UP*.9,q+Vector3.UP*.9)
	if not a.sight_clear: return false
	a.social_topic = topic
	a.social_partner = b.key
	return true

static func _face(a:Dictionary,b:Dictionary,dt:float) -> void:
	var delta:Vector3 = b.node.position-a.node.position
	a.node.rotation.y = lerp_angle(a.node.rotation.y,atan2(delta.x,delta.z),minf(1,dt*7))

static func tick(live,a:Dictionary,dt:float) -> void:
	a.erase('social_topic')
	a.erase('social_partner')
	a.node.task = -1
	var t:float = live.world._time
	var child:bool = a.title == 'Child'
	if child: a.node.visible = t>.24 and t<.77
	if not live.Agendas._active(live,a):
		live.Agendas._release(a)
		return
	if live.alarms.get(a.village,0)>live.clock or t<.24 or t>.77:
		var refuge:Vector3 = a.home
		if not child: refuge = a.square+Vector3((1 if a.seat%2 else -1)*(5+a.seat),0,0)
		_go(live,a,dt,'Taking shelter',refuge,3.2)
		return
	if live.clock<a.get('talk_after',0): return
	var friend:Dictionary = live.actors.get(a.friend,{})
	if t<.28 or (t>=.47 and t<.52) or t>.71:
		var kin:Dictionary = friend
		if a.has('household') and not a.small:
			kin = live.actors.get(a.village+'family/'+str((a.seat+2)%6),{})
		if _go(live,a,dt,'Sharing bread',a.home):
			a.node.task = 1
			if _near(live,a,kin,'meal'): _face(a,kin,dt)
	elif child:
		_play(live,a,friend,dt)
	else:
		_adult(live,a,friend,dt,t)

static func _adult(live,a:Dictionary,b:Dictionary,dt:float,t:float) -> void:
	var early:bool = a.seat<2
	var shop:bool = (early and t<.37) or (not early and t>=.52 and t<.61)
	if early and t>=.42 and t<.47:
		var plot:Vector3 = a.square+Vector3(-3,0,4+2*(a.seat%2))
		if _go(live,a,dt,'Sorting the harvest',plot):
			a.node.task = 3
			a.node.rotation.y = lerp_angle(a.node.rotation.y,-PI/2,minf(1,dt*7))
			_near(live,a,b,'work')
		return
	var stall := 'miller' if a.small else 'merchant'
	if live.cities.has(a.village): stall = 'city/merchant'+str(a.seat%2)
	var vendor:Dictionary = live.actors.get(a.village+stall,{})
	if shop and not vendor.is_empty() and vendor.node.visible and not vendor.get('sleeping',false):
		var target:Vector3 = vendor.node.position+Vector3(-.9 if a.seat%2==0 else .9,0,1.4)
		if _go(live,a,dt,'Buying provisions',target) and _near(live,a,vendor,'shopping'):
			_face(a,vendor,dt)
			a.node.task = 2
		return
	# Friends meet on opposite sides of a lane, then walk abreast to the next corner.
	var turn := floori((live.clock+(0 if early else 6))/14)
	var stop:Vector3 = a.home
	if turn%2:
		stop += Vector3(0,0,-3 if early else 3) if not a.small else Vector3(3,0,-1)
	if _go(live,a,dt,'Meeting a friend',stop) and _near(live,a,b,'friends'):
		_face(a,b,dt)
		var speaking:bool = floori(live.clock/2)%2 == a.seat%2
		a.activity = 'Swapping stories' if speaking else 'Listening'
		if speaking: a.node.task = 4

static func _play(live,a:Dictionary,b:Dictionary,dt:float) -> void:
	var beat := fmod(live.clock,36.0)
	# Keep the three-child tag ring, but skip the same team during hide-and-seek.
	if beat>=14 and beat<24 and not a.has('household'):
		if a.seat%2==0:
			b = live.actors.get(a.village+'child1',{})
		elif b.is_empty() or not b.node.visible:
			b = live.actors.get(a.village+'child0',{})
	if b.is_empty() or not b.node.visible:
		_go(live,a,dt,'Waiting for friends',a.home)
		return
	var lane:Vector3 = a.home
	var side := 1 if a.seat%2 else -1
	if beat>=24:
		# A pair tiptoe up to the grown-ups, wave, then scatter. No theft or damage.
		var adult:Dictionary = live.actors.get(a.village+'family/'+str(a.seat-2),{}) if a.has('household') else b
		if not adult.is_empty() and adult.node.visible and beat<31:
			var spot:Vector3 = adult.node.position+Vector3(0,0,1.35)
			if _go(live,a,dt,'Sneaking up',spot,2.8) and _near(live,a,adult,'trouble'):
				a.activity = 'Making faces'
				a.node.task = 4
				_face(a,adult,dt)
		else:
			_go(live,a,dt,'Running away',lane+Vector3(side*3,0,-4),4.3)
		return
	var close := _near(live,a,b,'play')
	if beat>=14:
		var seeker:bool = floori(live.clock/36)%2 == a.seat%2
		if seeker and beat<18:
			_go(live,a,dt,'Counting',lane,3.6)
			a.node.task = 6
		elif seeker:
			_go(live,a,dt,'Seeking',b.node.position+Vector3.RIGHT*side,3.8)
			if close: _face(a,b,dt)
		else:
			var hide:Vector3 = lane+Vector3(side*3,0,-4)
			if _go(live,a,dt,'Hiding',hide,4.1): _face(a,b,dt)
		return
	# Switch the pursuer on actual contact with a grace period for the escape.
	if a.get('it',a.seat%2==0):
		if close and live.clock>=a.get('safe_until',0) and a.node.position.distance_to(b.node.position)<1.25:
			a.it = false
			b.it = true
			b.safe_until = live.clock+1.1
		else:
			_go(live,a,dt,'Chasing',b.node.position,4.2)
			return
	var away:Vector3 = a.node.position-b.node.position
	away.y = 0
	var dodge:Vector3 = lane+(away.normalized()*3 if close else Vector3.ZERO)
	_go(live,a,dt,'Dodging',dodge,3.1)
