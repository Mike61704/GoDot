extends RefCounted
## Transient encounters. Use the world actor registry, daily death ledger and
## regular damage path. Never manufacture an enemy kill on the player's behalf.
const Audio=preload('res://scripts/play_audio.gd')
const BREEDS={
	'wolf':{hp=17,speed=4.6,reach=1.36,power=3,radius=10,wind=.39,rest=1.35},
	'coyote':{hp=12,speed=5.0,reach=1.23,power=2,radius=8,wind=.34,rest=1.45},
	'bear':{hp=40,speed=3.4,reach=1.7,power=5,radius=7,wind=.62,rest=2.1},
	'alligator':{hp=27,speed=2.8,reach=1.65,power=4,radius=6,wind=.46,rest=1.85}}
const Difficulty=preload('res://scripts/difficulty.gd')
const PLAYER='@player'
const WATCH=['guard','knight','hunter']
const Ground=preload('res://scripts/spawn_ground.gd')
const Biome=WorldGen.Biome
const LIMIT=4
var last:=0.0
var next_scan:=0.0

static func habitat(biome:int,roll:int) -> String:
	match biome:
		Biome.MARSH: return 'alligator'
		Biome.COAST: return 'alligator' if roll%3==0 else ''
		Biome.WOODS,Biome.TAIGA: return 'bear' if roll%3==0 else 'wolf'
		Biome.FOOTHILLS: return 'bear' if roll%2==0 else 'wolf'
		Biome.ALPINE: return 'wolf'
		Biome.DUNES,Biome.MESA: return 'coyote'
		Biome.MEADOW: return 'coyote' if roll%3==0 else ''
	return ''

func _scan(live,p:Vector3):
	var occupied:=[]
	for a in live.actors.values():
		if a.group!='animal' or not BREEDS.has(a.kind): continue
		if a.key.begins_with('den/') and a.node.position.distance_to(p)>70:
			live.remove_actor(a.key)
		else: occupied.append(a.home)
	if occupied.size()>=LIMIT or live.actors.size()>=76: return
	var center:=Vector2i(floori(p.x/36),floori(p.z/36))
	for dz in range(-2,3):
		for dx in range(-2,3):
			var cell:=center+Vector2i(dx,dz)
			var key:='den/'+str(cell)
			if live.actors.has(key) or live.state.get('dead/'+key,-1)==live.world._day: continue
			var roll:=WorldGen._hash2(live.gen._seed+512,cell.x,cell.y)
			var x:=cell.x*36+6+roll%24
			var z:=cell.y*36+6+(roll>>10)%24
			var region:=Vector2i(x>>8,z>>8)
			var rd:Variant=live.world.regions.get(region)
			if not rd is Dictionary or not rd.has('heightmap'): continue
			var site:Dictionary=live.sites.get(region,{})
			if site.has('center'):
				var offset:=Vector2(x&255,z&255)-Vector2(site.center.x,site.center.z)
				if offset.length()<(30 if site.get('hamlet',false) else 68): continue
			var q:=Vector3(x+.5,live.ground(x,z),z+.5)
			if q.distance_to(p)<16 or q.distance_to(p)>50 or absf(q.y-p.y)>14: continue
			if occupied.any(func(home): return home.distance_to(q)<24): continue
			var kind:=habitat(live.gen.landscape(x,z).y,roll>>20)
			# The bonded individual travels with its owner; don't also spawn it at the den tomorrow.
			if kind=='wolf' and live.state.get('wolf_friend') is Dictionary and live.state.wolf_friend.get('source')==key: continue
			if kind=='' or not Ground.allowed(live,q): continue
			live.add_actor(key,'animal',kind,q)
			return

func tick(live,p:Vector3):
	var dt:=clampf(live.clock-last,0,.1)
	last=live.clock
	if live.clock>=next_scan:
		next_scan=live.clock+2.4
		_scan(live,p)
	var population:=0
	for a in live.actors.values():
		if a.group!='animal' or not BREEDS.has(a.kind) or not live.actors.has(a.key): continue
		population+=1
		if population>LIMIT:
			live.remove_actor(a.key)
			continue
		if not a.has('quarry'):
			a.max_hp=BREEDS[a.kind].hp
			a.hp+=a.max_hp-9
			a.quarry=''
		# Consume just this simulation step so legacy grazing/hunting and
		# resident routines cannot move or strike a second time in the same tick.
		a.stagger_until=live.clock+.00001
		if a.node.position.distance_to(p)<=60: _update(live,a,p,dt)

func _eligible(b:Dictionary) -> bool:
	if b.is_empty() or b.hp<=0 or b.get('sleeping',false) or not b.node.visible: return false
	if b.group=='enemy':
		if b.get('quest',false) or b.get('no_reward',false): return false
		return not b.key.begins_with('vault/') and not b.key.begins_with('briar/')
	return b.group in ['town','citizen'] and b.get('title','')!='Child'

func _visible(live,a:Dictionary,q:Vector3) -> bool:
	var h:=.34 if a.kind=='alligator' else .79
	return absf(a.node.position.y-q.y)<2.5 and live.unobstructed(a.node.position+Vector3.UP*h,q+Vector3.UP*.82)

func _choose(live,a:Dictionary,p:Vector3,ally:Node3D) -> String:
	var here:Vector3=a.node.position
	var best:float=BREEDS[a.kind].radius
	var key:=''
	if ally:
		best=here.distance_to(ally.position)
		key='@ally:'+str(ally.get_instance_id())
	elif not live.world._inventory.is_creative() and here.distance_to(p)<best and _visible(live,a,p):
		best=here.distance_to(p)
		key=PLAYER
	for b in live.actors.values():
		if not _eligible(b): continue
		var d:=here.distance_to(b.node.position)
		if d<best and _visible(live,a,b.node.position):
			best=d
			key=b.key
	return key

func _update(live,a:Dictionary,p:Vector3,dt:float):
	var stats:Dictionary=BREEDS[a.kind]
	var here:Vector3=a.node.position
	var now:float=live.clock
	var ally:Node3D
	var previous:String=a.quarry
	var scouting:bool=previous=='' and now>=a.get('look',0) and here.distance_to(a.home)<6
	# Keep NPC fights committed. Reconsider the party during pursuit, even
	# mid-windup, but never let a new target inherit another target's bite.
	if Difficulty.current()==Difficulty.PEACEFUL:
		# Keep tameable wolves and wild herds, but abandon even a pending bite.
		a.quarry=''
		a.erase('bite')
	elif scouting or previous==PLAYER or previous.begins_with('@ally'):
		if not live.world._inventory.is_creative():
			ally=live.aggro.pick_filtered(live,a,p,stats.radius,func(q:Vector3):
				return q.distance_to(a.home)<=15 and _visible(live,a,q))
		if scouting:
			a.look=now+.32
			a.quarry=_choose(live,a,p,ally)
		elif ally: a.quarry='@ally:'+str(ally.get_instance_id())
		elif previous!=PLAYER: a.quarry=PLAYER if here.distance_to(p)<stats.radius else ''
		if a.quarry!=previous:
			a.erase('bite')
			if a.quarry!='':
				var warning:String={'wolf':'wolf.alarm','coyote':'trail.coyote','bear':'trail.bear','alligator':'combat.warning'}[a.kind]
				Audio.emit(live.field,warning,here,2.0)
	if not a.quarry.begins_with('@ally'): ally=null
	var b:Dictionary=live.actors.get(a.quarry,{})
	var player:bool=a.quarry==PLAYER
	var valid:bool=not live.world._inventory.is_creative() if player else ally!=null or _eligible(b)
	var q:Vector3=ally.position if ally else (p if player or not valid else b.node.position)
	var d:=here.distance_to(q)
	var snarl:=0.0
	var snap:=maxf(0,1-(now-a.get('impact',-1))/.24)
	var pace:float=stats.speed
	# Living.hit marks player blows on animals. Allow a timely interruption,
	# then brace the next bite so rapid jabs cannot keep the jaws locked.
	if a.get('flee_until',0)>now:
		a.erase('flee_until')
		if a.has('bite') and now>=a.get('brace',0):
			a.erase('bite')
			a.attack=now+.35
			a.brace=now+2.6
	if not valid or q.distance_to(a.home)>15 or here.distance_to(a.home)>16 or d>14 or not _visible(live,a,q):
		a.erase('bite')
		if previous!='' or here.distance_to(a.home)>5:
			a.goal=a.home
			a.timer=now+3
		a.quarry=''
		if now>=a.timer:
			a.timer=now+5
			a.goal=a.home+Vector3.RIGHT.rotated(Vector3.UP,a.phase)*2.8
		pace=1.1
	else:
		a.goal=q
		if d<=stats.reach and absf(here.y-q.y)<.85:
			a.goal=here
			var yaw:=atan2(here.z-q.z,q.x-here.x)
			a.node.rotation.y=rotate_toward(a.node.rotation.y,yaw,dt*10)
			if absf(angle_difference(a.node.rotation.y,yaw))>=.3:
				a.erase('bite')
			elif now>=a.attack:
				if not a.has('bite'): a.bite=now
				snarl=smoothstep(0,stats.wind*.65,now-a.bite)
				if now-a.bite>=stats.wind:
					a.erase('bite')
					a.attack=now+stats.rest
					a.impact=now
					snarl=0
					snap=1
					if ally: live.aggro.harm(live,ally,stats.power)
					elif player: live.damage(stats.power,a.kind.capitalize(),here)
					else:
						var amount:int=stats.power if b.group=='enemy' else mini(stats.power,b.hp-1)
						if amount>0:
							Audio.emit(live.field,'combat.flesh',q,.35)
							live.hit(b,amount,false)
		else: a.erase('bite')
		if not b.is_empty() and b.hp>0: _defend(live,b,a,dt)
		if not live.actors.has(a.key): return
		for guard in live.actors.values():
			if guard.group not in ['town','citizen'] or guard.kind not in WATCH or guard.key==a.quarry: continue
			if guard.node.position.distance_to(here)<6 and _eligible(guard): _defend(live,guard,a,dt)
			if not live.actors.has(a.key): return
	a.node.set_meta('snarl',snarl)
	a.node.set_meta('snap',snap)
	live.walk(a,dt,pace)

func _defend(live,b:Dictionary,a:Dictionary,dt:float):
	var now:float=live.clock
	if b.get('stagger_until',0)>now or b.has('tell') or b.has('shot') or live.spells.charges.has(b.key): return
	var watch:bool=b.group!='enemy' and b.kind in WATCH
	if watch and b.home.distance_to(a.node.position)>14: return
	if watch and live.alarms.get(b.get('village',''),0)>now: return
	var q:Vector3=b.node.position
	var d:=q.distance_to(a.node.position)
	if (not watch and d>1.8) or not _visible(live,a,q): return
	b.stagger_until=now+.00001
	b.goal=a.node.position
	if d>1.8 or absf(q.y-b.goal.y)>=.85:
		live.walk(b,dt,4.1)
		return
	if now<b.attack: return
	if live.contact(b,a.key):
		var power:=7 if watch else int(b.get('power',2))
		Audio.emit(live.field,'combat.blade' if watch else 'combat.flesh',q,.4)
		live.hit(a,power,false)
		b.attack=now+(.95 if watch else 1.5)