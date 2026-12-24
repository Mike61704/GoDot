extends RefCounted
## Keep the original wildlife key. A streamed-in spawn for this key is the
## same animal, never a second mount. No player or node refs in living.json.
const Fauna = preload('res://scripts/fauna.gd')
const Audio = preload('res://scripts/play_audio.gd')
const SADDLE := 640
const LASSO := 641
const FEED := 642
const POST := 624
const HIP := Vector3.UP*.85
const Motion = preload('res://scripts/horse_ride_motion.gd')
const Gait = preload('res://scripts/horse_ride_gait.gd')
const Tack = preload('res://scripts/horse_ride_tack.gd')
const Follow = preload('res://scripts/horse_ride_follow.gd')
var last_tick:=0.0
var retry:={}
var caught := ''
var beat := 0.0
var pulls := 0
var rope:Node3D
var bar:ColorRect
var eye_rest:=Vector3.ZERO
var motion:=Motion.new()
var gait:=Gait.new()
var checkpoint:=0.0
var mounted := false
var riding := ''
var called := ''
var call_gap := INF
var call_deadline := 0.0

func _herd(live) -> Dictionary:
	if not live.state.get('steeds') is Dictionary: live.state.steeds = {}
	return live.state.steeds

func _number(v) -> bool:
	return (v is float or v is int) and is_finite(v)

func _position(data) -> Vector3:
	if not data is Dictionary: return Vector3.INF
	var xyz = data.get('feet')
	if not xyz is Array or xyz.size()!=3 or not xyz.all(_number): return Vector3.INF
	var q := Vector3(xyz[0],xyz[1],xyz[2])
	return q if q.is_finite() and q.y>0 and q.y<WorldGen.REGION_HEIGHT else Vector3.INF

func _clear(live,q:Vector3,r:=.39,rider:=false) -> bool:
	var c:=Vector3i(q.floor())
	if not Blocks.is_solid(live.world.get_block_world(c.x,c.y-1,c.z)):
		# A hoof can be on the leading edge of a step before the saddle
		# crosses it. A dismount, unlike a horse, needs centre support.
		if r<.39: return false
		var support:=false
		for x in range(floori(q.x-r),floori(q.x+r)+1):
			for z in range(floori(q.z-r),floori(q.z+r)+1):
				if Blocks.is_solid(live.world.get_block_world(x,c.y-1,z)): support=true
				# A high tread can hold the hoof a full block above its base.
				elif q.y==c.y and Blocks.is_solid(live.world.get_block_world(x,c.y-2,z)) \
						and Motion.tread(live,Vector3i(x,c.y-1,z),q,r)==1.0:
					support=true
		if not support: return false
	if live.world.get_block_world(c.x,c.y,c.z)==Blocks.Id.WATER: return false
	return Motion.stand(live,q) if rider else live.clear_body(q,r)

func _own(live,a:Dictionary) -> void:
	var q:Vector3=a.node.position
	a.group='steed'
	Tack.halter(a.node)
	_herd(live)[a.key]={'feet':[q.x,q.y,q.z],'yaw':a.node.rotation.y,'xp':0,'saddle':false,'post':'','follow':false}
	live.save()

func buy(live,feet:Vector3) -> bool:
	if not feet.is_finite() or not _clear(live,feet): return false
	for a in live.actors.values():
		if a.node.position.distance_to(feet)<1.1: return false
	var herd:=_herd(live)
	var n:=herd.size()
	while herd.has('stable/'+str(n)): n+=1
	var key:='stable/'+str(n)
	live.add_actor(key,'animal','horse',feet)
	if not live.actors.has(key): return false
	_own(live,live.actors[key])
	return true

func _remote(live,q:Vector3,p:Vector3,walking:bool) -> bool:
	# A visible, called horse must take the trail until actual eviction.
	return (not walking and q.distance_to(p)>56) or live.world.get_block_world(floori(q.x),floori(q.y),floori(q.z))<0

# Reuse the original actor (or its exact key after eviction). Commit the
# new feet only after the actor actually fits in the simulation budget.
func _place(live,key:String,data:Dictionary,q:Vector3,p:Vector3,recall:bool) -> Dictionary:
	var a:Dictionary=live.actors.get(key,{})
	if a.is_empty():
		live.add_actor(key,'animal','horse',q)
		if not live.actors.has(key): return {}
		a=live.actors[key]
	if recall:
		_record_feet(live,data,q)
		retry.erase(key)
		a.erase('trail')
		a.home=q
		data.yaw=atan2(q.z-p.z,p.x-q.x)
	a.group='steed'
	a.node.position=q
	a.node.rotation.y=float(data.yaw) if _number(data.get('yaw')) else 0.0
	data.xp=_xp(data)
	data.saddle=data.get('saddle') is bool and data.saddle
	if not data.get('post') is String: data.post=''
	return a

func tick(live,p:Vector3) -> void:
	var dt:=clampf(live.clock-last_tick,0,.1)
	last_tick=live.clock
	var herd:=_herd(live)
	for key in herd:
		var data=herd[key]
		var q:=_position(data)
		if not q.is_finite(): continue
		var a:Dictionary=live.actors.get(key,{})
		if not a.is_empty() and a.kind!='horse': continue
		var recall:=false
		if riding!=key and _follows(data) and _remote(live,q,p,called==key and not a.is_empty()):
			if live.clock>=retry.get(key,0):
				retry[key]=live.clock+.5
				q=Follow.landing(live,p)
			else: q=Vector3.INF
			if not q.is_finite():
				if not a.is_empty() and a.group!='steed': live.remove_actor(key)
				continue
			recall=true
		if recall or a.is_empty() or a.group!='steed':
			if q.distance_to(p)>80 or not _clear(live,q):
				if not a.is_empty(): live.remove_actor(key)
				continue
			a=_place(live,key,data,q,p,recall)
			if a.is_empty(): continue
		Tack.halter(a.node)
		if data.saddle: Tack.saddle(a.node)
		if data.post!='':
			data.follow=false
			_tether(live,a,data)
		if riding==key: continue
		var eating:=clampf((a.get('eat_until',0.0)-live.clock)*2,0,1)
		if _follows(data) and eating==0:
			if not a.has('trail'): a.trail=Follow.new()
			if dt>0:
				var start:Vector3=a.node.position
				a.trail.advance(live,a,p,dt,called==key)
				if called==key: _check_approach(live,a,p)
				if start!=a.node.position:
					_record_feet(live,data,a.node.position)
					data.yaw=a.node.rotation.y
		else:
			a.erase('trail')
			Fauna.pose(a.node,live.clock*1.5,0,eating)
	if mounted and (not live.actors.has(riding) or not herd.has(riding) or live.actors[riding].node.position.distance_to(p)>.65):
		_leave(live.world.player)
	if caught!='': _update_cast(live,p)

func _target(live,p:Vector3) -> Dictionary:
	if not live.world.player.has_method('camera'): return {}
	var cam:Camera3D=live.world.player.camera()
	if not cam: return {}
	var best:=4.0
	var result:={}
	for a in live.actors.values():
		if a.get('kind')!='horse' or a.hp<=0 or not a.node.visible or a.node.position.distance_to(p)>4.5: continue
		var box:AABB=live.body_bounds(a)
		var eye:=cam.global_position
		var hit=box.intersects_ray(eye,-cam.global_basis.z)
		if hit!=null and eye.distance_to(hit)<best and live.unobstructed(eye,hit) and live.unobstructed(hit,box.get_center()):
			best=eye.distance_to(hit)
			result=a
	return result

func _release(live) -> void:
	if live.actors.has(caught):
		live.actors[caught].erase('stagger_until')
		var loop=live.actors[caught].node.get_node_or_null('Body/Neck/Halter')
		if loop: loop.free()
	caught=''
	if is_instance_valid(rope): rope.queue_free()
	if is_instance_valid(bar): bar.queue_free()

func _update_cast(live,p:Vector3) -> bool:
	var player=live.world.player
	var a:Dictionary=live.actors.get(caught,{})
	if a.is_empty() or player.inventory_open or not player.captured() or live.world._inventory.active_item()!=LASSO or live.clock-beat>1.5 or p.distance_to(a.node.position)>4.5 or not live.unobstructed(player.camera().global_position,a.node.position+Vector3.UP*1.25):
		_release(live)
		return false
	var cam:Camera3D=player.camera()
	var loop:=Tack.halter(a.node)
	var local:=loop.to_local(cam.global_position)
	var knot:=Vector3(clampf(local.x,-.215,.215),0,clampf(local.z,-.26,.26))
	Tack.stretch(rope,cam.to_global(Vector3(.27,-.35,-.35)),loop.to_global(knot))
	bar.get_child(2).position.x=4+195*clampf((live.clock-beat)/1.5,0,1)
	return true

func _pull(live,p:Vector3,use:bool,bind:String) -> String:
	if not _update_cast(live,p): return 'Lasso released'
	var ready:=absf(live.clock-beat-.75)<=.39
	var text:='%s   Pull %d/2  •  %s' % [bind,pulls+1,'NOW' if ready else 'wait for green']
	if use:
		var a:Dictionary=live.actors[caught]
		if not ready:
			_release(live)
			live.say('Rope slipped! Try again')
			Audio.emit(live.field,'horse.alarm',a.node.position,2)
		elif pulls==0:
			pulls=1
			beat=live.clock
		else:
			_release(live)
			_own(live,a)
			Audio.emit(live.field,'rpg.neigh',a.node.position,12)
			live.say('Horse tamed • Equip a saddle')
	return text

func hint(live,p:Vector3,use:bool) -> String:
	var player=live.world.player
	var bind:='Interact' if player.get('touch_mode') else OS.get_keycode_string(Bindings.key('interact'))
	if mounted:
		if not _seated(live,player):
			_leave(player)
			return ''
		if motion.flying:
			if use: _dismount(live)
			return ''
		var jump:='Jump' if player.touch_mode else OS.get_keycode_string(Bindings.key('jump'))+' Jump'
		var fast:='Rim Gallop' if player.touch_mode else OS.get_keycode_string(Bindings.key('sprint'))+' Gallop'
		if use: _dismount(live)
		return '%s Dismount • %s • %s' % [bind,jump,fast]
	if caught!='': return ''
	var a:=_target(live,p)
	if a.is_empty(): return ''
	if a.group=='animal': return 'Wild horse • Equip a lasso'
	if not _herd(live).has(a.key): return ''
	var data:Dictionary=_herd(live)[a.key]
	if data.post!='': return 'Tied • Use lasso on the post'
	if not data.saddle: return 'Tame horse • Equip a saddle'
	if use:
		var q:Vector3=a.node.position
		if not _clear(live,q,.39,true) or not live.unobstructed(p+HIP,q+HIP):
			live.say('Move closer • Clear space above the saddle')
		else:
			mounted=true
			riding=a.key
			called=''
			a.erase('trail')
			motion.held=Input.is_action_pressed('jump')
			a.eat_until=0
			eye_rest=player.camera().position
			player.velocity=Vector3.ZERO
			player.global_position=q+HIP
			_record_feet(live,data,q)
			live.until=live.clock
			_pose(player,a,0)
			Audio.emit(live.field,'rpg.snort',q,15)
	return bind+'   Ride horse'

func gear_hint(live,p:Vector3,use:bool) -> String:
	if mounted or live.rowboat.mounted or live.guarding: return ''
	var player=live.world.player
	var bind:='Use' if player.get('touch_mode') else 'RMB'
	if caught!='': return _pull(live,p,use,bind)
	var inv=live.world._inventory
	var item:int=inv.active_item()
	if item not in [LASSO,SADDLE,FEED]: return ''
	var a:=_target(live,p)
	if a.is_empty():
		return _hitch(live,p,use,bind) if item==LASSO else ''
	if a.group=='animal':
		if item!=LASSO: return ''
		if use:
			caught=a.key
			a.stagger_until=live.clock+3.1
			pulls=0
			beat=live.clock
			live.until=live.clock
			Audio.emit(live.field,'trail.lasso',a.node.position)
			rope=Tack.lead(live)
			bar=Tack.meter(live.get_node('Status'))
			_update_cast(live,p)
		return bind+'   Lasso wild horse'
	if not _herd(live).has(a.key): return ''
	var data:Dictionary=_herd(live)[a.key]
	if item==FEED:
		if live.clock<a.get('eat_until',0): return 'Eating • Fresh feed boosts speed'
		if use and (inv.is_creative() or inv.remove(FEED)):
			a.eat_until=live.clock+2.5
			a.fed_until=live.clock+90
			Audio.emit(live.field,'horse.feed',a.node.position)
			live.say('Fed • Faster for 90 seconds')
			live.save()
		return bind+'   Feed horse'
	if item==SADDLE and not data.saddle:
		if use and (inv.is_creative() or inv.remove(SADDLE)):
			data.saddle=true
			Audio.emit(live.field,'trail.saddle',a.node.position)
			Tack.saddle(a.node)
			live.save()
		return bind+'   Fit saddle'
	return ''

# Use the mounted horse first, otherwise the closest valid owned horse,
# including streamed-out steeds. XP is cumulative across the three ranks.
func profile(live,preferred:='') -> Dictionary:
	var herd:=_herd(live)
	var keys:Array[String]=[]
	var best:=INF
	var key:=''
	for id in herd:
		var q:=_position(herd[id])
		if not id is String or id.is_empty() or not q.is_finite(): continue
		keys.append(id)
		var d:=q.distance_squared_to(live.world.player.global_position)
		if d<best:
			key=id
			best=d
	if keys.is_empty(): return {}
	keys.sort()  # Stable cycling order before and after JSON key sorting.
	if preferred in keys: key=preferred
	elif riding in keys: key=riding
	var index:=keys.find(key)
	var data:Dictionary=herd[key]
	var level:=_rank(data)
	var name:String='Stable horse' if key.begins_with('stable/') else 'Trail horse'
	var distance:=roundi(_position(data).distance_to(live.world.player.global_position))
	return {'key':key,'number':index+1,'count':keys.size(),'next':keys[(index+1)%keys.size()],
		'follow':_follows(data),'ridden':riding==key,'distance':distance,
		'name':name,'level':level,'xp':floori(_xp(data)),'threshold':[80,240,0][level-1],
		'speed':_speed(live,live.actors.get(key,{}),level),'jump':_height(level),
		'tied':data.get('post') is String and not data.post.is_empty(),'saddled':data.get('saddle') is bool and data.saddle}

func selection(live) -> String:
	var preferred=live.state.get('selected_horse')
	return preferred if preferred is String else ''

# Whistle once to close the usual following gap. Only Follow persists; the
# short approach ends on arrival, a new order, hitching or mounting.
func call_horse(live) -> void:
	if mounted or live.rowboat.mounted:
		live.say('Already mounted • Dismount first' if mounted else 'Land the boat first')
		return
	var horse:=profile(live,selection(live))
	if horse.is_empty():
		live.say('No horse • Tame one or visit a stable')
		return
	if horse.tied:
		live.say('Horse %d is tied • Use a lasso on the post' % horse.number)
		return
	var key:String=horse.key
	var data:Dictionary=_herd(live)[key]
	var a:Dictionary=live.actors.get(key,{})
	if (not a.is_empty() and (a.kind!='horse' or a.hp<=0)) or data.get('post','')!='':
		live.say('Horse unavailable')
		return
	var p:Vector3=live.world.player.global_position-HIP
	var q:=_position(data)
	var recall:=_remote(live,q,p,not a.is_empty())
	if recall or a.is_empty() or a.group!='steed':
		if recall: q=Follow.landing(live,p)
		if not q.is_finite() or not _clear(live,q):
			live.say('Not enough space • Try open ground')
			return
		if _place(live,key,data,q,p,recall).is_empty():
			live.say('Horse unavailable • Try again later')
			return
	if not command(live,'Follow',key): return
	called=key
	call_gap=INF
	Audio.emit(live.field,'trail.whistle',Vector3.INF,.7)
	live.say('Whistled • Horse %d is coming' % horse.number)

func _check_approach(live,a:Dictionary,p:Vector3) -> void:
	var q:Vector3=a.node.position
	var gap:=q.distance_to(p)
	if not a.trail.moving:
		if gap>4 or not live.unobstructed(p+HIP,q+HIP):
			# A ledge can stop horizontal movement with the horse still far
			# above us. Park it before normal Follow can recall it next tick.
			command(live,'Wait',called)
			live.say('Horse blocked • Try open ground')
		else: called=''
	elif gap<call_gap-.25:
		call_gap=gap
		call_deadline=live.clock+2.5
	elif live.clock>=call_deadline:
		command(live,'Wait',called)
		live.say('Horse blocked • Clear the path and whistle again')

func _follows(data:Dictionary) -> bool:
	return data.get('follow') is bool and data.follow and data.get('post','')==''

# Riding suspends the order. Hitching explicitly parks the horse until called again.
func command(live,order:String,key:String) -> bool:
	var data=_herd(live).get(key)
	if key==riding or order not in ['Follow','Wait'] or not _position(data).is_finite(): return false
	if data.get('post','')!='': return false
	if called==key: called=''
	data.follow=order=='Follow'
	live.save()
	return true

func _xp(data:Dictionary) -> float:
	return clampf(data.xp,0,1000000) if _number(data.get('xp')) else 0.0

func _rank(data:Dictionary) -> int:
	var xp:=_xp(data)
	return 3 if xp>=240 else (2 if xp>=80 else 1)

func _height(rank:int) -> float:
	return 1.6+.55*(rank-1)

func _speed(live,a:Dictionary,rank:int) -> float:
	return (9.5+1.5*rank)*(1.15 if live.clock<a.get('fed_until',0) else 1.0)

func _rise(data:Dictionary) -> int:
	return 2 if _rank(data)>=2 else 1

func _leave(player) -> void:
	if motion.flying:
		var live=player.get_parent()._living
		if live.actors.has(riding): live.actors[riding].node.position=motion.launch
	motion=Motion.new()
	gait=Gait.new()
	player.camera().position=eye_rest
	player.velocity=Vector3.ZERO
	riding=''
	mounted=false

func _dismount(live) -> void:
	if motion.flying:
		live.say('Wait for landing to dismount')
		return
	var player=live.world.player
	var horse:Node3D=live.actors[riding].node
	for side in [1,-1,2,-2,0,3,-3,4]:
		var q:=horse.position+Vector3.FORWARD.rotated(Vector3.UP,player.view_yaw+side*PI/4)*1.42
		for dy in [0,-1]:
			var landing:Vector3=q+Vector3.UP*dy
			if not _clear(live,landing,.32) or not live.unobstructed(horse.position+HIP,landing+HIP): continue
			if player.test_move(Transform3D(player.basis,landing+HIP+Vector3.UP*.02),Vector3.ZERO): continue
			Fauna.pose(horse,0)
			_leave(player)
			player.global_position=landing+HIP+Vector3.UP*.01
			live.save()
			return
	live.say('No safe footing • Ride to open ground')

func _pose(player,a:Dictionary,dt:float) -> bool:
	player.rotation.y=player.view_yaw
	player.camera().rotation.x=player.view_pitch
	a.node.rotation.y=player.view_yaw+PI*.5
	motion.lower_head(player.get_parent(),a.node.position,dt)
	return gait.pose(player,a.node,motion,dt)

func _seated(live,player) -> bool:
	var a:Dictionary=live.actors.get(riding,{})
	return _herd(live).has(riding) and is_instance_valid(a.get('node')) and player.global_position.distance_to(a.node.position+HIP)<=.6

func _resume_feet(live,q:Vector3) -> Vector3:
	# The horse can stop or push off with only one hoof on a ledge. The unmounted
	# player's stream hold needs support directly beneath the capsule centre.
	if not _clear(live,q,.32):
		for x in range(floori(q.x-.39),floori(q.x+.39)+1):
			for z in range(floori(q.z-.39),floori(q.z+.39)+1):
				var footing:=Vector3(x+.5,q.y,z+.5)
				if _clear(live,footing,.32): return footing
	return q

func _record_feet(live,data:Dictionary,q:Vector3) -> Vector3:
	# LivingWorld can save before it asks the player to save. Keep the record
	# safe from the outset without moving the live horse or its launch point.
	var feet:=_resume_feet(live,q)
	var xyz:=[feet.x,feet.y,feet.z]
	if data.get('feet')!=xyz:
		data.feet=xyz
		live.mana_dirty=true  # shared living.json flush flag, as for rowboats
	return feet

func resume_position(live,player) -> Vector3:
	if not mounted or not _seated(live,player): return player.position
	var q:Vector3=motion.launch if motion.flying else live.actors[riding].node.position
	return _record_feet(live,_herd(live)[riding],q)+HIP

func drive(player,delta:float) -> bool:
	if not mounted: return false
	var live=player.get_parent()._living
	if not _seated(live,player):
		_leave(player)
		return false
	var a:Dictionary=live.actors[riding]
	if player.inventory_open or not player.captured() or live.world.player_held_by_stream: return true
	player._poll_pointer()
	var look:=Vector2(int(Input.is_key_pressed(KEY_HOME))-int(Input.is_key_pressed(KEY_END)),int(Input.is_key_pressed(KEY_PAGEUP))-int(Input.is_key_pressed(KEY_PAGEDOWN)))
	player.view_yaw+=look.x*delta*player.LOOK_KEY_RATE
	player.view_pitch=clampf(player.view_pitch+look.y*delta*player.LOOK_KEY_RATE,-player.LOOK_CLAMP,player.LOOK_CLAMP)
	var axis:Vector2=(player.touch_move+Input.get_vector('move_left','move_right','move_forward','move_back')).limit_length()
	var data:Dictionary=_herd(live)[riding]
	var rank:=_rank(data)
	var speed:=_speed(live,a,rank)
	gait.top=speed
	if not Input.is_action_pressed('sprint'): speed*=.8
	var wish:=Vector3(axis.x,0,axis.y).rotated(Vector3.UP,player.view_yaw)*speed
	var start:Vector3=motion.launch if motion.flying else a.node.position
	var in_air:=motion.flying
	var q:=motion.advance(live,a.node.position,wish,delta,_rise(data),_height(rank))
	a.node.position=q
	player.global_position=q+HIP
	var contact:=_pose(player,a,minf(.1,delta))
	if motion.flying:
		# The last timed save may predate the run-up. Persist the horse at
		# takeoff once, without awarding travel XP until landing.
		if not in_air: live.save()
		return true
	if contact or in_air: Audio.emit(live.field,'rpg.hoof',q,.08)
	var dist:=Vector2(q.x-start.x,q.z-start.z).length()
	if dist>.001:
		_record_feet(live,data,q)
		data.yaw=a.node.rotation.y
		data.xp+=dist
		if rank!=_rank(data): live.say('Riding %d • Faster • Jump %.1f' % [_rank(data),_height(_rank(data))])
		if in_air or live.clock>=checkpoint:
			checkpoint=live.clock+5
			live.save()
	return true

# Aim chooses the post, not proximity. Prefer its current occupant; otherwise
# hitch the nearest free steed with a clear lead to that exact post.
func _hitch(live,p:Vector3,use:bool,bind:String) -> String:
	if not live.world.player.has_method('camera'): return ''
	var cam:Camera3D=live.world.player.camera()
	var post:String=live.decor.target(cam)
	if post=='' or int(live.decor.records[post][0])!=POST: return ''
	var box:AABB=live.decor.box_for(live.decor.records[post])
	var eye:=cam.global_position
	var hit=box.intersects_ray(eye,-cam.global_basis.z)
	if hit==null or not live.unobstructed(eye,hit+cam.global_basis.z*.025): return ''
	var herd:=_herd(live)
	var best:=3.6
	var chosen:={}
	for a in live.actors.values():
		if a.group!='steed' or a.hp<=0 or not a.node.visible or not herd.has(a.key): continue
		var data:Dictionary=herd[a.key]
		if data.post==post:
			chosen=a
			break
		var feet:Vector3=a.node.position
		var dist:=feet.distance_to(live.decor.pieces[post].position)
		if data.post!='' or dist>=best or feet.distance_to(p)>4.5: continue
		var from:=feet+Vector3.UP*1.4
		var dir:=from.direction_to(box.get_center())
		var face=box.intersects_ray(from,dir)
		if face!=null and live.unobstructed(from,face-dir*.025):
			best=dist
			chosen=a
	if chosen.is_empty(): return ''
	var record:Dictionary=herd[chosen.key]
	var tied:bool=record.post==post
	if use:
		record.post='' if tied else post
		record.follow=false
		if called==chosen.key: called=''
		_tether(live,chosen,record)
		live.save()
	return bind+('   Untie horse' if tied else '   Tie horse to post')

func _tether(live,a:Dictionary,data:Dictionary) -> void:
	var lead:Node3D=a.node.get_node_or_null('Tether')
	var post=live.decor.records.get(data.post)
	if not post is Array or post.is_empty() or int(post[0])!=POST:
		data.post=''
		if lead: lead.free()
		return
	if lead or not live.decor.pieces.has(data.post): return
	var box:AABB=live.decor.box_for(post)
	var knot:=box.get_center()+Vector3.UP*box.size.y*.31
	var side:float=signf(a.node.to_local(knot).z)
	if side==0: side=1.0
	lead=Tack.lead(a.node)
	lead.name='Tether'
	Tack.stretch(lead,Tack.halter(a.node).to_global(Vector3(0,0,side*.28)),knot)
