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
const Tack = preload('res://scripts/horse_ride_tack.gd')
var caught := ''
var beat := 0.0
var pulls := 0
var rope:Node3D
var bar:ColorRect
var eye_rest:=Vector3.ZERO
var phase:=0.0
var checkpoint:=0.0
var mounted := false
var riding := ''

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
		if not support: return false
	if live.world.get_block_world(c.x,c.y,c.z)==Blocks.Id.WATER: return false
	return live.clear_body(q,r) and (not rider or live.clear_body(q+Vector3.UP,r))

func _own(live,a:Dictionary) -> void:
	var q:Vector3=a.node.position
	a.group='steed'
	Tack.halter(a.node)
	_herd(live)[a.key]={'feet':[q.x,q.y,q.z],'yaw':a.node.rotation.y,'xp':0,'saddle':false,'post':''}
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

func tick(live,p:Vector3) -> void:
	var herd:=_herd(live)
	for key in herd:
		var data=herd[key]
		var q:=_position(data)
		if not q.is_finite(): continue
		var a:Dictionary=live.actors.get(key,{})
		if not a.is_empty() and a.kind!='horse': continue
		if a.is_empty() or a.group!='steed':
			if q.distance_to(p)>80 or not _clear(live,q):
				if not a.is_empty(): live.remove_actor(key)
				continue
			if a.is_empty():
				live.add_actor(key,'animal','horse',q)
				if not live.actors.has(key): continue
				a=live.actors[key]
			a.group='steed'
			a.node.position=q
			a.node.rotation.y=float(data.yaw) if _number(data.get('yaw')) else 0.0
			data.xp=clampf(data.xp,0,1000000) if _number(data.get('xp')) else 0.0
			data.saddle=data.get('saddle') is bool and data.saddle
			if not data.get('post') is String: data.post=''
		Tack.halter(a.node)
		if data.saddle: Tack.saddle(a.node)
		if data.post!='': _tether(live,a,data)
		if riding!=key:
			var eating:=clampf((a.get('eat_until',0.0)-live.clock)*2,0,1)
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
			live.say('Horse tamed • Equip a saddle')
	return text

func hint(live,p:Vector3,use:bool) -> String:
	var player=live.world.player
	var bind:='Interact' if player.get('touch_mode') else OS.get_keycode_string(Bindings.key('interact'))
	if mounted:
		if not _seated(live,player):
			_leave(player)
			return ''
		var data:Dictionary=_herd(live)[riding]
		var text:='%s   Dismount • Riding %d • %d XP • Step %d' % [bind,_rank(data),data.xp,_rise(data)]
		if use: _dismount(live)
		return text
	if caught!='': return _pull(live,p,use,bind)
	var a:=_target(live,p)
	if a.is_empty(): return ''
	var inv=live.world._inventory
	var item:int=inv.active_item()
	if a.group=='animal':
		if item!=LASSO: return 'Wild horse • Equip a lasso'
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
	if data.post!='':
		if use:
			data.post=''
			_tether(live,a,data)
			live.save()
		return bind+'   Untie horse'
	if item==LASSO:
		var post:=_post(live,a.node.position)
		if post!='':
			if use:
				data.post=post
				_tether(live,a,data)
				live.save()
			return bind+'   Tie horse to post'
	if not data.saddle:
		if item!=SADDLE: return 'Tame horse • Equip a saddle'
		if use and (inv.is_creative() or inv.remove(SADDLE)):
			data.saddle=true
			Audio.emit(live.field,'trail.saddle',a.node.position)
			Tack.saddle(a.node)
			live.save()
		return bind+'   Fit saddle'
	if use:
		var q:Vector3=a.node.position
		if not _clear(live,q,.39,true) or not live.unobstructed(p+HIP,q+HIP):
			live.say('Move closer • Clear space above the saddle')
		else:
			mounted=true
			riding=a.key
			a.eat_until=0
			eye_rest=player.camera().position
			player.velocity=Vector3.ZERO
			player.global_position=q+HIP
			live.until=live.clock
			_pose(player,a,0)
	return bind+'   Ride horse • Lasso near post to tie'

func _rank(data:Dictionary) -> int:
	return 3 if data.xp>=240 else (2 if data.xp>=80 else 1)

func _rise(data:Dictionary) -> int:
	return 2 if _rank(data)>=2 else 1

func _leave(player) -> void:
	player.camera().position=eye_rest
	player.velocity=Vector3.ZERO
	riding=''
	mounted=false

func _dismount(live) -> void:
	var player=live.world.player
	var horse:Node3D=live.actors[riding].node
	for side in [1,-1,2,-2,0,3,-3,4]:
		var q:=horse.position+Vector3.FORWARD.rotated(Vector3.UP,player.view_yaw+side*PI/4)*1.42
		for dy in [0,-1]:
			var landing:Vector3=q+Vector3.UP*dy
			if not _clear(live,landing,.32) or not live.unobstructed(horse.position+HIP,landing+HIP): continue
			if player.test_move(Transform3D(player.basis,landing+HIP+Vector3.UP*.02),Vector3.ZERO): continue
			Fauna.pose(horse,phase)
			_leave(player)
			player.global_position=landing+HIP+Vector3.UP*.01
			live.save()
			return
	live.say('No safe footing • Ride to open ground')

func _pose(player,a:Dictionary,amount:float) -> void:
	player.rotation.y=player.view_yaw
	player.camera().rotation.x=player.view_pitch
	player.camera().position.y=1.89+.038*amount*absf(cos(phase))
	a.node.rotation.y=player.view_yaw+PI*.5
	Fauna.pose(a.node,phase,amount)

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

func _seated(live,player) -> bool:
	var a:Dictionary=live.actors.get(riding,{})
	return _herd(live).has(riding) and is_instance_valid(a.get('node')) and player.global_position.distance_to(a.node.position+HIP)<=.6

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
	var speed:=7.5+1.5*rank
	if Input.is_action_pressed('sprint'): speed+=2
	if live.clock<a.get('fed_until',0): speed*=1.15
	var move:=Vector3(axis.x,0,axis.y).rotated(Vector3.UP,player.view_yaw)*speed*minf(.1,delta)
	var steps:=ceili(move.length()/.17)
	var start:Vector3=a.node.position
	var q:=start
	for i in steps: q=_step(live,q,move/steps,_rise(data))
	var dist:=Vector2(q.x-start.x,q.z-start.z).length()
	if dist>.001:
		a.node.position=q
		player.global_position=q+HIP
		phase+=dist*2.35
		data.feet=[q.x,q.y,q.z]
		data.yaw=player.view_yaw+PI*.5
		data.xp+=dist
		Audio.emit(live.field,'trail.hooves',q,.27)
		if rank!=_rank(data): live.say('Riding %d • Faster • Step %d' % [_rank(data),_rise(data)])
		if live.clock>=checkpoint:
			checkpoint=live.clock+5
			live.save()
	_pose(player,a,axis.length() if dist>.001 else 0.0)
	return true

func _post(live,pos:Vector3) -> String:
	var best:=3.6
	var key:=''
	for id in live.decor.pieces:
		if int(live.decor.records[id][0])!=POST: continue
		var point:Vector3=live.decor.pieces[id].position
		var dist:=pos.distance_to(point)
		if dist<best and live.unobstructed(pos+Vector3.UP*1.5,point+Vector3.UP*1.6):
			key=id
			best=dist
	return key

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
