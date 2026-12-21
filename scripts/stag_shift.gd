extends RefCounted

# Positions are relative to GuildFittings.inn. Leave the entrance and the
# travelers' places at the two inner table ends open.
const Street = preload("res://scripts/guild_street.gd")
const POSTS = {
	"tap": ["innkeeper","Bartender",Vector3(0,0,-2.65)],
	"server": ["innkeeper","Server",Vector3(1,0,-.64)],
	"dinerWest": ["villager","Patron",Vector3(-2.68,0,.49)],
	"dinerEast": ["villager","Patron",Vector3(2.68,0,.49)],
}

static func clear(live,p:Vector3) -> bool:
	var c := Vector3i(p.floor())
	if not live.world.regions.get(Vector2i(c.x>>8,c.z>>8)) is Dictionary: return false
	return Blocks.is_solid(live.world.get_block_world(c.x,c.y-1,c.z)) and live.clear_body(p,.29)

static func at_bar(a:Dictionary,p:Vector3) -> bool:
	var offset:Vector3 = p-a.home
	return absf(offset.x)<.75 and offset.z>1.5 and offset.z<2.8

static func unload(live,key:String):
	for id in POSTS:
		if live.actors.has(key+id): live.remove_actor(key+id)

static func start(a:Dictionary,id:String):
	a.stag = id
	if id=="server":
		a.side = 1
		a.phase_name = "collect"
	elif id=="tap":
		a.node.task = 1
		a.shop_action = "serve"
	else:
		a.drink_until = 0.0

static func tick(live,a:Dictionary,dt:float):
	if not live.homes.has(a.village):
		live.remove_actor(a.key)
		return
	a.node.visible = clear(live,a.node.position)
	if not a.node.visible: return
	if a.stag=="tap": return
	if a.stag!="server":
		a.meal.visible = live.clock<a.drink_until
		a.activity = "Supper" if a.meal.visible else "Waiting for a drink"
		a.node.task = 1 if a.meal.visible else -1
		return
	if live.clock<a.pause: return
	a.meal.hide()
	a.erase("shop_action")
	a.node.task = -1
	if live.clock<a.get("talk_after",0): return
	var inn:Vector3 = a.square+Street.center(1)
	var side:int = a.side
	var table := inn+Vector3(1.78*side,0,.43)
	var counter := inn+Vector3(side,0,-.64)
	var aisle := inn+Vector3(0,0,.20)
	var guest:Dictionary = live.actors.get(a.village+("dinerEast" if side>0 else "dinerWest"),{})
	var serving:bool = a.phase_name=="deliver"
	if serving and (guest.is_empty() or not guest.node.visible or not clear(live,table)):
		a.phase_name = "return"
		serving = false
	a.goal = table if serving else (aisle if a.phase_name=="cross" else counter)
	a.activity = "Bringing drinks" if serving else "Returning to the bar"
	var pos:Vector3 = a.node.position
	if pos.distance_to(a.goal)>.01:
		# Short, flat aisle: never step up on a table or detour outside the inn.
		var next := pos.move_toward(a.goal,minf(.12,dt*1.65))
		if not clear(live,next):
			a.pause = live.clock+1
			a.activity = "Waiting for a clear path"
			# Abandon an inaccessible counter via the aisle. If the aisle
			# itself is blocked, refill on this side and retry next round.
			match a.phase_name:
				"deliver": a.phase_name = "return"
				"collect", "return": a.phase_name = "cross"
				"cross": a.phase_name = "collect"
			return
		a.meal.visible = serving
		a.node.position = next
		a.node.rotation.y = lerp_angle(a.node.rotation.y,atan2(next.x-pos.x,next.z-pos.z),minf(1,dt*9))
		return
	match a.phase_name:
		"collect":
			a.node.task = 1
			a.activity = "Filling tankards"
			a.node.rotation.y = PI+side*.4
			a.pause = live.clock+1.65
			a.phase_name = "deliver"
		"deliver":
			a.node.rotation.y = side*.45
			a.node.task = 1
			a.shop_action = "serve"
			a.activity = "Serving drinks"
			a.pause = live.clock+2.1
			guest.drink_until = live.clock+9
			a.phase_name = "return"
		"return": a.phase_name = "cross"
		"cross":
			a.side = -side
			a.phase_name = "collect"
