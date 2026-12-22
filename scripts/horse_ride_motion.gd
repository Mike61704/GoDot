extends RefCounted
## Only supported positions are checkpoints. Flight is transient, not save data.
const HIP:=Vector3.UP*.85
const GRAVITY:=23.0
var flying:=false
var held:=false
var vertical:=0.0
var launch:=Vector3.ZERO
var velocity:=Vector3.ZERO

func advance(live,q:Vector3,wish:Vector3,delta:float,rise:int,height:float) -> Vector3:
	var dt:=minf(.1,delta)
	var jump:=Input.is_action_pressed('jump')
	if not flying:
		var brake:=velocity.dot(wish)<=0 or wish.length_squared()<velocity.length_squared()
		velocity=velocity.move_toward(wish,(36.0 if brake else 26.0)*dt)
		if jump and not held and _room(live,q+Vector3.UP*.3):
			# A standing start can push off; a running jump keeps its heading
			# and full approach speed even after releasing the movement key.
			if velocity.length_squared()<wish.length_squared()*.16 and velocity.dot(wish)>=0:
				velocity=wish*.4
			launch=q
			vertical=sqrt(2*GRAVITY*height)
			flying=true
	held=jump
	var steps:=maxi(1,ceili(dt*maxf(velocity.length(),absf(vertical)+GRAVITY*dt)/.15))
	for i in steps:
		var offset:=velocity*dt/steps
		if flying:
			q=_flight(live,q,offset,dt/steps)
		elif not offset.is_zero_approx():
			var next:=_step(live,q,offset,rise)
			if next==q:
				velocity=Vector3.ZERO
				break
			q=next
	return q

# clear_body rounds to whole layers. Sweep the floor and rider's crown
# separately so even a fraction of a block of overlap is rejected.
func _room(live,q:Vector3) -> bool:
	if q.y<1 or q.y+2.8>WorldGen.REGION_HEIGHT: return false
	var low:=Vector3(q.x,floorf(q.y),q.z)
	var high:=Vector3(q.x,ceilf(q.y+2.8)-2,q.z)
	if not live.clear_body(low,.39) or not live.clear_body(high,.39): return false
	var player=live.world.player
	return not player.test_move(Transform3D(player.basis,q+HIP+Vector3.UP*.02),Vector3.UP*1.05)

func _flight(live,q:Vector3,offset:Vector3,dt:float) -> Vector3:
	if not offset.is_zero_approx():
		if _room(live,q+offset): q+=offset
		else: velocity=Vector3.ZERO
	var next:=q+Vector3.UP*(vertical-.5*GRAVITY*dt)*dt
	vertical-=GRAVITY*dt
	if next.y>=launch.y-5 and _room(live,next): return next
	if next.y>q.y:
		vertical=0.0
		return q
	var floor_pos:=Vector3(q.x,floorf(q.y),q.z)
	flying=false
	vertical=0.0
	if live.horse_ride._clear(live,floor_pos,.39,true) and _room(live,floor_pos): return floor_pos
	# No footing (water, void, or non-standable prop): recover at takeoff.
	velocity=Vector3.ZERO
	live.say('No safe landing')
	return launch

# Check the whole hoofprint before advancing; climb only a contiguous face,
# never an overhang. Require room for both rider and horse during the rise.
func _step(live,start:Vector3,offset:Vector3,rise:int) -> Vector3:
	var q:=start+offset
	var h:=-9999
	for x in range(floori(q.x-.39),floori(q.x+.39)+1):
		for z in range(floori(q.z-.39),floori(q.z+.39)+1):
			var y:=roundi(start.y)
			while y<start.y+rise and Blocks.is_solid(live.world.get_block_world(x,y,z)): y+=1
			while y>start.y-rise and not Blocks.is_solid(live.world.get_block_world(x,y-1,z)): y-=1
			if Blocks.is_solid(live.world.get_block_world(x,y-1,z)): h=maxi(h,y)
	if h<start.y-rise or h>start.y+rise: return start
	q.y=h
	if h>start.y and not live.clear_body(start+Vector3.UP*(h-start.y+1),.39): return start
	# Sweep rider clearance from the ledge down to the landing.
	for layer in range(2,roundi(start.y)-h+2):
		if not live.clear_body(q+Vector3.UP*layer,.39): return start
	if not live.clear_body(q,.39) or not live.clear_body(q+Vector3.UP,.39): return start
	if live.world.get_block_world(floori(q.x),h,floori(q.z))==Blocks.Id.WATER: return start
	var player=live.world.player
	if player.test_move(Transform3D(player.basis,q+HIP+Vector3.UP*.02),Vector3.ZERO): return start
	return q