extends RefCounted
## One transient hunter. Save the consequences through normal damage, never
## an attack in progress: a returning swimmer gets the entire warning again.
const Audio = preload('res://scripts/play_audio.gd')
const Model = preload('res://scripts/sea_shark_model.gd')
const Difficulty=preload('res://scripts/difficulty.gd')
const SEA := WorldGen.SEA_LEVEL
const SURFACE := SEA+1.0
const CIRCLE_TIME := 3.45
const TELL_TIME := 1.65
enum Phase { IDLE, CIRCLE, TELL, LUNGE, DIVE }
var phase := Phase.IDLE
var body:Model
var time := 0.0
var wait := .75
var bearing := Vector3.FORWARD
var charge := Vector3.FORWARD
var bite_y := 0.0
var turn := 1.0
var repelled := false

# Validate actual live water, not the heightmap (which includes edits), and
# require a mounted column. A pending region is neither air nor swimmable.
func _deep(world,q:Vector3) -> bool:
	var x := floori(q.x)
	var z := floori(q.z)
	if world.streaming:
		var column:Variant = world._cols.get(Vector2i(x>>4,z>>4))
		if not column is Dictionary or not is_instance_valid(column.get('node')): return false
	var rd:Variant = world.regions.get(Vector2i(x>>8,z>>8))
	if not rd is Dictionary or not rd.get('blocks') is PackedByteArray: return false
	var blocks:PackedByteArray = rd.blocks
	var top := WorldGen._idx(x&255,SEA,z&255)
	if top+1>=blocks.size() or blocks[top+1]!=Blocks.Id.AIR: return false
	for i in 6:
		if blocks[top-i]!=Blocks.Id.WATER: return false
	return true

func _swimming(live,p:Vector3) -> bool:
	if live.rowboat.mounted or live.horse_ride.mounted or live.world.player_held_by_stream: return false
	if live.world._inventory.is_creative() or p.y<SURFACE-4.5 or p.y>SURFACE-.63: return false
	var player = live.world.player
	return _deep(live.world,p) and not player._climbing_out and player._water_depth()>.65

# Check edits immediately (collision meshes lag) and solid placed objects
# separately. Never bridge an unloaded column in an otherwise loaded region.
func _lane(world,a:Vector3,b:Vector3) -> bool:
	var length := a.distance_to(b)
	var steps := ceili(length*2)
	var last := a.floor()
	if not _deep(world,last): return false
	for i in range(1,steps+1):
		var cell := a.lerp(b,float(i)/steps).floor()
		if cell.x==last.x and cell.z==last.z: continue
		# Half-block steps can still skip the corner of a missing chunk.
		# Require clearance on both sides when crossing two axes at once.
		if cell.x!=last.x and cell.z!=last.z:
			if not _deep(world,Vector3(cell.x,0,last.z)) or not _deep(world,Vector3(last.x,0,cell.z)): return false
		if not _deep(world,cell): return false
		last = cell
	if not WorldRoot.raycast_voxel(a,b-a,length).is_empty(): return false
	var player = world.player
	var ray := PhysicsRayQueryParameters3D.create(a,b,player.collision_mask,[player.get_rid()])
	ray.hit_from_inside = true
	return world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _start(live,p:Vector3):
	wait = .85
	if not _swimming(live,p) or live.gen.landscape(floori(p.x),floori(p.z)).y!=WorldGen.Biome.SEA: return
	for edge in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		if not _deep(live.world,p+edge*4): return
	bearing = -live.world.player.global_basis.z
	var at := p+bearing.rotated(Vector3.UP,turn*1.18)*7.4
	at.y = minf(SURFACE-1.45,p.y+.95)
	if not _deep(live.world,at) or not _lane(live.world,at,p+Vector3.UP): return
	if not body:
		body = Model.new()
		live.add_child(body)
	body.position = at
	body.rotation.y = live.world.player.rotation.y+turn*(1.18-PI*.5)
	body.swim(0,0,0,SURFACE)
	body.show()
	repelled = false
	phase = Phase.CIRCLE
	time = 0

func cancel(delay:=8.0):
	if phase==Phase.IDLE: return
	body.hide()
	phase = Phase.IDLE
	wait = delay
	turn = -turn

func _dive():
	phase = Phase.DIVE
	time = 0

func _warn(live,at:Vector3):
	live.say('Shark!   Swim sideways or strike')
	var cue = Audio.emit(live.field,'combat.warning',at,.8)
	if cue:
		# Stretch the short high hiss into a rising wash audible over the sea.
		cue.pitch_scale = .28
		cue.unit_size = 8
		cue.attenuation_filter_db = 0
		cue.max_db = -5

func _bite(live,at:Vector3,jaws:Vector3):
	var hp:int = live.health
	live.damage(Difficulty.damage(6,Difficulty.current()),'Shark bite',at)
	if live.health!=hp and not live.blocked:
		# Bring the low impact up into the small-speaker range, leaving
		# the existing hurt / death response to the normal damage system.
		var cue = Audio.emit(live.field,'combat.flesh',jaws)
		if cue:
			cue.pitch_scale = 2.85
			cue.max_db = -5
	_dive()

# A solid blow turns it away, not into a farmable land enemy. Recheck
# the actual pose, line and reach at ArmSwing's contact, never at press.
func strike(live,cam:Camera3D,reach:float,struck:bool) -> bool:
	if phase==Phase.IDLE or phase==Phase.DIVE: return false
	var feet:Vector3 = live.world.player.global_position-Vector3.UP*.84
	if not _swimming(live,feet) or not _deep(live.world,body.position): return false
	var distance := body.contact(cam,reach)
	if not is_finite(distance): return false
	var eye := cam.global_position
	var point := eye-cam.global_basis.z*distance
	if not _lane(live.world,eye,point): return false
	if struck:
		repelled = true
		_dive()
		Audio.emit(live.field,'combat.blade',point)
		live.say('Shark driven off')
	return true

func tick(live,p:Vector3,dt:float):
	if Difficulty.current()==Difficulty.PEACEFUL:
		cancel()
		return
	if phase==Phase.IDLE:
		wait -= dt
		if wait<=0: _start(live,p)
		return
	if not _swimming(live,p) or body.position.distance_squared_to(p)>144 or not _deep(live.world,body.position):
		cancel()
		return
	time += dt
	var at := body.position
	var goal := at
	var gape := 0.0
	var warn := false
	var bite := false
	var heading := -body.basis.z
	if phase in [Phase.TELL,Phase.LUNGE] and not _lane(live.world,at,p+Vector3.UP*.95):
		cancel()
		return
	match phase:
		Phase.CIRCLE:
			var fraction := minf(1,time/CIRCLE_TIME)
			var arm := bearing.rotated(Vector3.UP,turn*lerpf(1.18,.12,fraction))
			# Cut ahead of a steady stroke. Otherwise forward swimmers pass
			# straight through the shark before it finishes winding up.
			var speed := clampf(live.world.player.velocity.dot(bearing),0,4.1)
			var intercept := Vector3(p.x,at.y,p.z)+bearing*speed*1.4*fraction
			goal = at.move_toward(intercept+arm*lerpf(7.4,5.1,fraction),7.6*dt)
			var level := minf(SURFACE-.36,p.y+.95)+sin(time*3)*.055
			goal.y = move_toward(at.y,level,dt*1.9)
			heading = at.direction_to(goal).slide(Vector3.UP).normalized()
			if time>=CIRCLE_TIME:
				# Lock once, before the windup. Swimming across the line wins.
				if not _lane(live.world,goal,p+Vector3.UP*.95):
					cancel()
					return
				charge = at.direction_to(intercept)
				bite_y = minf(SURFACE-.18,p.y+.95)
				phase = Phase.TELL
				time = 0
				warn = true
		Phase.TELL:
			heading = charge
			goal += charge*.54*dt
			gape = smoothstep(.28,1.08,time)
			goal.y = move_toward(at.y,minf(SURFACE+.19,bite_y+.53),dt*.86)
			if time>=TELL_TIME:
				phase = Phase.LUNGE
				time = 0
		Phase.LUNGE:
			heading = charge
			gape = 1
			goal += charge*dt*8.4
			goal.y = move_toward(at.y,bite_y,dt)
			var jaws := goal+charge*1.28
			if jaws.distance_to(p+Vector3.UP*.95)<.86:
				if not _lane(live.world,goal,jaws):
					cancel()
					return
				bite = true
				gape = 0
			elif time>.76: _dive()
		Phase.DIVE:
			# Roll under the swimmer before the dorsal fin reaches the camera.
			heading = heading.rotated(Vector3.UP,turn*dt*(2.7 if repelled else 1.4))
			goal += heading*dt*(2.5 if repelled else 3.6)
			goal.y -= dt*lerpf(5.9,1.45,smoothstep(.24,.66,time))
			if time>1.45 or goal.y<SURFACE-5.3:
				cancel(32 if repelled else 12)
				return
	# A clear line to the swimmer doesn't guarantee a clear segment along the arc.
	if not _lane(live.world,at,goal) or not _deep(live.world,goal+heading*1.4) or not _deep(live.world,goal-heading*1.7):
		cancel()
		return
	if warn: _warn(live,goal)
	if bite: _bite(live,goal,goal+charge*1.28)
	if not heading.is_zero_approx():
		body.rotation.y = rotate_toward(body.rotation.y,atan2(-heading.x,-heading.z),dt*4.5)
	body.position = goal
	body.swim(dt,goal.distance_to(at)/dt,gape,SURFACE)
