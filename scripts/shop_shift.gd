extends RefCounted

const OPEN = 8 * 60
const CLOSE = 16 * 60

# Match the HUD's rounding, including the last half-minute of the day.
static func minute(t:float) -> int:
	return roundi(t * 1440.0) % 1440

static func duty(t:float) -> bool:
	var now := minute(t)
	# Leave at 6:10, after breakfast and before the long walk to Guild Street.
	return now >= 6*60+10 and now < CLOSE

static func keeper(a:Dictionary) -> bool:
	if a.group == 'town': return a.kind in ['merchant','blacksmith','healer','farmer','hunter']
	if a.group != 'citizen' or a.kind not in ['merchant','blacksmith']: return false
	return a.has('quartermaster_yaw') or a.key == a.village+'court/smith' or a.key.begins_with(a.village+'city/')

static func station(live,a:Dictionary) -> Vector3:
	if a.group == 'citizen': return a.home
	var i:int = live.Street.JOBS.find(a.kind)
	return a.square + live.Street.center(i) + live.STATIONS[i]*(1 if i<4 else -1)

static func available(live,a:Dictionary) -> bool:
	var now := minute(live.world._time)
	if live.alarms.get(a.village,0) > live.clock: return false
	if not a.has('quartermaster_yaw') and (now < OPEN or now >= CLOSE): return false
	return a.node.position.distance_to(station(live,a)) < 2.6 and live.Agendas._loaded(live,a.node.position)

static func stop(a:Dictionary) -> void:
	a.erase('shop_action')
	a.erase('shop_label')
	a.tending = false
	a.node.task = -1

# The second position faces stock in GuildFittings or the city display.
const STOCK = {
	'blacksmith':Vector3(.55,0,-1.65), 'merchant':Vector3(1.2,0,0),
	'farmer':Vector3(.8,0,1.4), 'healer':Vector3(-.72,0,-1.5),
	'hunter':Vector3(-1.25,0,0)
}
const FACING = {'blacksmith':PI,'merchant':PI/2,'farmer':PI/2,'healer':PI,'hunter':-PI/2}
const JOB = {'blacksmith':'Forging tools','merchant':'Weighing goods','farmer':'Baking bread','healer':'Brewing remedies','hunter':'Mending tack'}

# Passive work is silent. Only the real trade panel changes inventory or plays a receipt.
static func work(live,a:Dictionary,dt:float) -> void:
	var post := station(live,a)
	var city:bool = a.group == 'citizen'
	var side := signf(post.x-a.square.x)
	var customer:Vector3 = live.world.player.global_position
	var here:Vector3 = a.node.position
	if here.distance_to(customer)>3.3 and live.clock<a.get('customer_until',0):
		var visitor:Dictionary = live.actors.get(a.customer,{})
		if not visitor.is_empty() and visitor.node.visible: customer = visitor.node.position
	var serving:bool = here.distance_to(customer)<3.3 and available(live,a) and live.unobstructed(here+Vector3.UP,customer+Vector3.UP*.5)
	var stock:bool = not serving and fposmod(live.clock+posmod(a.key.hash(),14),14.0)<5
	var offset:Vector3 = STOCK[a.kind]
	if city: offset = Vector3(0,0,-1.65) if a.kind=='merchant' else Vector3(-1,0,-.6)
	a.goal = post + offset if stock else post
	if serving: a.goal = here
	if here.distance_to(a.goal)>.46:
		stop(a)
		live.walk(a,dt,1.65)
		return
	var i:int = live.Street.JOBS.find(a.kind)
	var yaw:float = [-PI/2,PI,PI,-PI/2,0.0,PI,PI,PI/2][i]
	if stock: yaw = FACING[a.kind]
	if city: yaw = side*PI/2 if a.kind=='merchant' else (-PI/2 if stock else 0.0)
	if serving: yaw = atan2(customer.x-here.x,customer.z-here.z)
	a.node.rotation.y = lerp_angle(a.node.rotation.y,yaw,minf(1,dt*6))
	a.node.rotation.z = 0
	a.node.task = i
	a.tending = stock
	a.shop_action = 'serve' if serving else ('stock' if stock else 'craft')
	a.shop_label = 'Serving a customer' if serving else ('Sorting stock' if stock else JOB[a.kind])

static func city_tick(live,a:Dictionary,dt:float) -> void:
	var t:float = live.world._time
	if a.key == a.village+'court/smith':
		# Keep the original anvil work and writ contact, not the capital commute.
		live.Life.tick(live,a,dt)
		return
	if a.has('quartermaster_yaw'):
		# The gate watch has no commute. Keep the lane clear even when serving.
		var customer:Vector3 = live.world.player.global_position
		var delta:Vector3 = customer-a.node.position
		var serving:bool = delta.length()<3.3 and live.unobstructed(a.node.position+Vector3.UP,customer+Vector3.UP*.5)
		var facing:float = atan2(delta.x,delta.z) if serving else a.quartermaster_yaw
		a.node.rotation.y = lerp_angle(a.node.rotation.y,facing,minf(1,dt*6))
		a.node.task = a.job
		a.shop_label = a.title
		return
	if duty(t):
		work(live,a,dt)
		return
	stop(a)
	# Meet the opposite stallholder in the market lane, not back at the counter.
	var side := signf(a.home.x-a.square.x)
	a.goal = Vector3(a.square.x+side,a.home.y,a.home.z) if a.kind=='merchant' else a.square+Vector3(-12,0,10.5)
	# Break up the gathering at dusk; keep the square clear overnight.
	if minute(t) < CLOSE or minute(t) >= 19*60:
		a.goal = a.home + Vector3.BACK*3.5
	if a.node.position.distance_to(a.goal)>.46: live.walk(a,dt,2.25)
	else: a.node.rotation.y = -side*PI/2 if a.kind=='merchant' else 0.0
