extends RefCounted
## Only the order and supported feet belong in living.json. A streamed or
## remounted horse starts a fresh stride and replans from its actual position.
const Audio = preload('res://scripts/play_audio.gd')
const STOP := 7.0
const START := 8.5
const TURN_RADIUS := 1.2
var gait := preload('res://scripts/horse_ride_gait.gd').new()
var motion := preload('res://scripts/horse_ride_motion.gd').new()
var path := []
var destination := Vector3.ZERO
var replan := 0.0
var moving := false

# Prefer the trailing side. Never force a region load or spawn on a
# canopy, in a building collider, in water or on another horse.
static func landing(live,p:Vector3) -> Vector3:
	var world=live.world
	var probe:=PhysicsShapeQueryParameters3D.new()
	probe.shape=BoxShape3D.new()
	probe.shape.size=Vector3(2.4,2.65,2.4)
	probe.collision_mask=1
	for i in 16:
		var dir:=Vector3.BACK.rotated(Vector3.UP,world.player.view_yaw+i*TAU/16)
		var q:Vector3=(p+dir*8).floor()+Vector3(.5,0,.5)
		var x:=floori(q.x)
		var z:=floori(q.z)
		q.y=live.floor_at(x,roundi(p.y),z,true)
		if q.y<=0 or q.y+3>WorldGen.REGION_HEIGHT: continue
		if world.get_block_world(x,int(q.y)-1,z) in [-1,Blocks.Id.LEAF,Blocks.Id.LOG]: continue
		if not live.clear_body(q,.9) or not live.clear_body(q+Vector3.UP,.9): continue
		if not live.unobstructed(p+Vector3.UP*1.4,q+Vector3.UP*1.4): continue
		probe.transform.origin=q+Vector3.UP*1.38
		if not live.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty(): continue
		var occupied:=false
		for other in live.actors.values():
			if q.distance_to(other.node.position)<2.6:
				occupied=true
				break
		if not occupied: return q
	return Vector3.INF

# The muzzle and tail swing well outside the hoofprint in a turn. Keep
# chest-height obstacles clear while leaving the first layer step-able.
var chest:=PhysicsShapeQueryParameters3D.new()

func _init() -> void:
	chest.shape=BoxShape3D.new()
	chest.shape.size=Vector3(2*TURN_RADIUS,.8,2*TURN_RADIUS)
	chest.collision_mask=1

func _can_turn(live,q:Vector3) -> bool:
	for x in range(floori(q.x-TURN_RADIUS),floori(q.x+TURN_RADIUS)+1):
		for z in range(floori(q.z-TURN_RADIUS),floori(q.z+TURN_RADIUS)+1):
			if Blocks.is_solid(live.world.get_block_world(x,roundi(q.y)+1,z)): return false
	chest.transform.origin=q+Vector3.UP*1.5
	return live.get_world_3d().direct_space_state.intersect_shape(chest,1).is_empty()

# A rider can park flank-on with only .39 clearance. Shift the turn box
# just past that limit, covering the full leading edge of a level sidestep.
# Keep the current heading until there's room to swing the head and tail.
func _sidestep(live,start:Vector3,target:Vector3) -> Vector3:
	var best:=start
	var reach:=TURN_RADIUS-.39+.01
	# Mid-stride the full probe can hit the opposite wall. Shorten the
	# displacement, not the turn box, to finish moving into the clear strip.
	for distance in [reach,reach*.5]:
		for side in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			var candidate:Vector3=start+side*distance
			if best!=start and candidate.distance_squared_to(target)>=best.distance_squared_to(target): continue
			if _can_turn(live,candidate): best=candidate
		if best!=start: break
	return best

# LivingWorld.detour fits pedestrians but will route a horse's head into
# the inside corner. Search a bounded local patch with turning room instead.
func _route(live,q:Vector3,p:Vector3,stop:float) -> Array:
	var start:=q.floor()+Vector3(.5,0,.5)
	var parent:={start:start}
	var queue:=[start]
	var best:=start
	for i in 80:
		if i>=queue.size(): break
		var here:Vector3=queue[i]
		if here.distance_squared_to(p)<best.distance_squared_to(p): best=here
		if best.distance_to(p)<=stop or best.distance_to(start)>5: break
		for dir in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			var next:Vector3=here+dir
			next.y=live.floor_at(floori(next.x),roundi(next.y),floori(next.z),true)
			if next.y<1 or parent.has(next) or not _can_turn(live,next): continue
			parent[next]=here
			queue.append(next)
	var result:=[]
	while best!=start:
		result.push_front(best)
		best=parent[best]
	return result

func advance(live,a:Dictionary,p:Vector3,dt:float,called:=false) -> void:
	var horse:Node3D=a.node
	var start:=horse.position
	var goal:=Vector3(p.x,start.y,p.z)
	var gap:=goal.distance_to(start)
	var stop:=2.85 if called else STOP
	moving=gap>(stop+.01 if called or moving else START)
	if not moving or p.distance_to(destination)>10: path.clear()
	while not path.is_empty() and start.distance_to(path[0])<.09: path.pop_front()
	var target:Vector3=goal if path.is_empty() else path.front()
	target.y=start.y
	# Fan out instead of converging on the leading horse's tracks.
	var nearby:Array[Vector3]=[]
	if moving:
		for key in live.state.steeds:
			if key==a.key or not live.actors.has(key): continue
			var other:Vector3=live.actors[key].node.position
			if start.distance_to(other)>=3.2: continue
			nearby.append(other)
			var toward:=start.direction_to(target)
			var side:=toward.cross(Vector3.UP)
			if toward.dot(other-start)>0 and absf(side.dot(other-start))<2.2:
				if side.dot(other-start)>0: side=-side
				target=start+side+toward*.45
	var speed:=minf(11,2.6+(gap-stop)*1.4)
	var travel:=minf(gap-stop,move_toward(motion.velocity.length(),speed,dt*22)*dt) if moving else 0.0
	var recovering:=moving and not _can_turn(live,start)
	if recovering:
		target=_sidestep(live,start,target)
	elif moving:
		var dir:=start.direction_to(target)
		var yaw:=atan2(-dir.z,dir.x)
		horse.rotation.y=rotate_toward(horse.rotation.y,yaw,dt*7)
		if absf(angle_difference(horse.rotation.y,yaw))>1: travel=0.0
	while travel>0:
		var offset:=horse.position.move_toward(target,minf(.14,travel))-horse.position
		offset.y=0
		if offset.is_zero_approx(): break
		var next:=motion._step(live,horse.position,offset,0 if recovering else 1)
		if next==horse.position or (not recovering and not _can_turn(live,next)):
			if live.clock>=replan:
				replan=live.clock+.55
				destination=p
				path=_route(live,horse.position,p,stop)
			break
		var blocked:=false
		for other in nearby:
			if next.distance_to(other)<minf(2.1,horse.position.distance_to(other)):
				blocked=true
				break
		if blocked: break
		horse.position=next
		target.y=next.y
		travel-=.14
	var delta:=horse.position-start
	delta.y=0
	motion.velocity=delta/dt
	if not delta.is_zero_approx(): motion.lower_head(live.world,horse.position,dt)
	if gait.pose(null,horse,motion,dt): Audio.emit(live.field,'rpg.hoof',horse.position,.08)
