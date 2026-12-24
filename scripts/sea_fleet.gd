extends RefCounted
## Ambient only. No save entries, collision bodies, inventory or actor slots.
const Sound = preload('res://scripts/play_audio.gd')
const Ship = preload('res://scripts/sea_fleet_model.gd')
const SEA := WorldGen.SEA_LEVEL
const WATER := Blocks.Id.WATER
const RUN := 48.0
const OFFSHORE := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
# One privateer in ten departures; independent of frame rate, save clock and RNG.
const SERVICE := [Ship.COG,Ship.FISH,Ship.COG,Ship.FISH,Ship.KITE,Ship.COG,Ship.FISH,Ship.COG,Ship.FISH,Ship.FISH]
var sailed := 0
var ships:Array[Ship] = []
var retry := 0.0
var attempt := 0
var harbour_retry:=0.0
var clearance := BoxShape3D.new()
var last_observer := Vector3.INF

func tick(live,p:Vector3,dt:float) -> void:
	# On teleport the viewport can still show the previous physics frame.
	var jumped:=last_observer.is_finite() and last_observer.distance_squared_to(p)>96*96
	last_observer=p
	for i in range(ships.size()-1,-1,-1):
		var ship := ships[i]
		if (jumped and ship.position.distance_squared_to(p)>96*96) or not _sail(live,ship,p,minf(dt,.15)):
			ship.hide()
			ship.queue_free()
			ships.remove_at(i)
	retry -= dt
	harbour_retry -= dt
	if ships.size()>=3 or p.y<SEA-2 or p.y>SEA+45: return
	if 'ports' in live and not live.ports.active.is_empty():
		if harbour_retry>0: return
		harbour_retry=.75
		for port in live.ports.active.values():
			if p.distance_to(port.berth)>65: continue
			if not ships.any(func(s): return s.berth==port.berth and s.travel<s.course_length*.5+26):
				_launch(live,Ship.COG,port.heading,port.berth,32.0,true)
			return
	if retry>0: return
	# Only probe one course per retry; never generate terrain to find a route.
	retry = .36
	var kind:int = SERVICE[posmod(live.world._cfg_seed+sailed,SERVICE.size())]
	var coast:Vector3 = OFFSHORE[attempt%4]
	var offset:float = [Ship.NEAR[kind],29,43][(attempt>>2)%3]
	attempt += 1
	var center := Vector3(floorf(p.x)+.5,SEA+1,floorf(p.z)+.5)+coast*offset
	# Roofed water, river channels and hand-dug pools are not sea lanes.
	if not _mounted(live.world, floori(center.x)>>4, floori(center.z)>>4): return
	if live.gen.landscape(floori(center.x),floori(center.z)).y!=WorldGen.Biome.SEA: return
	var heading := coast.cross(Vector3.UP)*(1 if (sailed+live.world._cfg_seed)%2==0 else -1)
	_launch(live,kind,heading,center,RUN,false)

func _launch(live,kind:int,heading:Vector3,center:Vector3,span:float,docking:bool) -> void:
	var route := Ship.bounds(kind,heading,center,span)
	# Validate the whole channel, but reserve only through the berth
	# and first 12 m of departure. A previous ship may still be visible
	# beyond it. Outbound ships use the same rolling lookout as coasters.
	var reservation:=route
	if docking:
		reservation=Ship.bounds(kind,heading,center-heading*(span-12)*.5,(span+12)*.5)
	if _reserved(reservation,null): return
	if live.rowboat.hull and route.grow(3).has_point(live.rowboat.hull.global_position): return
	if not _clear(live.world,route): return
	var ship := Ship.new()
	ship.kind = kind
	ship.heading = heading
	ship.start = center-heading*span
	ship.course_length = 2*span
	if docking: ship.berth=center
	ship.position = ship.start
	ship.rotation.y = atan2(-heading.x,-heading.z)
	ship.route = reservation
	live.add_child(ship)
	ships.append(ship)
	sailed += 1
	attempt = 0
	retry = 18.0

func _reserved(route:AABB,owner:Ship) -> bool:
	for active in ships:
		if active!=owner and active.route.grow(.7).intersects(route): return true
	return false

# Only recycle distant traffic when the entire animated silhouette has
# cleared the view, including the mast, oars and wake. Keep a small margin
# so a player panning along the shore can follow the stern out of frame.
func _offscreen(live,ship:Ship) -> bool:
	var camera:Camera3D=live.get_viewport().get_camera_3d()
	if not camera: return true
	var box:=Ship.bounds(ship.kind,ship.heading,ship.position,0).grow(2)
	for plane:Plane in camera.get_frustum():
		if plane.distance_to(box.get_center())>plane.normal.abs().dot(box.size)*.5: return true
	return false

func _sail(live,ship:Ship,p:Vector3,dt:float) -> bool:
	var distance := ship.position.distance_squared_to(p)
	# Lookahead may stop a ship just short of its destination. Release
	# the lane only after the stopped vessel is distant and out of view.
	var stopped:=ship.obstructed and ship.power==0 and ship.dwell<=0
	var distant:=distance>96*96 or ((stopped or ship.travel>=ship.course_length) and distance>43*43)
	if distant and _offscreen(live,ship): return false
	var hull:Node3D = live.rowboat.hull
	# Heave to for a swimmer, a ridden boat or a mooring. Keep rocking,
	# but ship the oars and suppress wake and sound until the lane clears.
	var ahead := Ship.bounds(ship.kind,ship.heading,ship.position,4.0)
	ship.recheck -= dt
	var inspect:bool = ship.recheck<=0 or live.world._edit_counter!=ship.revision
	if inspect:
		# Check the next four metres too. Brake before reaching a newly
		# built bridge or an unmounted stretch, and retry while waiting.
		var look := Ship.bounds(ship.kind,ship.heading,ship.position+2*ship.heading,2.0)
		ship.obstructed = not _clear(live.world,look)
		# Roll the reservation forward for observers ashore as well as afloat.
		var end:=ship.course_length*.5+12 if ship.berth.is_finite() else ship.course_length
		if ship.travel>=end-4:
			if _reserved(look,ship): ship.obstructed = true
			else: ship.route = look

		ship.recheck = .22
		ship.revision = live.world._edit_counter
	var hold := ship.obstructed or ahead.grow(1.6).has_point(p) or (hull and ahead.grow(3).has_point(hull.global_position))
	ship.dwell=maxf(0,ship.dwell-dt)
	var remaining:=ship.course_length*.5-ship.travel if ship.berth.is_finite() and not ship.called else INF
	var throttle:=clampf(remaining*.4,.16,1.0)
	ship.power = move_toward(ship.power,0 if hold or ship.dwell>0 else throttle,dt*1.65)
	if hold:
		# Someone can enter from the side already inside the braking distance.
		var brake := Ship.bounds(ship.kind,ship.heading,ship.position,1.1)
		if brake.grow(1.5).has_point(p) or (hull and brake.grow(2.9).has_point(hull.global_position)):
			ship.power = 0
	var step:=minf(remaining,dt*Ship.SPEED[ship.kind]*ship.power)
	var at := ship.start+ship.heading*(ship.travel+step)
	var area := Ship.bounds(ship.kind,ship.heading,at,.5)
	# Teleports, deliberate ramming and edits can invalidate even a stopped ship.
	if area.grow(1.5).has_point(p) or (hull and area.grow(2.9).has_point(hull.global_position)): return false
	# The chunk mount and physics checks must be current even between
	# lookouts; if the lookout failed, test the present footprint exactly.
	if not _clear(live.world,area,inspect and ship.obstructed): return false
	ship.position = at
	ship.travel += step
	if step==remaining:
		ship.called=true
		ship.dwell=12.0
		ship.power=0.0
		Sound.emit(live.field,'village.bell',at,.55)
	var catch_at := ship.animate(dt)
	# Keep the player's stroke distinct. Distant canvas and peaceful flybys
	# don't add a combat cue, voices or a second ambient bed.
	if catch_at.is_finite() and not live.rowboat.mounted and p.y>=SEA and p.distance_squared_to(at)<21*21:
		var weather = live.world._weather
		if not weather or not weather.sheltered(p+Vector3.UP*1.6,live.world.regions):
			var sound = Sound.emit(live.field,'trail.oar',catch_at,.32)
			if sound:
				sound.max_distance = 23
				sound.volume_db = -11
	return true

func _mounted(world:WorldRoot,cx:int,cz:int) -> bool:
	var entry:Dictionary = world._cols.get(Vector2i(cx,cz),{})
	return is_instance_valid(entry.get('mi'))

# Along cardinal courses the swept box includes both yards, rigging, pitch
# and roll. The maintained topmost non-air map rules out even a high roof.
func _clear(world:WorldRoot,area:AABB,inspect:=true) -> bool:
	var flowing := not world._flow.levels.is_empty()
	var x0 := floori(area.position.x)
	var z0 := floori(area.position.z)
	var x1 := ceili(area.end.x)
	var z1 := ceili(area.end.z)
	for cz in range(z0>>4,((z1-1)>>4)+1):
		for cx in range(x0>>4,((x1-1)>>4)+1):
			if not _mounted(world,cx,cz): return false
			var rd:Dictionary = world.regions.get(Vector2i(cx>>4,cz>>4),{})
			if not rd.has('blocks') or not rd.has('heightmap'): return false
			if not inspect: continue
			var hm:PackedByteArray = rd.heightmap
			var blocks:PackedByteArray = rd.blocks
			if hm.size()!=65536 or blocks.size()!=16777216: return false
			for z in range(maxi(z0,cz*16),mini(z1,cz*16+16)):
				for x in range(maxi(x0,cx*16),mini(x1,cx*16+16)):
					var col := (x&255)+((z&255)<<8)
					var top := (col<<8)+SEA
					if hm[col]!=SEA or blocks[top]!=WATER or blocks[top-1]!=WATER: return false
					if flowing and world._flow.levels.has(Vector3i(x,SEA,z)): return false
	var query := PhysicsShapeQueryParameters3D.new()
	clearance.size = area.size
	query.shape = clearance
	query.transform = Transform3D(Basis.IDENTITY,area.get_center())
	query.collision_mask = world.player.collision_mask
	return world.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()