extends RefCounted
## Deep trials use one clock for the body and floor. Never hide a new seal
## under a swing, a projectile windup or a successful player's opening.
const Tactics=preload('res://scripts/enemy_tactics.gd')
const Audio=preload('res://scripts/play_audio.gd')
const ADVICE={
	'briar':'Briars  •  Leave ring', 'knell':'Knell  •  Back out',
	'lance':'Thrust  •  Sidestep', 'cleave':'Sweep  •  Back away',
	'brand':'Brand  •  Leave ring', 'reprisal':'Frost  •  Jump out',
	'hollow':'Hollow  •  Close in', 'smash':'Slam  •  Step aside',
	'sunder':'Split  •  Sidestep', 'snap':'Bite  •  Step back'
}

const PHASE=['','I','II','III']

static func setup(a:Dictionary):
	if a.key.begins_with('vault/') and a.group=='boss' and a.rank>=3:
		a.order_phase=1
		a.beat=0

static func drill(sim,key:String,tier:int):
	if tier<3 or not sim.actors.has(key): return
	var a:Dictionary=sim.actors[key]
	if a.has('drilled'): return
	a.drilled=true
	match a.kind:
		'skeleton': a.special=['sunder',3.8,.95]
		'zombie': a.special=['cleave',2.45,.96]
		'ghost': a.special=['reprisal',2.65,1.1]
		'silex_mite': a.special=['snap',1.85,.72]
	if tier>=4:
		a.power+=1
		a.pursuit*=1.09

# The first visible pack pauses and turns before the charge. Offset the
# followers, without repeating the call as each member acquires a target.
static func rally(sim,a:Dictionary,player:Vector3)->bool:
	if not a.has('advance_at'):
		var from:Vector3=a.node.position
		if not sim.unobstructed(from+Vector3.UP,player+Vector3.UP): return false
		var dir:=player-from
		a.node.rotation.y=atan2(dir.x,dir.z)
		a.advance_at=maxf(sim.clock+.85,sim.next_advance)
		sim.next_advance=minf(sim.clock+2.4,a.advance_at+.42)
		if sim.clock>=sim.next_watch:
			sim.next_watch=sim.clock+4
			sim.watch_leader=a.kind.capitalize()
			sim.say('Watch the dark • '+a.title+' ahead')
			Audio.emit(sim.field,'combat.warning',from+Vector3.UP,.45)
		elif sim.next_watch-sim.clock>3.7 and sim.message.begins_with('Watch the dark'):
			# Two doorways may open onto the same room. Amend the original
			# caption in place without replaying the cue or extending the timer.
			var second:String=a.kind.capitalize()
			var pair:String=second+' ×2' if second==sim.watch_leader else sim.watch_leader+' + '+second
			sim.message='Watch the dark • '+(pair if sim.watch_leader!='' else 'Several foes closing')
			sim.watch_leader=''
	return sim.clock<a.advance_at

static func _move(a:Dictionary,distance:float)->String:
	# In the first exchange the staff doubles as a spear. A long-range
	# caster may still cast normally, including interruption and cover.
	if a.beat%2==1:
		match a.kind:
			'dark_knight': return 'cleave' if distance<=2.55 else 'lance'
			'sorcerer': return 'reprisal' if distance<=2.75 else 'lance'
			'witch': return 'hollow' if distance>=2 else 'reprisal'
			'necromancer': return 'lance' if distance>2.25 else 'cleave'
	if a.order_phase==3: return 'reprisal' if distance<2.75 else 'brand'
	if a.order_phase==2: return 'brand'
	return 'lance'

static func _release(sim,a:Dictionary,feet:Vector3):
	var tell=a.tell
	tell.released=true
	var magic:bool=tell.style in ['brand','reprisal','hollow']
	var damage:int=a.power+2+(a.rank-3)*2+(a.order_phase-1)
	var missed:=not Tactics.impact(sim,a,feet,damage,magic)
	var pause:float=.76-.08*(a.rank-3)
	if missed:
		pause=Tactics.OPEN_TIME
		Tactics.opening(sim,a)
	else:
		# Keep the transition chime distinct from ordinary frost attacks.
		var fallback:String='magic.cast_start' if tell.style=='reprisal' else tell.impact()
		var at:Vector3=tell.to_global(tell.center) if tell.style=='brand' else tell.global_position
		Tactics.Recorded.effect(sim,tell.style,'warden',at,fallback,.25)
	a.attack=sim.clock+pause

static func tick(sim,a:Dictionary,feet:Vector3,opponent:Vector3,active:bool,dt:float)->bool:
	var from:Vector3=a.node.position
	if not active or sim.world._inventory.is_creative():
		Tactics.cancel(a)
		a.erase('open_until')
		a.erase('range_at')
		return false
	if a.has('tell'):
		sim.focused_enemy=a
		sim.focus_until=sim.clock+1.5
		if not a.tell.released and sim.clock>=a.special_start+a.tell.delay:
			_release(sim,a,feet)
		if a.tell.released:
			if sim.clock>=a.attack: Tactics.cancel(a)
			elif not a.tell.exposed and a.tell.style=='lance' and a.attack-sim.clock<.36:
				# Plant through impact. On contact follow the locked lane,
				# checking each step rather than teleporting through a pillar.
				var step:Vector3=a.tell.global_basis.z
				var left:float=step.dot(feet-from)-2.25
				if left>.05:
					a.goal=from+step
					sim.walk(a,dt,minf(a.pursuit,left/maxf(.001,dt)))
		return true
	# A spell already in flight gets its own recovery. No cancelling a
	# player's interrupt to force a phase threshold on the same frame.
	if a.has('aim') or sim.spells.charges.has(a.key): return false
	if sim.clock<a.attack: return true
	var player_visible:bool=from.distance_to(feet)<14 and absf(from.y-feet.y)<3 and Tactics.clear(sim,from,feet)
	var target:Vector3=opponent
	var phase:int=a.order_phase
	# Never spend a transition on a pet behind cover. Allow enough time
	# for the final oath to resolve even against a fast royal blade.
	if player_visible:
		if phase==1 and a.hp*5<=a.max_hp*3: phase=2
		elif phase==2 and a.rank==5 and a.hp*5<=a.max_hp*2: phase=3
	var change:bool=phase!=a.order_phase
	# A spellcaster opens at range with an interruptible bolt. Remaining
	# behind a spirit invites a locked brand between volleys, not during one.
	var ranged:=false
	if player_visible and a.kind!='dark_knight' and from.distance_to(feet)>4.65:
		if not a.has('range_at'): a.range_at=sim.clock+2.1
		ranged=sim.clock>=a.range_at and from.distance_to(feet)<11.5
	else: a.erase('range_at')
	# A defender can turn the blade away. It cannot divert the brand.
	if player_visible and (change or ranged or a.beat%2==0): target=feet
	var dir:=target-from
	var height:=dir.y
	dir.y=0
	var distance:=dir.length()
	if absf(height)>.65 or not Tactics.clear(sim,from,target): return false
	if distance>4.65 and not ranged and not (change and distance<10):
		if a.kind!='dark_knight': return false
		a.goal=target
		sim.walk(a,dt,a.pursuit)
		return true
	var style:='brand' if ranged else _move(a,distance)
	if change:
		a.order_phase=phase
		a.beat=0
		style='brand' if phase==2 or distance>5.7 else 'hollow'
		sim.speech.phase(sim,a)
	if style=='brand': a.range_at=sim.clock+5.2
	var delay:float=1.14-.09*(a.rank-3)-.055*(phase-1)
	if style in ['brand','hollow']: delay+=.23
	if change: delay+=.25
	a.beat+=1
	sim.focused_enemy=a
	sim.focus_until=sim.clock+delay+1.5
	Tactics.begin(sim,a,dir,style,delay,'magic.frost' if change else 'combat.warning')
	if style=='brand': a.tell.center=Vector3.BACK*distance
	return true
