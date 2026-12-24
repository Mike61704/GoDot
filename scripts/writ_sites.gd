extends RefCounted
## Resolve against resident terrain, including player changes. Never generate or
## edit a region to make an objective fit. All stored points are foot positions.
const B=Blocks.Id
const SOIL=[B.GRASS,B.DIRT,B.SAND]
const CENTER=Vector3(.5,0,.5)

static func pack(p:Vector3) -> Array: return [p.x,p.y,p.z]
static func pos(a:Array) -> Vector3: return Vector3(a[0],a[1],a[2])
static func region(p:Vector3) -> Vector2i: return Vector2i(floori(p.x/256),floori(p.z/256))

static func free_space(live,p:Vector3,r:=.32) -> bool:
	var c:=Vector3i(p.floor())
	if live.floor_at(c.x,c.y,c.z,false)!=c.y or not live.clear_body(p,r): return false
	# Generated solid furniture uses layer 1, placed pieces use 19. Don't let
	# the player's own capsule change an offer while the sheet is open.
	var probe:=PhysicsShapeQueryParameters3D.new()
	probe.shape=BoxShape3D.new()
	probe.shape.size=Vector3(r*2,1.6,r*2)
	probe.transform.origin=p+Vector3.UP*.86
	probe.collision_mask=1|(1<<18)
	if live.world.player is CollisionObject3D: probe.exclude=[live.world.player.get_rid()]
	return live.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty()

static func available(live,p:Vector3,id:String,bell:=false) -> bool:
	# Used bells survive settlement for pack recovery. Their interaction wins
	# over every surface prop, so reserve both ends even after the writ closes.
	var links=live.state.get('bell_links')
	if not bell and links is Dictionary:
		for route in links.values():
			if not live.writs.field.hollows.Path.pair(route): continue
			for at in route:
				if pos(at).distance_squared_to(p)<36: return false
	for other in live.state.get('writs',{}).values():
		if not other is Dictionary or other.get('id')==id or not other.get('route') is Array: continue
		for a in other.route:
			if a is Array and a.size()==3 and pos(a).distance_squared_to(p)<36: return false
	return true

static func diggable(live,p:Vector3) -> bool:
	var c:=Vector3i(p.floor())
	if live.world.get_block_world(c.x,c.y-1,c.z) not in SOIL: return false
	if not Blocks.is_solid(live.world.get_block_world(c.x,c.y-2,c.z)): return false
	if live.world.get_block_world(c.x,c.y,c.z)!=B.AIR: return false
	if live.decor.supports(c+Vector3i.DOWN): return false
	return free_space(live,p,.43)

static func meadow(live,q:Dictionary,center:Vector3,near:int,far:int,stream:int) -> Vector3:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash([live.gen._seed,q.id,stream])
	for attempt in 360:
		var d:=Vector2.RIGHT.rotated(rng.randf_range(0,TAU))*rng.randf_range(near,far)
		var x:=floori(center.x+d.x)
		var z:=floori(center.z+d.y)
		var h:int=live.ground(x,z)
		if h<1: continue
		var p:=Vector3(x,h,z)+CENTER
		if region(p)!=region(pos(q.origin)) or not diggable(live,p) or not available(live,p,q.id): continue
		var clear:=true
		for side in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
			if not free_space(live,p+side):
				clear=false
				break
		if clear: return p
	return Vector3.INF

static func cache(live,q:Dictionary) -> Array:
	for i in 4:
		var mark:=meadow(live,q,pos(q.origin),34,74,i)
		if mark==Vector3.INF: continue
		var pit:=meadow(live,q,mark,14,39,10+i)
		if pit!=Vector3.INF: return [pack(mark),pack(pit)]
	return []

static func room_clear(live,nest:Vector3,door:Vector3) -> bool:
	var front:=(door-nest).normalized()
	var c:=Vector3i(nest.floor())
	if live.world.get_block_world(c.x,c.y-1,c.z)!=B.PLANKS: return false
	if not free_space(live,nest) or not free_space(live,nest-front) or not free_space(live,nest+front): return false
	# Allow a shut generated door, but not solid edits or placed furnishings
	# covering the approach, threshold or the first step inside.
	for at:Vector3 in [door+front,door,door-front]:
		if not live.clear_body(at,.3): return false
	return true

static func house(live,q:Dictionary) -> Array:
	var town=live.homes.get(q.town,live.hamlets.get(q.town))
	if not is_instance_valid(town): return []
	var lots:=[]
	for door in town.doors:
		var entry:Vector3=town.position+door.point
		var front:=Vector3.BACK*(-1 if door.point.z>0 else 1)
		lots.append([entry-front*3,entry])
	if live.hamlets.has(q.town):
		# Crofts have an open threshold, two tiles from the centre. Layouts
		# have changed; read the actual planked doorways rather than rerolling.
		for z in [-5,-4,-3,3,4,5]:
			for x in range(-9,10):
				var entry:Vector3=town.position+Vector3(x,0,z)
				var c:=Vector3i(entry.floor())
				if live.world.get_block_world(c.x,c.y-1,c.z)!=B.PLANKS: continue
				if not Blocks.is_solid(live.world.get_block_world(c.x-1,c.y,c.z)): continue
				if not Blocks.is_solid(live.world.get_block_world(c.x+1,c.y,c.z)): continue
				lots.append([entry+Vector3.BACK*signi(z)*2,entry])
	for i in lots.size():
		var lot:Array=lots[posmod(i+q.id.hash(),lots.size())]
		var nest:Vector3=lot[0]
		if not available(live,nest,q.id) or not room_clear(live,nest,lot[1]): continue
		return [pack(nest),pack(lot[1])]
	return []

# Recheck mutable terrain while the player is actually close. Re-anchor
# rather than granting proof, rebuilding a cottage or undoing an edit.
static func repair(live,q:Dictionary) -> Array:
	var at:=pos(q.target)
	if (q.field=='cache' and q.stage<2) or q.field in ['signal','wake','sting']:
		if diggable(live,at): return []
		var other:=meadow(live,q,at,4,30,40+int(q.stage))
		if other==Vector3.INF: return []
		var route:Array=q.route.duplicate(true)
		route[mini(1,q.stage)]=pack(other)
		return route
	if q.field=='brood' and not room_clear(live,at,pos(q.route[1])):
		return house(live,q)
	return []
