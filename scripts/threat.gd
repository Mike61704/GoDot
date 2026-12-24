extends RefCounted
# Lock difficulty on spawn. Levelling mid-fight never restores a target's HP.
const BASE={'slime':14,'goblin':16,'skeleton':22,'zombie':26,'bandit':27,'ghost':24,
	'giant_spider':30,'orc':38,'witch':29,'sorcerer':32,'necromancer':36,
	'silex_mite':21,'chimejaw':43,
	'dark_knight':49,'troll':68,'dragon':86}
# Field-only monsters share rank and player scaling, but no roaming rolls.
const CONTRACT_HP={'wicker_wisp':35,'bell_revenant':88}
const PREFIX=['','Veteran ','Elite ','Dread ','Ancient ']

# Telegraph style, maximum initiation distance, warning (seconds).
const SPECIAL := {
	'wicker_wisp':['briar',12.0,1.12], 'bell_revenant':['knell',3.5,1.32],
	"chimejaw": ["smash",2.7,.95],
	"troll": ["smash",3.1,1.05], "orc": ["cleave",2.45,.9],
	"dark_knight": ["sunder",3.65,.86], "dragon": ["breath",5.6,1.12],
}
const HEAVY := ["bell_revenant", "orc", "dark_knight", "troll", "dragon", "chimejaw"]
# Pursuit in blocks/s, recovery after contact in seconds. A spider can
# catch a walking player, but even an Ancient spider loses to a sprint.
const PACE := {
	'wicker_wisp':Vector2(3.65,2.22), 'bell_revenant':Vector2(2.85,1.92),
	"silex_mite": Vector2(4.65,1.15), "chimejaw": Vector2(2.35,2.15),
	"slime": Vector2(1.65,1.8), "zombie": Vector2(1.95,1.7),
	"skeleton": Vector2(2.7,1.5), "bandit": Vector2(4.35,1.38),
	"goblin": Vector2(3.85,1.28), "giant_spider": Vector2(5.35,1.42),
	"ghost": Vector2(4.2,1.56), "orc": Vector2(2.6,1.85),
	"dark_knight": Vector2(3.1,1.75), "troll": Vector2(2.1,2.1),
	"dragon": Vector2(3.65,2.05),
}

static func setup(a:Dictionary,level:int,world_seed:int,minimum:int,strength:=0):
	if a.group not in ['enemy','boss']: return
	var distance:=Vector2(a.home.x,a.home.z).distance_to(Vector2(128,128))
	var rank:=1+floori(distance/450)
	if distance>220 and hash([world_seed,a.key])%4==0: rank+=1
	# The marked tier is the encounter rank, even far from spawn.
	if a.key.begins_with('vault/'): rank=minimum
	a.rank=clampi(maxi(rank,minimum),1,5)
	var boss:bool=a.group=='boss'
	var base:int=BASE.get(a.kind,CONTRACT_HP.get(a.kind,25))
	# Towering or shield-bearing variants are sturdier even in the same region.
	if a.kind in ['orc','troll','dark_knight','bandit','skeleton','zombie']:
		var foes=preload('res://scripts/monsters.gd')
		var relative:float=a.base_scale.y/float(foes.SCALES.get(a.kind,1.0))
		if relative>1.02: base+=roundi(base*.15)
		if a.node.profile.shield: base+=4
	# Add, don't multiply, player growth. Late ranks increase pressure
	# more than endurance; keep the starter and Veteran HP curve intact.
	var steps:int = a.rank - 1
	var growth := clampi(level-1,0,12) + clampi(floori(strength/3.0),0,6)
	var factor := 1.0 + .32 * mini(steps,1) + .18 * maxi(steps-1,0)
	a.max_hp = roundi((base + (80 if boss else 0)) * factor) + growth * (24 if boss else (7 if a.kind in HEAVY else 3))
	var pace:Vector2 = PACE.get(a.kind,Vector2(2.25,1.6))
	a.special = SPECIAL.get(a.kind,[])
	if boss and a.kind in ["witch","sorcerer","necromancer"]:
		a.special = ["reprisal",2.7,1.12]
	a.flank = 1 if a.key.hash()%2 else -1
	a.heavy = boss or a.kind in HEAVY
	a.pursuit = (pace.x + (.45 if boss else 0.0)) * (1 + .055 * steps)
	a.recovery = maxf(1.15, pace.y - .065 * steps - (.12 if boss else 0.0))
	a.hp=a.max_hp
	a.title=('Warden '+str(a.rank)+' ' if boss else PREFIX[a.rank-1])+a.kind.capitalize()
	a.sound='necromancer' if a.kind in ['witch','sorcerer'] else a.kind
	if a.kind=='silex_mite': a.sound='giant_spider'
	if a.kind=='chimejaw': a.sound='troll'
	if a.kind in CONTRACT_HP:
		# Share the timed warning bar, but the contract already owns the rally.
		a.drilled=true
		a.advance_at=0.0
		a.sound='ghost' if a.kind=='wicker_wisp' else 'dark_knight'
	a.power=(4 if boss else (3 if base>=38 else 2))+floori(a.rank*.6)+mini(3,floori(growth/5.0))
	if a.kind=='bell_revenant': a.power+=2

const Ground = preload("res://scripts/spawn_ground.gd")

static func patrols(live,p:Vector3):
	var center:=Vector2i(floori(p.x/64),floori(p.z/64))
	for dz in range(-1,2):
		for dx in range(-1,2):
			var cell:=center+Vector2i(dx,dz)
			var roll:=WorldGen._hash2(live.gen._seed+311,cell.x,cell.y)
			if roll%3==0: continue
			var x:=cell.x*64+12+roll%36
			var z:=cell.y*64+12+(roll>>9)%36
			var region:=Vector2i(x>>8,z>>8)
			if not live.world.regions.has(region): continue
			var site:Dictionary=live.sites.get(region,{})
			if not site.is_empty() and Vector2(x&255,z&255).distance_to(Vector2(site.center.x,site.center.z))<83: continue
			if Vector2(x,z).distance_to(Vector2(128,128))<90: continue
			for i in 2:
				var key:='patrol/'+str(cell)+'/'+str(i)
				if live.actors.has(key): continue
				var xx:=x+i*2
				var y:int=live.ground(xx,z)
				var dest:int=live.ground(xx,z+10)
				var start:=Vector3(xx+.5,y,z+.5)
				if y<0 or abs(dest-y)>3 or start.distance_to(p)<19 or start.distance_to(p)>63: continue
				var end:=Vector3(xx+.5,dest,z+10.5)
				if not Ground.allowed(live,start) or not Ground.allowed(live,end): continue
				live.add_actor(key,'enemy','bandit',start)
				if live.actors.has(key): live.actors[key].patrol=end
