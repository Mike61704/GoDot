extends RefCounted

const ITEM := 643
const LAUNCH_REACH := 5.0
const B := Blocks.Id
const Sound = preload('res://scripts/play_audio.gd')
const SEAT := Vector3(0,.43,.68)
const BEAM := .74
const LENGTH := 1.56
enum Footprint { BLOCKED, PENDING, CLEAR }
var resume_pending := false
var speed := 0.0
var arm_visible := false
var mounted := false
var hull:Node3D
var live
var heading := 0.0
var paid := false
var clearance := BoxShape3D.new()

func tick(owner,_p:Vector3) -> void:
	if live != null: return
	resume_seat(owner)

# During boot the hull may straddle a region still in the stream queue.
# Spawn once, but retry clearance until the whole footprint is available.
func resume_seat(owner) -> bool:
	resume_pending = false
	if live == null: _restore(owner)
	if not hull or not live.state.rowboat.aboard: return false
	var player = live.world.player
	if player.global_position.distance_to(hull.global_position+SEAT.rotated(Vector3.UP,heading))>=1.0: return false
	var footprint := _footprint(hull.global_position,heading)
	resume_pending = footprint == Footprint.PENDING
	if footprint != Footprint.CLEAR: return false
	if not mounted: _board(player,false)
	return mounted

func _restore(owner) -> void:
	live = owner
	var row = live.state.get('rowboat')
	if not row is Dictionary: return
	for k in ['x','y','z','yaw']:
		if typeof(row.get(k)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(row[k]) or absf(row[k])>1e7: return
	if row.y<1 or row.y>=WorldGen.REGION_HEIGHT or roundf(row.y)!=row.y: return
	if not row.get('paid') is bool or not row.get('aboard') is bool: return
	_spawn(Vector3(row.x,row.y,row.z),row.yaw,row.paid)

func _spawn(pos:Vector3,yaw:float,debit:bool):
	paid = debit
	heading = yaw
	hull = preload('res://scripts/rowboat_model.gd').new()
	hull.name = 'Rowboat'
	live.add_child(hull)
	hull.global_position = pos
	hull.rotation.y = heading

func _record():
	var p := hull.global_position
	live.state.rowboat = {'x':p.x,'y':p.y,'z':p.z,'yaw':heading,'paid':paid,'aboard':mounted}
	# WorldRoot flushes living state and the player transform together.
	live.mana_dirty = true
	live.world._inventory.mark_dirty()

func _board(player,first:bool):
	mounted = true
	speed = 0
	player.global_position = hull.global_position+SEAT.rotated(Vector3.UP,heading)
	player.velocity = Vector3.ZERO
	player._update_water_view(false)
	var arm = player.camera().get_node_or_null('ArmView')
	if arm:
		arm_visible = arm.visible
		arm.hide()
	if first:
		player.view_yaw = heading
		player.view_pitch = -.48
		player.rotation.y = heading
		player.camera().rotation.x = player.view_pitch
		_record()
		live.save()
		live.say('Row forward or back • Steer left or right')

func _leave(player):
	mounted = false
	hull.stroke(1,0,0)
	var arm = player.camera().get_node_or_null('ArmView')
	if arm: arm.visible = arm_visible
	_record()

func _recover():
	if paid and live.world._inventory.add(ITEM)!=1:
		live.say('Pack full • Rowboat moored here')
	else:
		hull.queue_free()
		hull = null
		live.state.erase('rowboat')
		Sound.pickup(live)
		live.say('Rowboat packed')
	live.save()

# Test both rectangles' axes. A moored boat can lie parallel to a pier
# closer than half its length; only its beam counts on that side.
func overlaps_deck(box:AABB) -> bool:
	var rot:=Basis(Vector3.UP,heading)
	var center:=hull.global_position+Vector3.UP*.66
	var offset:=center-box.get_center()
	if absf(offset.y)>=box.size.y*.5+.85: return false
	for axis:Vector3 in [Vector3.RIGHT,Vector3.BACK,rot.x,rot.z]:
		var radius:=BEAM*absf(axis.dot(rot.x))+LENGTH*absf(axis.dot(rot.z))
		if absf(axis.dot(offset))>=radius+axis.abs().dot(box.size)*.5: return false
	return true

func _landing() -> Vector3:
	var pos := hull.global_position
	var y := roundi(pos.y)
	var best := Vector3.INF
	var distance := 2.85
	for x in range(floori(pos.x)-3,floori(pos.x)+4):
		for z in range(floori(pos.z)-3,floori(pos.z)+4):
			var at := Vector3(x+.5,y,z+.5)
			var d := at.distance_to(pos)
			if d>=distance: continue
			if Blocks.is_solid(live.world.get_block_world(x,y,z)): at.y+=1
			var h := roundi(at.y)
			var floor_id:int = live.world.get_block_world(x,h-1,z)
			if floor_id<0: continue
			if not Blocks.is_solid(floor_id):
				if not 'ports' in live: continue
				at.y=live.ports.deck(at)
				if not at.is_finite(): continue
			if live.world.get_block_world(x,h,z)!=B.AIR or live.world.get_block_world(x,h+1,z)!=B.AIR: continue
			at.y += .87
			if not _free(at,Basis.IDENTITY,Vector3(.62,1.7,.62)): continue
			if not _reach(at+Vector3.UP*.7,pos): continue
			best = at
			distance = d
	return best

func _seated(player) -> bool:
	return player.global_position.distance_to(hull.global_position+SEAT.rotated(Vector3.UP,heading))<=1.0

func drive(player,delta:float) -> bool:
	if not mounted: return false
	var pos := hull.global_position
	if not _seated(player):
		_leave(player) # respawn or teleport
		return false
	if player.inventory_open: return true
	player._poll_pointer()
	var move:Vector2 = player.touch_move + Input.get_vector('move_left','move_right','move_forward','move_back')
	var dt := minf(delta,.15)
	var turn := -clampf(move.x,-1,1)*1.65*dt
	if turn!=0 and not _clear(pos,heading+turn): turn = 0
	if turn!=0:
		heading = wrapf(heading+turn,-PI,PI)
		player.view_yaw += turn
	player.rotation.y = player.view_yaw
	player.camera().rotation.x = player.view_pitch
	var fast:bool = live.can_sprint(move.y<-.05 and Input.is_action_pressed('sprint'),dt)
	var pace := 1.5 if fast else 1.0
	speed = move_toward(speed,clampf(-move.y,-.6,1)*5.6*pace,dt*7.5)
	var steps := maxi(1,ceili(absf(speed)*dt/.15))
	var stride := Vector3.FORWARD.rotated(Vector3.UP,heading)*speed*dt/steps
	if not stride.is_zero_approx():
		for i in steps:
			if not _clear(pos+stride,heading):
				speed = 0
				break
			pos += stride
	if pos!=hull.global_position or turn!=0:
		hull.global_position = pos
		hull.rotation.y = heading
		_record()
	var power := clampf(-move.y,-1,1) if speed!=0 else 0.0
	if hull.stroke(dt*pace,power,move.x if turn!=0 else 0.0):
		Sound.emit(live.field,'trail.oar',pos,.32)
	live.field.last_pos = Vector3.INF # no walking sounds while seated
	player.global_position = pos+SEAT.rotated(Vector3.UP,heading)
	player.velocity = Vector3.ZERO
	return true

func hint(owner,_p:Vector3,use:bool,gear := false) -> String:
	if live == null: tick(owner,_p)
	var player = live.world.player
	var inv = live.world._inventory
	var key := 'Interact' if player.get('touch_mode') else OS.get_keycode_string(Bindings.key('interact'))
	if mounted:
		if not _seated(player):
			_leave(player)
			return ''
		if use:
			var at := _landing()
			if at.is_finite():
				player.global_position = at
				_leave(player)
				_recover()
			else: live.say('Row closer to a clear bank')
		var sprint := 'Stick rim' if player.touch_mode else OS.get_keycode_string(Bindings.key('sprint'))
		return key+'   Land & pack boat at shore • '+sprint+'   Row faster'
	if hull:
		var pos := hull.global_position
		if player.global_position.distance_to(pos)>3.6 or not _reach(player.camera().global_position,pos):
			return 'Recover your rowboat at X %d, Z %d' % [pos.x,pos.z] if inv.selected_id()==ITEM else ''
		var clear := _clear(pos,heading)
		if use:
			if clear: _board(player,true)
			else: _recover()
		return key+('   Board rowboat' if clear else '   Pack grounded boat')
	if inv.selected_id()!=ITEM: return ''
	var camera:Camera3D = player.camera()
	var eye := camera.global_position
	var ray := WorldRoot.raycast_voxel(eye,-camera.global_basis.z,LAUNCH_REACH,false,true,true)
	if ray.get('normal')!=Vector3i.UP: return 'Aim at open water'
	var cell:Vector3i = ray.block
	var pos := Vector3(cell)+Vector3(.5,1,.5)
	if live.world.get_block_world(cell.x,cell.y,cell.z)!=B.WATER: return 'Aim at open water'
	pos = _launch_position(eye,pos,player.view_yaw)
	if not pos.is_finite(): return 'Aim farther out • Leave room for the whole rowboat'
	if use and inv.consume_place(ITEM):
		_spawn(pos,player.view_yaw,not inv.is_creative())
		_board(player,true)
		Sound.emit(live.field,'water.splash',pos)
	if gear: key = 'Use' if player.touch_mode else 'RMB'
	return key+'   Launch & board rowboat'

# On the first water tile the stern overlaps the bank. Slide the center
# forward in quarter-block steps, never past the targeted stretch of water.
# Only launch gets this assist; rowing and saved seats still use exact bounds.
func _launch_position(eye:Vector3,aim:Vector3,yaw:float) -> Vector3:
	var forward := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	for step in 8:
		var at := aim + forward*(step*.25)
		if at.distance_to(eye) > LAUNCH_REACH: break
		if _clear(at,yaw):
			return at if _reach(eye,at) else Vector3.INF
	return Vector3.INF

func _reach(eye:Vector3,pos:Vector3) -> bool:
	var target := pos+Vector3.UP*.62
	var delta := target-eye
	if not WorldRoot.raycast_voxel(eye,delta,delta.length()).is_empty(): return false
	var ray := PhysicsRayQueryParameters3D.create(eye,target,live.world.player.collision_mask,[live.world.player.get_rid()])
	return live.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _clear(pos:Vector3,yaw:float) -> bool:
	return _footprint(pos,yaw) == Footprint.CLEAR

# Separating axes of the rotated hull and each unit column. Don't trust
# terrain colliders alone: water is non-solid and edits can precede a mesh.
func _footprint(pos:Vector3,yaw:float) -> Footprint:
	var pending := false
	var rot := Basis(Vector3.UP,yaw)
	var c := absf(rot.x.x)
	var s := absf(rot.x.z)
	var dx := c*BEAM+s*LENGTH
	var dz := s*BEAM+c*LENGTH
	var y := roundi(pos.y)
	for x in range(floori(pos.x-dx),ceili(pos.x+dx)):
		for z in range(floori(pos.z-dz),ceili(pos.z+dz)):
			var local := Vector3(x+.5-pos.x,0,z+.5-pos.z)*rot
			if absf(local.x)>=BEAM+.5*(c+s) or absf(local.z)>=LENGTH+.5*(c+s): continue
			var water:int = live.world.get_block_world(x,y-1,z)
			if water<0 and live.world.streaming and not live.world.regions.has(Vector2i(x >> 8,z >> 8)):
				pending = true
				continue # A known obstruction elsewhere still rules out this seat.
			if water!=B.WATER: return Footprint.BLOCKED
			if live.world.get_block_world(x,y,z)!=B.AIR: return Footprint.BLOCKED
			if live.world.get_block_world(x,y+1,z)!=B.AIR: return Footprint.BLOCKED
	if pending: return Footprint.PENDING
	if not _free(pos+Vector3.UP*.66,rot,Vector3(2*BEAM,1.7,2*LENGTH)): return Footprint.BLOCKED
	return Footprint.CLEAR

func _free(pos:Vector3,rot:Basis,size:Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	clearance.size = size
	query.shape = clearance
	query.transform = Transform3D(rot,pos)
	query.exclude = [live.world.player.get_rid()]
	query.collision_mask = live.world.player.collision_mask
	return live.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
