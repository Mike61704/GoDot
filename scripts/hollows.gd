extends RefCounted
## The two bells span solid rock by magic. No shaft, false doorway, edits or
## generated regions. A used pair outlives its writ so lost packs stay reachable.
const S=preload('res://scripts/writ_sites.gd')
const Path=preload('res://scripts/hollow_path.gd')
const Props=preload('res://scripts/hollow_props.gd')
const Echo=preload('res://scripts/hollow_echo.gd')
const Family=preload('res://scripts/writ_family.gd')
var caves:={}
var bells:={}
var cooldown:=0.0

func prepare(live,q:Dictionary) -> Array:
	if q.kind=='witness': q.latch=0
	q.ward=0
	q.cursor=0
	return Path.assign(live,q)

func valid(q:Dictionary) -> bool:
	if not Path.pair(q.route) or not q.get('trail') is Array: return false
	if q.trail.size()<Path.MIN_STEPS or q.trail.size()>Path.MAX_STEPS or q.trail.front()!=q.route[1]: return false
	if not (q.get('cursor') is int or q.get('cursor') is float) or not is_finite(q.cursor): return false
	if q.cursor<0 or q.cursor>=q.trail.size() or q.cursor!=floorf(q.cursor): return false
	if q.cursor!=0 and (q.kind=='toll' or q.stage<3): return false
	if q.kind!='toll' and q.stage==4 and not Family.arrived(q): return false
	if q.kind=='witness':
		if not (q.get('latch') is int or q.get('latch') is float): return false
		if q.latch!=0 and q.latch!=1 and q.latch!=2: return false
		if (q.latch==2)!=(q.stage>=2) or (q.stage==0 and q.latch!=0): return false
	if not (q.get('ward') is int or q.get('ward') is float) or not is_finite(q.ward): return false
	if q.ward!=floorf(q.ward) or int(q.ward) not in [0,1,2] or (q.ward!=0)!=(q.kind=='toll' and q.stage>=2): return false
	var prev:=S.pos(q.route[1])
	for i in q.trail.size():
		if not Path.point(q.trail[i]): return false
		var here:=S.pos(q.trail[i])
		if here.y!=prev.y or S.region(here)!=S.region(prev) or (i>0 and here.distance_squared_to(prev)!=1): return false
		prev=here
	return true

func below(live,q:Dictionary) -> bool:
	var p:Vector3=live.world.player.global_position
	if q.stage==0 or absf(p.y-q.route[1][1])>=5 or S.region(p)!=S.region(S.pos(q.route[1])): return false
	for a in q.trail:
		if absf(p.x-a[0])<13 and absf(p.z-a[2])<13: return true
	return false

func markers(live,result:Array) -> void:
	var saved=live.state.get('bell_links')
	if not saved is Dictionary: return
	var busy:={}
	for job in live.writs.active(live).values():
		if job.get('field')=='hollow' and job.stage<4 and Path.pair(job.route): busy[S.pos(job.route[0])]=true
	for route in saved.values():
		if not Path.pair(route): continue
		var top:=S.pos(route[0])
		if busy.has(top): continue
		var bottom:=S.pos(route[1])
		var p:Vector3=live.world.player.global_position
		var at:=bottom if S.region(p)==S.region(bottom) and absf(p.y-bottom.y)<5 else top
		result.append({id='bell/'+str(top),kind='writ',pos=Vector2(at.x,at.z),label='Bell · Hollow passage'})

func stop(q:Dictionary,i:=0) -> Vector3:
	return S.pos(q.trail[q.trail.size()/3+i*6])

func destination(live,q:Dictionary) -> Vector3:
	if not below(live,q): return S.pos(q.route[0])
	if q.stage==3 and q.kind!='toll' and not Family.arrived(q):
		var index:int=q.trail.size()-1-int(q.cursor)
		var actor:=S.pos(q.trail[index])
		if live.world.player.global_position.distance_to(actor)>6: return actor
		return S.pos(q.trail[maxi(0,index-4)])
	return S.pos(q.target)

func label(live,q:Dictionary) -> String:
	if not below(live,q): return 'Bell'
	if q.kind=='witness': return ['Bell','Far latch' if not q.latch else 'Near latch','Kit','Escort'][int(q.stage)]
	return (['Bell','Jack','Giles','Escort'] if q.kind=='collier' else ['Bell','Flames','Press','Exit'])[int(q.stage)]

func objective(live,q:Dictionary) -> String:
	if not below(live,q): return 'Ring the bronze bell to enter the Hollow'
	if q.kind=='witness':
		if q.stage==3 and not Family.arrived(q): return 'Lead Kit out   %d / %d'%[q.cursor,q.trail.size()-1]
		return ['','Open the far latch' if not q.latch else 'Double back to the near latch','Raise the grate for Kit','Ring the bell together'][int(q.stage)]
	if q.kind=='collier':
		if q.stage==3 and not Family.arrived(q): return 'Lead Giles to the bell   %d / %d'%[q.cursor,q.trail.size()-1]
		return ['','Take the lifting jack from the timber box','Lift the beams trapping Giles','Ring the bell to bring Giles out'][int(q.stage)]
	return ['','Bind one flame • Amber in or blue out','Take the die from the forger’s press','Carry the die back through the bell'][int(q.stage)]

func clue(q:Dictionary) -> String:
	if q.stage==0: return 'The bells are twins. The first takes you through stone; the second brings you back. Bring a lamp and a pick. Jump or avoid red spokes.'
	var at:=S.pos(q.route[1])
	var exit_text:='Bell: X %d Y %d Z %d. '%[floori(at.x),floori(at.y),floori(at.z)]
	if q.kind=='witness':
		if q.stage==1 and q.latch: return exit_text+'Turn around. Take the blue arrows back to the first lever. Mind the red spokes on the way.'
		return exit_text+['','Pass the first lever. Pull the far one first to take the weight off the chain. Neither will quiet the stone.',
			'The chain hangs loose. Follow amber arrows to Kit. Lift the iron grate, then lead him back.',
			'Walk just ahead of Kit on the blue trail. He waits if you run ahead. If the stone sings, get off the red spokes.'][int(q.stage)]
	if q.kind=='collier':
		return exit_text+['','Follow the amber arrows. Find a jack in the tool box before you try to shift the fallen roof.',
			'Giles is under the fallen beams. Use the jack. Get clear when the stone sings.',
			'Walk just ahead of Giles along the blue arrows. He waits if you run ahead. Restore blocked steps. Ring the bell together.'][int(q.stage)]
	if q.stage==1: return 'One flame stills the stone on the way in. Six paces beyond, twin flames protect the more dangerous way out. Choose only one.'
	var quiet:bool=q.ward==q.stage-1
	return exit_text+('Your ward holds. The stone sleeps. ' if quiet else 'Jump or leave the red spokes. ')+('Follow blue arrows home.' if q.stage==3 else 'Follow amber arrows to the press.')

func clear(id:String) -> void:
	if caves.has(id):
		caves[id].root.queue_free()
		caves.erase(id)

func empty() -> bool: return bells.is_empty() and caves.is_empty()

func sync(live,q:Dictionary,p:Vector3) -> void:
	if q.stage==0 or q.stage>=4 or not below(live,q) or not live.world.regions.get(S.region(p)) is Dictionary:
		clear(q.id)
		return
	if caves.has(q.id): return
	var root:=Props.dress(live,q)
	var echo:=Echo.new()
	echo.setup(root,q)
	var back:Array=q.trail.duplicate()
	back.reverse()
	caves[q.id]={root=root,echo=echo,back=back}

func links(live,jobs:Dictionary,p:Vector3) -> void:
	var keep:={}
	for q in jobs.values():
		if q.get('field')=='hollow': mount(live,q.route,q,p,keep)
	var saved=live.state.get('bell_links')
	if saved is Dictionary:
		for route in saved.values():
			if Path.pair(route): mount(live,route,{},p,keep)
	for at in bells.keys():
		if keep.has(at): continue
		bells[at].root.queue_free()
		bells.erase(at)

func mount(live,route:Array,q:Dictionary,p:Vector3,keep:Dictionary) -> void:
	for side in 2:
		var at:=S.pos(route[side])
		if keep.has(at) or at.distance_squared_to(p)>48*48 or not live.world.regions.get(S.region(at)) is Dictionary: continue
		keep[at]=true
		if not bells.has(at): bells[at]={root=Props.bell(live,at)}
		bells[at].q=q
		bells[at].route=route
		bells[at].side=side

func tick(live,jobs:Dictionary,p:Vector3,dt:float) -> void:
	for id in caves.keys():
		if not jobs.has(id): continue
		var q:Dictionary=jobs[id]
		if not below(live,q) or not live.world.regions.get(S.region(p)) is Dictionary: continue
		var cave:Dictionary=caves[id]
		if q.kind!='toll' and q.stage==3: Family.escort(live,q,cave.root,p,dt,cave.back)
		cave.echo.tick(live,p,q.stage==3 and q.kind=='toll')

# The die is a writ proof, not a tradeable stack. A death before crossing
# sends it back to the press in the same checkpoint as ordinary pack loss.
func fallen(live) -> bool:
	var q:Dictionary=live.writs.active(live).get('royal/toll',{})
	if q.get('stage')!=3 or not live.writs.valid(q): return false
	q.stage=2
	q.target=q.trail.back().duplicate()
	clear(q.id)
	live.writs.field.next_scan=0
	return true

func record(live,q:Dictionary,next:Vector3,ward:=0) -> bool:
	var old:Array=q.target
	var previous:int=q.ward
	q.stage+=1
	q.target=S.pack(next)
	if ward: q.ward=ward
	if live.try_save():
		clear(q.id)
		return true
	q.stage-=1
	q.target=old
	q.ward=previous
	live.say('Could not save the writ. Try again.')
	return false

func landing(live,at:Vector3,preferred:Vector3) -> Vector3:
	for delta in [preferred,Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK,Vector3.ZERO]:
		var goal:Vector3=at+delta
		if not S.free_space(live,goal): continue
		var ray:=PhysicsRayQueryParameters3D.create(goal+Vector3.UP*.45,goal-Vector3.UP*.25,1,[live.world.player.get_rid()])
		if not live.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return goal
	return Vector3.INF

func cross(live,bell:Dictionary) -> void:
	var down:bool=bell.side==0
	var q:Dictionary=bell.q
	var route:Array=bell.route
	var dest:=S.pos(route[1-bell.side])
	var preferred:=S.pos(q.trail[1])-dest if down and not q.is_empty() else Vector3.BACK
	var goal:=landing(live,dest,preferred)
	if goal==Vector3.INF:
		live.say('Bell landing blocked or loading • Clear the far side')
		return
	var message:='The Hollow • Follow amber arrows. Avoid red spokes.' if down else 'Back in daylight • Progress kept'
	if down and not q.is_empty() and q.stage==0:
		if not live.state.get('bell_links') is Dictionary: live.state.bell_links={}
		var k:=str(S.pos(route[0]))
		var old=live.state.bell_links.get(k)
		live.state.bell_links[k]=route.duplicate(true)
		if not record(live,q,stop(q,1 if q.kind=='witness' else 0)):
			if old==null: live.state.bell_links.erase(k)
			else: live.state.bell_links[k]=old
			return
	elif not down and not q.is_empty() and q.stage==3 and not live.world._inventory.is_creative() and (q.kind=='toll' or Family.arrived(q)):
		if not record(live,q,S.pos(q.origin)): return
		message='Die secured • Report to the King' if q.kind=='toll' else 'Giles: Tell Bess I’m coming home!'
		if q.kind=='witness': message='Kit: I’ll testify. Tell the King.'
	elif q.is_empty() or q.stage==4: message='The bells answer one another.'
	var player=live.world.player
	player.velocity=Vector3.ZERO
	player.global_position=goal+Vector3.UP*.86
	if down and not q.is_empty() and q.stage<4:
		var dir:=S.pos(q.trail[3])-goal
		player.view_yaw=atan2(-dir.x,-dir.z)
		player.view_pitch=-.25
	cooldown=live.clock+.85
	live.next_scan=live.clock
	live.writs.field.next_scan=0
	if not live.world._save_player(): message+=' • Position save pending'
	# Share the recording, not the town clock's minute-long cooldown.
	live.Audio.emit(live.field,'writ.hollow_bell',goal,1,false,preload('res://assets/field_audio/village.bell.ogg'))
	live.say(message)
	live.until=live.clock+4

func near(live,p:Vector3,at:Vector3) -> bool:
	return p.distance_to(at)<2.3 and live.world.regions.get(S.region(at)) is Dictionary and live.unobstructed(p+Vector3.UP*1.45,at+Vector3.UP*.85)

func prison(live,q:Dictionary,p:Vector3,use:bool,bind:String) -> String:
	var cell:=S.pos(q.trail.back())
	if q.stage==3: return ''
	if q.stage==2:
		if not near(live,p,cell): return ''
		if live.world._inventory.is_creative(): return 'Switch to Survival for fieldwork'
		if use and record(live,q,S.pos(q.route[1])):
			live.Audio.emit(live.field,'workshop.chest_open',cell,.5)
			live.say('Kit: Father was afraid. I’ll tell you why. Lead on!')
			sync(live,q,p)
		return bind+'   Raise the grate • Free Kit'
	var next:=stop(q,1-int(q.latch))
	if not near(live,p,next):
		if not near(live,p,stop(q,int(q.latch))) and not near(live,p,cell): return ''
		var tip:='Release the far latch first' if not q.latch else 'Go back to the near latch'
		if use: live.say(tip)
		return tip
	if live.world._inventory.is_creative(): return 'Switch to Survival for fieldwork'
	var text:=bind+('   Pull the far latch' if not q.latch else '   Pull the near latch')
	if use:
		var old:Array=q.target
		q.latch+=1
		q.stage=q.latch
		q.target=S.pack(stop(q) if q.latch==1 else cell)
		if not live.try_save():
			q.latch-=1
			q.stage=1
			q.target=old
			live.say('Could not save the latch. Pull again.')
		else:
			live.Audio.emit(live.field,'workshop.planks',next,.5)
			live.say('Slack chain • Go back to the near latch' if q.latch==1 else 'Unlocked • Follow amber arrows to Kit')
			clear(q.id)
			sync(live,q,p)
	return text

func hint(live,p:Vector3,use:bool,bind:String) -> String:
	for at in bells:
		var bell:Dictionary=bells[at]
		if not near(live,p,at): continue
		var q:Dictionary=bell.q
		if not q.is_empty() and not is_same(q,live.writs.active(live).get(q.id)): continue
		if bell.side==0 and live.world._inventory.is_creative(): return 'Switch to Survival to descend'
		if live.clock<cooldown: return ''
		var text:='Ring bell • Descend' if bell.side==0 else 'Ring bell • Return to surface'
		if bell.side==1 and not q.is_empty() and q.kind!='toll' and q.stage==3:
			var who:='Kit' if q.kind=='witness' else 'Giles'
			text='Bring '+who+' home' if Family.arrived(q) else 'Leave alone • '+who+' will wait'
		if use: cross(live,bell)
		return bind+'   '+text
	for id in caves:
		var q:Dictionary=live.writs.active(live).get(id,{})
		if q.is_empty() or not below(live,q): continue
		if q.kind=='witness': return prison(live,q,p,use,bind)
		var rescue:bool=q.kind=='collier'
		if q.stage==1:
			for i in (1 if rescue else 2):
				var at:=stop(q,i)
				if not near(live,p,at): continue
				if live.world._inventory.is_creative(): return 'Switch to Survival for fieldwork'
				var text:String='Take lifting jack' if rescue else ['Bind amber • Silence fractures going in','Bind blue • Silence fractures going out'][i]
				if use and record(live,q,S.pos(q.trail.back()),0 if rescue else i+1):
					live.Audio.emit(live.field,'workshop.chest_open' if rescue else 'magic.grove',at,.35)
					live.say('Jack secured • Find Giles' if rescue else ['The stone sleeps until you take the die.','The twin flames will guard your return.'][i])
					sync(live,q,p)
				return bind+'   '+text
		if near(live,p,S.pos(q.trail.back())):
			if q.stage==1: return 'Find the lifting jack first' if rescue else 'Bind one of the flames first'
			if q.stage!=2: continue
			if live.world._inventory.is_creative(): return 'Switch to Survival for fieldwork'
			if use and record(live,q,S.pos(q.route[1])):
				if rescue: live.Audio.emit(live.field,'workshop.planks',S.pos(q.trail.back()),.45)
				else: live.Audio.pickup(live)
				live.say('Giles: Lead me to the bell. Stay close!' if rescue else 'Die lifted • Follow blue arrows. Fall and it returns here.')
				sync(live,q,p)
			return bind+('   Jack up beams • Free Giles' if rescue else '   Lift the counterfeit die')
	return ''
