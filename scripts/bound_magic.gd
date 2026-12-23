extends RefCounted
## Encounter-only bindings. The shortcut owner checks and spends mana/recovery.
const Audio = preload('res://scripts/play_audio.gd')
const Fx = preload('res://scripts/bound_magic_fx.gd')
const Impact = preload('res://scripts/spell_duel_fx.gd')
const BLADE := 'blade'
const BOW := 'bow'
const RELEASE := .125
const RANGE := 24.0
const SPEED := 20.0
const REACH := 3.5
const CONTACT := .15
const PLANT_REACH := 5.0
var creative := false
var rune:Node3D
var rune_power := 0
var detonate := INF
var ward:Fx.Ward
var expires := 0.0
var weapon:Fx
var started := 0.0
var swing := 0
var shot := 0
var arrow:Node3D
var travelled := 0.0
var origin := Vector3.ZERO
var aim := Vector3.ZERO

func _sync_mode(live):
	if creative!=live.world._inventory.is_creative():
		clear()
		creative = live.world._inventory.is_creative()

func _deny(live, message:String) -> bool:
	live.say(message)
	Audio.emit(live.field,'magic.fizzle',Vector3.INF,.6)
	return false

func cast(live, key:String, rank:int) -> bool:
	_sync_mode(live)
	if rank<1 or rank>3 or live.health<=0 or live.guarding or live.world.player_held_by_stream: return false
	var camera := live.world.player.get_node_or_null('Camera3D') as Camera3D
	if not camera: return false
	var eye := camera.global_position
	var forward := -camera.global_basis.z.normalized()
	match key:
		'trap':
			var spot := _ground(live,eye,forward)
			if not spot.is_finite(): return _deny(live,'Aim at clear ground within 5 blocks')
			if rune and rune.global_position==spot: return _deny(live,'Rune already placed here')
			_disarm()
			rune = Fx.sigil(live,spot)
			rune_power = [15,22,29][rank-1]
			Audio.emit(live.field,'magic.cast_start',spot)
		'armor':
			_drop_ward()
			ward = Fx.Ward.new([25,35,45][rank-1])
			live.get_node('Status').add_child(ward)
			ward.pulse()
			expires = live.clock+15
			Audio.emit(live.field,'magic.grove')
		BLADE, BOW:
			if weapon or arrow: return _deny(live,'Finish the current strike first')
			if key==BLADE:
				if _sweep(live,eye,forward).is_empty(): return _deny(live,'Face a foe within blade reach')
				swing = [10,14,18][rank-1]
			else:
				if _trace(live,eye,eye+forward*RANGE).target.is_empty(): return _deny(live,'Aim at a foe within 24 blocks')
				shot = [12,17,22][rank-1]
				travelled = 0
			origin = eye
			aim = forward
			started = live.clock
			weapon = Fx.new()
			live.add_child(weapon)
			weapon.equip(camera,key==BOW)
			Audio.emit(live.field,'magic.cast_start')
		_:
			return false
	return true

func _hostile(a:Dictionary) -> bool:
	return a.group in ['enemy','boss'] and a.hp>0 and is_instance_valid(a.node) \
		and not a.node.is_queued_for_deletion() and a.node.is_visible_in_tree()

func _clear(live, start:Vector3, end:Vector3) -> bool:
	# Use the same voxel DDA and thin placed-object physics ray as staff bolts.
	return live.world._magic._cover(live,start,end)==null

func _sweep(live, eye:Vector3, forward:Vector3) -> Array:
	var targets := []
	for a in live.actors.values():
		if not _hostile(a) or eye.distance_to(a.node.global_position)>REACH+5: continue
		var bounds:AABB = live.body_bounds(a)
		var center := bounds.get_center()
		var point := eye.clamp(bounds.position,bounds.end)
		if eye.distance_to(point)>REACH or eye.direction_to(center).dot(forward)<.61: continue
		if _clear(live,eye,point) and _clear(live,point,center): targets.append(a)
	return targets

func _strike(live):
	Audio.emit(live.field,'combat.blade')
	var eye:Vector3 = weapon.camera.global_position
	for a in _sweep(live,eye,aim):
		var center:Vector3 = live.body_bounds(a).get_center()
		if not _clear(live,origin,center): continue
		Impact.burst(live,center,Fx.ICE)
		live.hit(a,swing,true)
	swing = 0

# Preflight and in-flight collision share the same swept segment. Never lock
# damage to the original target: a dodge, a bystander or a door can intervene.
func _trace(live, start:Vector3, end:Vector3) -> Dictionary:
	var target := {}
	var center := end
	for a in live.actors.values():
		if a.group not in ['enemy','boss','town','citizen','animal'] or a.hp<=0: continue
		if not is_instance_valid(a.node) or a.node.is_queued_for_deletion() or not a.node.is_visible_in_tree(): continue
		var at:Vector3 = a.node.global_position
		if at.distance_to(Geometry3D.get_closest_point_to_segment(at,start,end))>6: continue
		var bounds:AABB = live.body_bounds(a)
		var hit:Variant = start if bounds.has_point(start) else bounds.intersects_segment(start,end)
		if hit!=null:
			target = a
			end = hit
			center = bounds.get_center()
	var wall:Variant = live.world._magic._cover(live,start,end)
	if wall!=null: return {target={},stop=true,point=wall}
	if target.is_empty(): return {target={},stop=false,point=end}
	if not _hostile(target) or not _clear(live,end,center): target = {}
	return {target=target,stop=true,point=end}

func _fly(live, age:float):
	if not arrow:
		Audio.emit(live.field,'combat.bow')
		arrow = Fx.missile(live,origin,aim)
	var distance := minf(RANGE,(age-RELEASE)*SPEED)
	if distance<=travelled: return
	var contact := _trace(live,origin+aim*travelled,origin+aim*distance)
	travelled = distance
	arrow.global_position = contact.point
	arrow.visible = distance>1.1
	arrow.scale.z = minf(1,distance/2.8)
	if contact.stop:
		Impact.burst(live,contact.point,Fx.VIOLET)
		if contact.target.is_empty(): Audio.emit(live.field,'magic.fizzle',contact.point)
		else: live.hit(contact.target,shot,true)
	if contact.stop or distance>=RANGE:
		arrow.queue_free()
		arrow = null
		shot = 0

func _supported(live, spot:Vector3) -> bool:
	var cell := Vector3i(spot.floor())
	var under:int = live.world.get_block_world(cell.x,cell.y-1,cell.z)
	return under>=0 and Blocks.is_solid(under) and live.world.get_block_world(cell.x,cell.y,cell.z)==Blocks.Id.AIR

func _ground(live, eye:Vector3, forward:Vector3) -> Vector3:
	if forward.y>=0: return Vector3.INF
	# Only top faces qualify. Check both the crosshair and the snapped centre
	# so snapping cannot reach around a door, cross a ledge or extend range.
	for i in ceili(PLANT_REACH):
		var y := floori(eye.y)-i
		var distance := (y-eye.y)/forward.y
		if distance>PLANT_REACH: break
		var hit := eye+forward*distance
		var spot := Vector3(floorf(hit.x)+.5,y+.035,floorf(hit.z)+.5)
		if not _supported(live,spot): continue
		if eye.distance_to(spot)<=PLANT_REACH and _clear(live,eye,hit+Vector3.UP*.02) and _clear(live,eye,spot): return spot
		break
	return Vector3.INF

func _trap(live, p:Vector3):
	var spot := rune.global_position
	if p.distance_to(spot)>48 or not _supported(live,spot):
		_disarm()
		return
	rune.rotation.y = live.clock*.7
	var warning := is_finite(detonate)
	if warning:
		rune.scale = Vector3.ONE*(1+.65*smoothstep(detonate-.12,detonate,live.clock))
		if live.clock<detonate: return
	for a in live.actors.values():
		if not _hostile(a): continue
		if a.node.global_position.distance_to(spot)>(1.65 if warning else 1.0): continue
		var center:Vector3 = live.body_bounds(a).get_center()
		if not _clear(live,spot,center): continue
		if not warning:
			detonate = live.clock+.12
			Audio.emit(live.field,'combat.warning',spot)
			return
		live.hit(a,rune_power,true)
	if warning:
		Audio.emit(live.field,'magic.ember',spot)
		Impact.burst(live,spot+Vector3.UP*.5,Fx.ICE)
		Fx.erupt(live,spot)
		_disarm()

func _disarm():
	if rune:
		rune.hide()
		rune.queue_free()
		rune = null
	detonate = INF

func tick(live, p:Vector3) -> void:
	if not (rune or ward or weapon or arrow): return
	_sync_mode(live)
	if rune: _trap(live,p)
	if ward:
		if live.clock>=expires: _drop_ward()
		else: ward.update_time(expires-live.clock)
	var age:float = live.clock-started
	if weapon:
		weapon.pose(age)
		if swing and age>=CONTACT: _strike(live)
		if age>=.46:
			weapon.dismiss()
			weapon = null
	if shot and age>=RELEASE: _fly(live,age)

func mitigate(amount:int) -> int:
	if not ward or amount<=0: return amount
	ward.pulse()
	return maxi(1,roundi(amount*(100-ward.resistance)/100.0))

func _drop_ward():
	if ward:
		ward.hide()
		ward.queue_free()
		ward = null

func clear() -> void:
	_disarm()
	_drop_ward()
	if arrow:
		arrow.queue_free()
		arrow = null
	shot = 0
	if weapon:
		weapon.dismiss()
		weapon = null
	swing = 0