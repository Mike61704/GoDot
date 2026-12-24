extends RefCounted

# Transient intent only. Never reserve stock or persist a node across streaming.
const LABEL = {
	'market':'Buying provisions', 'visit':'Visiting a neighbour', 'errand':'Running supplies',
	'meal':'Breaking for bread', 'shelter':'Taking shelter', 'work':'Working',
	'wait':'Waiting for a clear path'
}
const LINES = {
	'market':'A loaf and a handful of onions. That should see us through.',
	'visit':'I promised to call on a neighbour.', 'errand':'These supplies are spoken for.',
	'meal':'Even a short rest makes the bread taste better.',
	'shelter':'Time to get under cover.', 'wait':'The way is blocked. I’ll wait here.'
}

# Optional citizen interaction before court_dialogue.talk. No substituted voice:
# recorded court lines have different text. Shops always use their own panel.
static func talk(live,a:Dictionary) -> bool:
	if a.group != 'citizen' or not LINES.has(a.get('agenda','')): return false
	if a.title=='Child' or a.get('last_spoken_agenda','')==a.agenda: return false
	if live.alarms.get(a.village,0) > live.clock: return false
	if live.clock >= a.get('talk_after',0):
		var role := preload('res://scripts/court_dialogue.gd').display_role(a)
		live.say(role+': '+LINES[a.agenda])
		live.speech.own(live,a)
		a.last_spoken_agenda=a.agenda
		a.talk_after = live.until
	return true

# Reuse the existing positional mixer's distance, visibility and cooldown gates.
static func feed_cue(a:Dictionary) -> String:
	if a.get('agenda') != 'forage' or a.node.position.distance_to(a.goal) > .46: return ''
	return a.kind+'.feed'

static func _release(a:Dictionary) -> bool:
	if a.has('agenda'):
		a.erase('agenda')
		a.erase('plan')
		a.erase('waypoints')
		if a.group == 'town': a.erase('activity')
		if a.group == 'citizen':
			a.pause = 0
			a.activity = a.title
			a.node.task = -1
	return false

static func resident(live,a:Dictionary,dt:float) -> bool:
	if a.has('friend'):
		preload('res://scripts/social57.gd').tick(live,a,dt)
		return true
	var t:float = live.world._time
	if live.ShopShift.keeper(a):
		if live.alarms.get(a.village,0) > live.clock or not _loaded(live,a.node.position):
			_release(a)
			live.ShopShift.stop(a)
			return true
		if a.group == 'citizen':
			live.ShopShift.city_tick(live,a,dt)
			return true
		if live.ShopShift.duty(t): return _release(a)
	if a.group == 'town':
		# Leave shift(), the concert, sleep and the dedicated doorway route intact.
		if a.kind in ['guard','bard'] or a.routine != 'work' or a.sleeping or a.has('route'):
			return _release(a)
		if not live.homes.has(a.village) or t < .24 or t > .78 or (t > .30 and t < .57) or (t > .59 and t < .76 and a.kind in live.CONCERT):
			return _release(a)
	elif a.title not in ['Villager','Crofter','Miller'] or a.watch:
		return false
	elif not live.cities.has(a.village) and not live.hamlets.has(a.village):
		return _release(a)
	if live.alarms.get(a.village,0) > live.clock or not _active(live,a): return _release(a)
	if a.group == 'citizen' and live.clock < a.get('talk_after',0): return true
	var id:int = posmod(a.key.hash(),997)
	var time := t - (id%13)*.002
	var action := 'work'
	if time < .23 or time > .75: action = 'shelter'
	elif time < .29 or (time >= .47 and time < .52): action = 'meal'
	elif time < .38: action = 'market' if id%2 else 'errand'
	elif time >= .52 and time < .61: action = 'errand' if id%2 else 'market'
	elif time >= .61 and time < .71: action = 'visit'
	var plan:Dictionary = a.get('plan',{})
	if plan.has('peer') and live.actors.has(plan.peer) and a.agenda != 'wait':
		var contact:Dictionary = live.actors[plan.peer]
		if not contact.node.visible or contact.node.position.distance_to(a.goal) > 3.5: plan.retry = 0
	if plan.get('slot') != action or live.clock >= plan.get('retry',INF) or not live.actors.has(plan.get('peer',a.key)):
		var slot := action
		var goal:Vector3 = a.home
		if action == 'shelter' and a.group == 'citizen':
			var district = live.cities.get(a.village,live.hamlets.get(a.village))
			var closest := INF
			for door in district.doors:
				var entry:Vector3 = a.square + door.point
				var d:float = entry.distance_to(a.home)
				if d < closest:
					closest = d
					goal = entry + Vector3(0,0,signf(door.point.z)*1.3)
		if action == 'work' and a.group == 'citizen' and a.circuit.size() > 1: goal = a.square + a.circuit[1]
		var peer := {}
		if action in ['market','visit','errand']:
			peer = _contact(live,a,action)
			if not peer.is_empty():
				goal = peer.node.position + Vector3.RIGHT.rotated(Vector3.UP,id%8*PI/4)*1.55
			else: action = 'work'
		plan = _begin(live,a,slot,goal)
		if slot != action:
			a.agenda = action
			plan.retry = live.clock + 8
		if not peer.is_empty(): plan.peer = peer.key
	var arrived := _move(live,a,dt,2.25)
	a.activity = LABEL[a.agenda]
	if a.group == 'citizen': a.node.task = (1 if a.agenda == 'meal' else a.job) if arrived and a.agenda in ['work','meal'] else -1
	if arrived and plan.has('peer'):
		var shop:Dictionary = live.actors[plan.peer]
		var delta:Vector3 = shop.node.position - a.node.position
		if a.agenda in ['market','errand'] and not plan.has('served') and delta.length()<3.25:
			if live.ShopShift.keeper(shop) and live.ShopShift.available(live,shop):
				shop.customer = a.key
				shop.customer_until = live.clock+3
				plan.served = true
		a.node.rotation.y = lerp_angle(a.node.rotation.y,atan2(delta.x,delta.z),minf(1,dt*6))
	return true

static func _contact(live,a:Dictionary,action:String) -> Dictionary:
	var best := {}
	var distance := 50.0
	for b in live.actors.values():
		if b.key == a.key or b.get('village') != a.village or b.get('sleeping',false) or not b.node.visible: continue
		if b.has('household') or b.get('title','') in ['Traveler','Child','King']: continue
		if b.kind not in ['farmer','merchant','blacksmith','healer','innkeeper','villager']: continue
		if action == 'market' and b.kind != 'merchant' and b.get('title') != 'Miller': continue
		if action == 'errand' and b.kind not in ['farmer','blacksmith','merchant']: continue
		var d:float = b.node.position.distance_to(a.node.position)
		if d < distance:
			best = b
			distance = d
	return best

static func _active(live,a:Dictionary) -> bool:
	var pos:Vector3 = a.node.position
	if not a.node.visible or not live.world.player or pos.distance_squared_to(live.world.player.global_position) > 3600: return false
	return _loaded(live,pos)

static func _loaded(live,pos:Vector3) -> bool:
	var region:Variant = live.world.regions.get(Vector2i(floori(pos.x)>>8,floori(pos.z)>>8))
	return region is Dictionary and region.has('heightmap')

static func _begin(live,a:Dictionary,slot:String,goal:Vector3) -> Dictionary:
	a.erase('waypoints')
	a.plan = {'slot':slot,'check':live.clock+3,'best':a.node.position.distance_to(goal)}
	a.agenda = slot
	a.goal = goal
	return a.plan

static func _move(live,a:Dictionary,dt:float,speed:float) -> bool:
	var plan:Dictionary = a.plan
	var gap:float = a.node.position.distance_to(a.goal)
	if live.clock >= plan.check and gap > .46 and a.agenda != 'wait':
		if gap >= plan.best - .25 or not _loaded(live,a.goal):
			a.goal = a.node.position
			a.agenda = 'wait'
			plan.retry = live.clock + 6 + posmod(a.key.hash(),5)
		plan.best = gap
		plan.check = live.clock + 3
	live.walk(a,dt,speed)
	return gap <= .46 and a.agenda != 'wait'

# Wolves keep the existing hunt. Other animals choose a new patch only on
# changing needs; sight checks run at low frequency, not every physics frame.
static func animal(live,a:Dictionary,p:Vector3,dt:float) -> bool:
	if a.kind == 'wolf': return false
	if not _active(live,a): return _release(a)
	var here:Vector3 = a.node.position
	var id:int = posmod(a.key.hash(),997)
	var shy:bool = a.kind in ['deer','rabbit','robin']
	if a.get('flee_until',0) > live.clock or (shy and here.distance_to(p) < 4):
		a.danger = p
		a.alert_end = live.clock + 1.25
	elif live.clock >= a.get('sense',0):
		a.sense = live.clock + .48 + .02*(id%7)
		for b in live.actors.values():
			if b.kind != 'wolf' and b.group not in ['enemy','boss']: continue
			var pos:Vector3 = b.node.position
			if pos.distance_squared_to(here) < 64 and live.unobstructed(here+Vector3.UP*.65,pos+Vector3.UP):
				a.danger = pos
				a.alert_end = live.clock + 2
				break
	var t:float = live.world._time
	var cycle := floori(t*48+float(id%9)/10)
	var slot := 'forage'
	if live.clock < a.get('alert_end',0): slot = 'flee'
	elif t < .22 or t > .79 or (cycle+id)%7 == 0: slot = 'rest'
	elif (cycle+id)%3 == 0: slot = 'herd'
	var plan:Dictionary = a.get('plan',{})
	if slot != plan.get('slot') or live.clock >= plan.get('retry',INF) or (slot != 'rest' and cycle != plan.get('cycle')):
		var requested := slot
		var target:Vector3 = a.home
		if slot == 'flee':
			var away:Vector3 = here - a.danger
			away.y = 0
			if away.is_zero_approx(): away = Vector3.RIGHT
			target = here + away.normalized()*6
		elif slot == 'herd':
			var closest := 18.0
			for b in live.actors.values():
				if b.key == a.key or b.kind != a.kind or b.home.distance_to(a.home)>18: continue
				var d:float = b.node.position.distance_to(here)
				if d < closest:
					closest = d
					target = b.node.position + Vector3.RIGHT.rotated(Vector3.UP,id%8*PI/4)*2
			if closest == 18: slot = 'forage'
		if slot == 'forage': target = _patch(live,a.home,id+cycle)
		plan = _begin(live,a,requested,target)
		a.agenda = slot
		plan.cycle = cycle
		if slot == 'flee': plan.retry = live.clock + .65
	var arrived := _move(live,a,dt,4.0 if slot == 'flee' else 1.3)
	if arrived and a.agenda == 'rest': live.Animals.pose(a.node,a.phase*.3,0,.18)
	elif arrived and a.agenda == 'herd': live.Animals.pose(a.node,a.phase,0,0)
	return true

static func _patch(live,home:Vector3,seed_id:int) -> Vector3:
	for i in 6:
		var offset := Vector3.RIGHT.rotated(Vector3.UP,(seed_id+i)*2.4)*(2+(seed_id+i)%5)
		var x := floori(home.x+offset.x)
		var z := floori(home.z+offset.z)
		if not _loaded(live,Vector3(x,0,z)): continue
		var h:int = live.floor_at(x,roundi(home.y),z,true)
		if h == -9999: continue
		if live.world.get_block_world(x,h-1,z) in [Blocks.Id.GRASS,Blocks.Id.DIRT]: return Vector3(x+.5,h,z+.5)
	return home
