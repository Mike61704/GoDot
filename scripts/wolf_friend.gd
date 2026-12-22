extends RefCounted
## One bond per seed. The companion uses Living's movement and pose, but stays
## outside its attackable/lootable population (including player AoE and arrows).
const Audio=preload('res://scripts/play_audio.gd')
const Animals=preload('res://scripts/fauna.gd')
const Gear=preload('res://scripts/wolf_friend_gear.gd')
const BONE=312
const ARMOR=644
const SAVE='wolf_friend'
const NAME='Ash'
const SKILLS=['fangs','hide','spirit']
const Watch=preload('res://scripts/town_life.gd')
var loaded:Dictionary={}
var wolf:Dictionary={}
var last:=0.0
var retry:=0.0
var stuck:=0.0
var heal_at:=0.0
var next_search:=0.0
var target_key:=''
var windup_id:=0
var windup:=0.0
var bite_at:=0.0
var impact:=-1.0
var extension:=1.0

func _number(v)->bool:
	return (v is int or v is float) and is_finite(v)

func _integer(v,low:int,high:int)->int:
	return int(v) if _number(v) and low<=v and v<=high and v==floorf(v) else low

func _data(live)->Dictionary:
	var d=live.state.get(SAVE)
	if not d is Dictionary or not d.get('source') is String or d.source.is_empty(): return {}
	if is_same(d,loaded): return d
	loaded=d
	d.level=_integer(d.get('level'),1,10)
	d.xp=_integer(d.get('xp'),0,_threshold(d)-1)
	var remaining:int=d.level-1
	for key in SKILLS:
		d[key]=_integer(d.get(key),0,mini(remaining,3))
		remaining-=d[key]
	d.hp=_integer(d.get('hp',_max_hp(d)),0,_max_hp(d))
	d.armor=d.get('armor') is bool and d.armor
	d.down=clampf(d.down,0,12) if _number(d.get('down')) else 0.0
	if d.get('order') not in ['Stay','Guard'] or not _position(d.get('post')).is_finite(): d.order='Follow'
	return d

func _max_hp(d:Dictionary)->int: return 24+2*(d.level-1)+6*d.hide
func _threshold(d:Dictionary)->int: return 12+4*(d.level-1)
func _points(d:Dictionary)->int: return d.level-1-d.hide-d.fangs-d.spirit

func profile(live)->Dictionary:
	var d:=_data(live)
	if d.is_empty(): return {}
	return {name=NAME,level=d.level,xp=d.xp,threshold=_threshold(d),hp=d.hp,max_hp=_max_hp(d),
		armor=d.armor,points=_points(d),fangs=d.fangs,hide=d.hide,spirit=d.spirit,
		stay=d.order!='Follow',guard=d.order=='Guard'}

func learn(live,key:String)->bool:
	var d:=_data(live)
	if d.is_empty() or key not in SKILLS or _points(d)<1 or d[key]>=3: return false
	d[key]+=1
	if key=='hide' and d.hp>0: d.hp+=6
	live.save()
	Audio.pickup(live.field,true)
	return true

func _aim(live,p:Vector3)->Dictionary:
	if not live.world.player.has_method('camera'): return {}
	var cam:Camera3D=live.world.player.camera()
	if not cam: return {}
	var eye:=cam.global_position
	var best:=4.0
	var result:={}
	var candidates:Array=live.actors.values()
	if not wolf.is_empty(): candidates.append(wolf)
	for a in candidates:
		if a.group=='loot' or a.hp<=0 or not a.node.visible or p.distance_to(a.node.position)>4.5: continue
		var box:AABB=live.body_bounds(a)
		var point=eye if box.has_point(eye) else box.intersects_ray(eye,-cam.global_basis.z)
		if point!=null and eye.distance_to(point)<best and live.unobstructed(eye,point) and live.unobstructed(point,box.get_center()):
			best=eye.distance_to(point)
			result=a
	return result if result.get('kind')=='wolf' and result.group=='animal' else {}

func gear_hint(live,p:Vector3,use:bool)->String:
	var text:=_action(live,p,use)
	if use and not text.is_empty(): live.say(text)
	return text

func _action(live,p:Vector3,use:bool)->String:
	if live.horse_ride.mounted or live.rowboat.mounted or live.guarding: return ''
	var bind:='Use' if live.world.player.get('touch_mode') else 'RMB'
	var inv=live.world._inventory
	var held:int=inv.active_item()
	if held!=BONE and (held not in [0,ARMOR] or wolf.is_empty()): return ''
	var a:=_aim(live,p)
	if a.is_empty(): return ''
	if is_same(a,wolf):
		var d:=_data(live)
		if d.hp==0: return NAME+' • Recovering (%ds)'%ceili(d.down)
		if held==ARMOR:
			if d.armor: return NAME+' already wears wolf armor'
			if not use: return bind+'   Equip wolf armor on '+NAME
			if not inv.is_creative() and not inv.remove(ARMOR): return ''
			d.armor=true
			Gear.fit(a.node,true)
			a.erase('parts')
			Audio.emit(live.field,'trade.pickup',a.node.position)
			live.save()
			return NAME+' • Wolf armor fitted'
		if held not in [0,BONE]: return ''
		var order:String={'Stay':'Guard','Guard':'Follow'}.get(d.get('order'),'Stay')
		if not use: return '%s • %s    %s   %s'%[NAME,d.order,bind,order]
		d.order=order
		var at:Vector3=a.node.position
		d.post=[at.x,at.y,at.z]
		a.erase('waypoints')
		_cancel()
		live.save()
		return NAME+' • '+order
	if held!=BONE: return ''
	if not _data(live).is_empty(): return 'Already bonded to '+NAME
	if not use: return bind+'   Tame wolf with Bone'
	if not inv.is_creative() and not inv.remove(BONE): return ''
	var q:Vector3=a.node.position
	live.state[SAVE]={source=a.key,feet=[q.x,q.y,q.z],yaw=a.node.rotation.y}
	live.state['dead/'+a.key]=live.world._day
	_data(live)
	live.actors.erase(a.key)
	_adopt(a.node,false)
	Audio.emit(live.field,'wolf.feed',q,.65)
	live.save()
	return NAME+' bonded • Follow • Use empty hand or Bone for orders'

func _adopt(node:Node3D,armor:bool):
	Gear.fit(node,armor)
	node.set_meta('snarl',0.0)
	node.set_meta('snap',0.0)
	wolf={node=node,kind='wolf',group='animal',hp=24,goal=node.position,phase=0.0,
		base_scale=Vector3.ONE,hit=0.0}
	Animals.pose(node,0)

func _position(xyz)->Vector3:
	if not xyz is Array or xyz.size()!=3 or not xyz.all(_number): return Vector3.INF
	var q:=Vector3(xyz[0],xyz[1],xyz[2])
	if not q.is_finite() or q.y<0 or q.y>=WorldGen.REGION_HEIGHT: return Vector3.INF
	return q

func _landing(live,base:Vector3,beside:bool)->Vector3:
	# Sample actual feet, not the surface heightmap (travel includes caves).
	for offset in [Vector3.ZERO,Vector3.LEFT,Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD,
		Vector3(1,0,1),Vector3(-1,0,1),Vector3(1,0,-1),Vector3(-1,0,-1)]:
		if beside and offset==Vector3.ZERO: continue
		var q:Vector3=base+offset*1.8
		if offset!=Vector3.ZERO: q=q.floor()+Vector3(.5,0,.5)
		q.y=live.floor_at(floori(q.x),roundi(base.y),floori(q.z),true)
		if q.y<0 or not live.clear_body(q,.36): continue
		if offset==Vector3.ZERO or live.unobstructed(base+Vector3.UP,q+Vector3.UP): return q
	return Vector3.INF

func _arrive(live,d:Dictionary,base:Vector3,p:Vector3)->bool:
	var posted:bool=d.order!='Follow'
	if posted and base.distance_to(p)>60:
		if not wolf.is_empty(): wolf.node.hide()
		return false
	var q:=_position(d.get('feet')) if wolf.is_empty() else Vector3(wolf.node.position)
	var far:=base.distance_to(q)>14 or stuck>2.5
	if not wolf.is_empty() and wolf.node.visible and not far: return true
	if not wolf.is_empty(): wolf.node.hide()
	if live.clock<retry: return false
	retry=live.clock+.45
	q=_landing(live,base,not posted) if far else _landing(live,q,false)
	if not q.is_finite() and not far: q=_landing(live,base,not posted)
	if not q.is_finite() and posted and base.distance_to(p)<6:
		q=_landing(live,p,true)
		if q.is_finite(): d.post=[q.x,q.y,q.z]
	if not q.is_finite(): return false
	if wolf.is_empty():
		var node:=Animals.create('wolf')
		live.add_child(node)
		node.rotation.y=d.yaw if _number(d.get('yaw')) else 0.0
		_adopt(node,d.armor)
	wolf.node.position=q
	wolf.node.show()
	wolf.erase('waypoints')
	retry=0
	stuck=0
	return true

func tick(live,p:Vector3):
	var d:=_data(live)
	if d.is_empty(): return
	var dt:=clampf(live.clock-last,0,.1)
	last=live.clock
	var post:=_position(d.get('post')) if d.order!='Follow' else Vector3.INF
	var base:=post if post.is_finite() else p
	if not _arrive(live,d,base,p):
		_cancel()
		_rest(live,d,dt)
		return
	var here:Vector3=wolf.node.position
	var distance:=here.distance_to(base)
	wolf.goal=base if distance>(.45 if post.is_finite() else 2.2) else here
	wolf.node.set_meta('snarl',0.0)
	var enemy:=_find(live,d,base)
	if enemy.is_empty():
		windup_id=0
		_rest(live,d,dt)
	else: _fight(live,d,enemy,dt)
	wolf.node.set_meta('snap',maxf(0,1-(live.clock-impact)/.24) if d.hp>0 else 0.0)
	if d.hp==0: wolf.goal=here
	live.walk(wolf,dt,8.8 if distance>5 else 5.2)
	# Shorten the wild lunge for close targets instead of clipping through them.
	if live.clock-impact<.24: wolf.node.get_node('Body').position.x*=extension
	if d.hp==0: Gear.rest(wolf.node)
	var q:Vector3=wolf.node.position
	stuck=stuck+dt if d.hp>0 and enemy.is_empty() and distance>4 and q==here else 0.0
	d.feet=[q.x,q.y,q.z]
	d.yaw=wolf.node.rotation.y

func _cancel():
	windup_id=0
	target_key=''
	next_search=0

func _hostile(a:Dictionary)->bool:
	if a.is_empty() or a.hp<=0 or not a.node.visible or a.get('sleeping',false): return false
	if a.group=='animal': return a.get('quarry')=='@player'
	if a.group not in ['enemy','boss']: return false
	# Leave the last hit on one-time encounters to their participant.
	return a.hp>1 or not _protected(a)

func _protected(a:Dictionary)->bool:
	return (a.group=='boss' or a.get('quest',false) or a.key.begins_with('vault/') or a.key.begins_with('briar/')) and not a.get('guard_assist',false)

func _visible(live,a:Dictionary,base:Vector3,radius:float)->bool:
	if not _hostile(a): return false
	var q:Vector3=a.node.position
	var here:Vector3=wolf.node.position
	return q.distance_to(base)<radius and absf(here.y-q.y)<2.5 and live.unobstructed(here+Vector3.UP*.77,q+Vector3.UP*.8)

func _find(live,d:Dictionary,base:Vector3)->Dictionary:
	if d.order=='Stay' or d.hp==0 or live.world._inventory.is_creative(): return {}
	var radius:=5.0 if d.order=='Guard' else 8.0
	var result:Dictionary=live.actors.get(target_key,{})
	if _visible(live,result,base,radius): return result
	if live.clock<next_search: return {}
	next_search=live.clock+.24
	target_key=''
	var best:=10.0
	for a in live.actors.values():
		if not _hostile(a): continue
		var dist:float=wolf.node.position.distance_to(a.node.position)
		if dist<best and _visible(live,a,base,radius):
			best=dist
			target_key=a.key
	if target_key=='': return {}
	Audio.emit(live.field,'wolf.alarm',wolf.node.position,5)
	return live.actors[target_key]

func _counter(live,d:Dictionary,a:Dictionary):
	# Reserve only a free melee swing, never steal a spell or a committed tell.
	if a.group=='animal' or live.clock<a.attack or live.clock<a.get('stagger_until',0): return
	if a.has('tell') or a.has('shot') or live.spells.charges.has(a.key): return
	if a.get('aim','') not in ['','@wolf'] and live.clock-a.get('started',0)<.7: return
	a.stagger_until=live.clock+.00001
	a.goal=wolf.node.position
	if not live.contact(a,'@wolf'): return
	a.attack=live.clock+a.recovery
	d.hp=maxi(0,d.hp-maxi(1,a.power-(2 if d.armor else 0)))
	live.mana_dirty=true
	wolf.hit=live.clock+.15
	Audio.emit(live.field,'wolf.injury',wolf.node.position,.55)
	if d.hp==0:
		_cancel()
		d.down=12.0-2*d.spirit
		live.say(NAME+' is down • Recovering')
		live.save()

func _bite(live,d:Dictionary,a:Dictionary):
	var power:=4+int(d.fangs)
	if _protected(a): power=mini(power,a.hp-1)
	var before:int=a.hp
	if a.group=='animal': live.hit(a,power,false)
	else: Watch.guard_hit(live,a,power)
	Audio.emit(live.field,'combat.flesh',a.node.position,.35)
	if d.level>=10 or a.get('no_reward',false): return
	# A living foe can respawn at full health after streaming or reload.
	# Bound its training credit across those resets, not just per instance.
	if d.get('day')!=live.world._day or not d.get('trained') is Dictionary:
		d.day=live.world._day
		d.trained={}
	var cap:=mini(a.max_hp,48 if a.group=='boss' else 24)
	var earned:=_integer(d.trained.get(a.key),0,cap)
	var gain:=mini(cap-earned,before-maxi(0,a.hp))
	if gain<=0: return
	d.trained[a.key]=earned+gain
	d.xp+=gain
	live.mana_dirty=true
	if d.xp>=_threshold(d):
		d.xp-=_threshold(d)
		d.level+=1
		d.hp+=2
		live.say('%s • Level %d • +1 wolf point'%[NAME,d.level])
		Audio.pickup(live.field,true)
		live.save()
	elif a.hp<=0: live.save()

func _fight(live,d:Dictionary,a:Dictionary,dt:float):
	var here:Vector3=wolf.node.position
	var q:Vector3=a.node.position
	var now:float=live.clock
	heal_at=now+3.0
	if here.distance_to(q)>1.36 or absf(here.y-q.y)>=.85:
		wolf.goal=q
		windup_id=0
		return
	wolf.goal=here
	var yaw:=atan2(here.z-q.z,q.x-here.x)
	wolf.node.rotation.y=rotate_toward(wolf.node.rotation.y,yaw,dt*10)
	_counter(live,d,a)
	if d.hp==0 or now<bite_at or absf(angle_difference(wolf.node.rotation.y,yaw))>.3:
		windup_id=0
		return
	if windup_id!=a.node.get_instance_id():
		windup_id=a.node.get_instance_id()
		windup=now
	if now-windup<.32:
		wolf.node.set_meta('snarl',smoothstep(0,.22,now-windup))
		return
	windup_id=0
	bite_at=now+.95
	impact=now
	extension=clampf((here.distance_to(q)-1.1)/.24,0,1)
	_bite(live,d,a)

func _rest(live,d:Dictionary,dt:float):
	if d.hp==0:
		d.down=maxf(0,d.down-dt)
		if dt>0: live.mana_dirty=true
		if d.down==0:
			d.hp=ceili(_max_hp(d)*.6)
			live.say(NAME+' is back on patrol')
			live.save()
	elif d.hp<_max_hp(d) and live.clock>=heal_at:
		heal_at=live.clock+2.0
		d.hp=mini(_max_hp(d),d.hp+1+d.spirit)
		live.mana_dirty=true
