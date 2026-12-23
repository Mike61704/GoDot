extends RefCounted
## Threat lives on the opponent, never in the save. IDs, not Node references,
## let a dismissed spirit or an unloaded wolf immediately drop out of combat.
const RETALIATION := 3.5
const COMMIT := 1.15

func _alive(node:Node3D) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and node.is_visible_in_tree() and not node.is_queued_for_deletion()

func defenders(live) -> Array:
	var result := []
	var wolf:Node3D = live.wolf_friend.defender(live)
	if _alive(wolf): result.append(wolf)
	for spirit in live.conjure.defenders():
		# Predators act before Conjure.tick removes spirits that can no longer take damage.
		if live.clock>=spirit.end: continue
		if spirit.hp>0 and is_instance_valid(spirit.node) and _alive(spirit.node): result.append(spirit.node)
	return result

func harm(live, node:Node3D, amount:int) -> bool:
	if amount<=0 or not _alive(node): return false
	if live.wolf_friend.defender(live)==node: return live.wolf_friend.harm(live,amount)
	for spirit in live.conjure.defenders():
		if spirit.hp>0 and is_instance_valid(spirit.node) and spirit.node==node:
			return live.conjure.harm(live,spirit,amount)
	return false

func provoke(live, foe:Dictionary, node:Node3D, damage:int) -> void:
	if damage<=0 or foe.hp<=0 or not _alive(node): return
	foe.challenger = node.get_instance_id()
	foe.angry_until = live.clock + RETALIATION

func pick(live, foe:Dictionary, player:Vector3, radius:float) -> Node3D:
	return pick_filtered(live,foe,player,radius,Callable())

func pick_filtered(live, foe:Dictionary, player:Vector3, radius:float, eligible:Callable) -> Node3D:
	var here:Vector3 = foe.node.position
	if here.distance_squared_to(player)>3600: return null
	var party := defenders(live)
	if party.is_empty():
		foe.erase('opponent')
		return null
	var current:int = foe.get('opponent',0)
	var hit_by:int = foe.get('challenger',0) if live.clock < foe.get('angry_until',0) else 0
	var best := minf(radius,here.distance_to(player))
	# Only a player the predator can pursue may outscore a defender.
	if best<radius and eligible.is_valid() and not eligible.call(player): best = radius
	var chosen:Node3D
	for node:Node3D in party:
		var target := node.get_instance_id()
		var distance := here.distance_to(node.position)
		if distance>=radius or absf(here.y-node.position.y)>=3.5: continue
		if eligible.is_valid() and not eligible.call(node.position): continue
		# A nearby ally can intercept a chase even before its first strike.
		# Retaliation beats proximity. Stick to a swing instead of turning
		# between two allies every time they land alternating hits.
		var score := distance - (1.35 if target==current else .5)
		if target==hit_by: score -= radius
		if target==current and (live.clock < foe.get('engage_until',0) or foe.has('aim') or foe.has('tell') or foe.has('bite')):
			score -= 2*radius
		if score>=best: continue
		if not eligible.is_valid() and not live.unobstructed(here+Vector3.UP*.8,node.position+Vector3.UP*.8): continue
		chosen = node
		best = score
	if not chosen:
		foe.erase('opponent')
	elif chosen.get_instance_id()!=current:
		foe.opponent = chosen.get_instance_id()
		foe.engage_until = live.clock + COMMIT
	return chosen
