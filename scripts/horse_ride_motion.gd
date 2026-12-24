extends RefCounted
## Only supported positions are checkpoints. Flight is transient, not save data.
const HIP:=Vector3.UP*.85
const GRAVITY:=23.0
var flying:=false
var held:=false
var vertical:=0.0
var launch:=Vector3.ZERO
var velocity:=Vector3.ZERO
var duck:=0.0

# Only the third block may be brushed aside. Use the same soil-rooted
# crown test as leaf decay; never edit the tree or relax the hoof/body test.
static func stand(live,q:Vector3) -> bool:
	if q.y<1 or q.y+3>WorldGen.REGION_HEIGHT or not live.clear_body(q,.39): return false
	var height:=1.05
	# The body probe rounds down at a quarter tread, but a mounted
	# rider needs 2.8 blocks, reaching into the next ceiling layer.
	var crown:=Vector3(q.x,ceilf(q.y)+1.0,q.z)
	if not live.clear_body(crown,.39):
		if live.vaults.blocks(crown,.39): return false
		var canopy:=false
		var y:=ceili(q.y)+2
		for x in range(floori(q.x-.39),floori(q.x+.39)+1):
			for z in range(floori(q.z-.39),floori(q.z+.39)+1):
				var block:int=live.world.get_block_world(x,y,z)
				if not Blocks.is_solid(block): continue
				if block!=Blocks.Id.LEAF or not live.world._supported_leaf(Vector3i(x,y,z)): return false
				canopy=true
		if not canopy: return false
		height=.2
	var player=live.world.player
	return not player.test_move(Transform3D(player.basis,q+HIP+Vector3.UP*.02),Vector3.UP*height)

# Ease down before reaching the edge, then straighten on open ground.
func lower_head(world,q:Vector3,dt:float) -> void:
	var amount:=0.0
	if not flying:
		var dir:=velocity.normalized()
		for i in 5:
			var near:=q+dir*(i*.4)
			if world.get_block_world(floori(near.x),roundi(q.y)+2,floori(near.z))==Blocks.Id.LEAF:
				amount=1-smoothstep(0,5,i)
				break
			if velocity.is_zero_approx(): break
	duck=maxf(amount,duck-dt*5)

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

# Placed stairs are separate meshes above the solid floor. Resolve the
# highest tread touched by the leading (or trailing) edge of the hoofprint.
# Do not disable furniture collision: walls, rails and ceilings stay solid.
static func tread(live,cell:Vector3i,q:Vector3,r:float) -> float:
	var stairs = live.highway_stairs
	var piece:Node3D = stairs._grade.get(cell)
	var courses := 4
	var corner := 0
	if piece == null or not piece.visible:
		var decor = live.decor
		if decor.pieces.is_empty(): return 0.0
		var key := str(cell)
		piece = decor.pieces.get(key)
		if not piece: return 0.0
		var id := int(decor.records[key][0])
		if id in [508,509] or (id>=800 and id<=805):
			courses = 2
		elif id>=700 and id<=703:
			courses = 2
			corner = 4 if id<702 else 3
		elif id>=1200 and id<1280 and id%10 in [0,3,4]:
			corner = id%10
		else: return 0.0
	var local := piece.to_local(q)
	var depth := .5-local.z+r
	if corner==3: depth = maxf(depth,.5-local.x+r)
	if corner==4: depth = minf(depth,.5-local.x+r)
	return float(clampi(floori(depth*courses+.0001)+1,1,courses))/courses


# Check the whole hoofprint. A tread can extend one block above the raw
# terrain; measure the allowed step against its top, not its supporting cell.
func _step(live,start:Vector3,offset:Vector3,rise:int) -> Vector3:
	var q:=start+offset
	var h:=-INF
	for x in range(floori(q.x-.39),floori(q.x+.39)+1):
		for z in range(floori(q.z-.39),floori(q.z+.39)+1):
			var y:=floori(start.y)
			while y<start.y+rise and Blocks.is_solid(live.world.get_block_world(x,y,z)): y+=1
			while y>start.y-rise-1 and not Blocks.is_solid(live.world.get_block_world(x,y-1,z)): y-=1
			if Blocks.is_solid(live.world.get_block_world(x,y-1,z)):
				h=maxf(h,y+tread(live,Vector3i(x,y,z),q,.39))
	if absf(h-start.y)>rise: return start
	q.y=h
	# Sweep both ends, including fractional heights between consecutive steps.
	var sweep := minf(start.y,h)
	while sweep<maxf(start.y,h):
		sweep=minf(sweep+1.0,maxf(start.y,h))
		var point:=start if h>start.y else q
		point.y=sweep
		if not stand(live,point): return start
	if not stand(live,q): return start
	if live.world.get_block_world(floori(q.x),floori(h),floori(q.z))==Blocks.Id.WATER: return start
	return q
