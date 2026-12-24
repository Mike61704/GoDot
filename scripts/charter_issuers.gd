extends RefCounted
## A resident's offer is stable for a week, independent of meeting order.
## Talk always comes first. Only the follow-up prompt opens the journal.
const Court = preload('res://scripts/court_dialogue.gd')
const Shift = preload('res://scripts/shop_shift.gd')
const ROLES = {
	blacksmith='smith', healer='apothecary', farmer='grocer',
	merchant='merchant', hunter='stable', innkeeper='innkeeper'
}

static func resident(a:Dictionary) -> Dictionary:
	return {royal=false,town=a.village,node=a.node,key=a.key,channel='resident',role='resident',issuer=Court.display_role(a)}

static func shop(a:Dictionary) -> Dictionary:
	# Road merchants share a ledger, but have no permanent home or actor key.
	if a.get('group') not in ['town','citizen']: return {}
	if not Shift.keeper(a) and not (a.kind=='innkeeper' and (a.group=='town' or a.has('stag'))): return {}
	return {royal=false,town=a.village,node=a.node,key=a.key,channel='shop',role=ROLES[a.kind],issuer=Court.display_role(a)}

static func has_posting(live,key:String) -> bool:
	# Ward tenants can move out permanently. Honour old jobs but issue no new ones.
	if '/ward/' in key: return false
	return WorldGen._hash2(live.gen._seed,key.hash(),live.writs.week(live.world._day))%3==0

static func available(live,a:Dictionary) -> bool:
	if a.get('group')!='citizen' or a.get('steward',false) or a.get('title') in ['King','Child','Traveler','Tower archer']: return false
	if Shift.keeper(a) or (a.has('stag') and a.kind=='innkeeper'): return false
	var jobs:Dictionary = live.writs.active(live)
	for id in jobs:
		var q = jobs[id]
		if not q is Dictionary or q.get('issuer_key')!=a.key or q.get('channel')!='resident': continue
		if q.get('id')==id and q.get('town')==a.village and live.writs.valid(q) and not live.writs.paid(live,id): return true
	# offers() rechecks reach through this function. Probe its underlying
	# deck instead, stopping at the first usable request (usually delivery).
	return has_posting(live,a.key) and not live.writs.Charters.postings(live,resident(a),-1,true).is_empty()

static func near_actor(live,a:Dictionary) -> bool:
	var node = a.get('node')
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_visible_in_tree(): return false
	if a.get('sleeping',false) or live.alarms.get(a.village,0)>live.clock: return false
	var p:Vector3 = live.world.player.global_position-Vector3.UP*.85
	if p.distance_to(node.position)>=3.3: return false
	if Shift.keeper(a) and not Shift.available(live,a): return false
	if a.get('stag')=='tap' and live.Life.Stag.at_bar(a,p):
		return live.unobstructed(p+Vector3.UP*1.55,node.position+Vector3.UP*1.5)
	return live.unobstructed(p+Vector3.UP*.55,node.position+Vector3.UP*1.35)

# The Archmage belongs to the streamed guild room, not the actor registry.
static func guild(live) -> Dictionary:
	var hall = live.mage_hall
	return {royal=false,town=hall.HOME,node=hall.lesson.master,key=hall.HOME+'guild/archmage',channel='guild',role='mage',issuer='Archmage'}

static func stable(live) -> Dictionary:
	var yard = live.castle_stable
	if not is_instance_valid(yard.stall): return {}
	return {royal=false,town=yard.HOME,node=yard.stall.keeper,key=yard.HOME+'castle/stable',channel='shop',role='stable',issuer='Stable keeper'}

static func in_reach(live,source:Dictionary) -> bool:
	if live.health<=0 or live.world.player_held_by_stream or (live.world is WorldRoot and not live.world._inv_loaded): return false
	var node = source.get('node')
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_visible_in_tree(): return false
	if source.get('channel')=='guild':
		return source==guild(live) and live.arcana.joined(live) and live.mage_hall.near_master(live)
	if source.get('key')==live.castle_stable.HOME+'castle/stable':
		# The stall's solid collider encloses its keeper. Check the actual sign ray.
		var yard = live.castle_stable
		return source==stable(live) and live.alarms.get(yard.HOME,0)<=live.clock and yard._counter_open(live,yard.stall)
	var a:Dictionary = live.actors.get(source.get('key',''),{})
	if a.is_empty() or a.get('node')!=node: return false
	match source.get('channel'):
		'resident': return available(live,a) and source==resident(a) and near_actor(live,a)
		'shop': return source==shop(a) and near_actor(live,a)
	return false

static func follow_up(live,a:Dictionary,bind:String,role:String,use:bool) -> String:
	# A double-tap must not cut off the first line or skip straight to a job.
	var elapsed:float = live.clock-a.get('charter_talk',-INF)
	if elapsed<.4: return ''
	if elapsed<10:
		if use:
			a.erase('charter_talk')
			var source := resident(a)
			if in_reach(live,source): live.open_character(source)
			else: live.say('Come closer to ask about work.')
		return bind+'   Ask '+role+' about work'
	if use: a.charter_talk=live.clock
	return ''
