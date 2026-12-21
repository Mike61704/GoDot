extends RefCounted
# Lock difficulty on spawn. Levelling mid-fight never restores a target's HP.
const BASE={'slime':14,'goblin':16,'skeleton':22,'zombie':26,'bandit':27,'ghost':24,
	'giant_spider':30,'orc':38,'witch':29,'sorcerer':32,'necromancer':36,
	'dark_knight':49,'troll':68,'dragon':86}
const PREFIX=['','Veteran ','Elite ','Dread ','Ancient ']

static func setup(a:Dictionary,level:int,world_seed:int,minimum:int):
	if a.group not in ['enemy','boss']: return
	var distance:=Vector2(a.home.x,a.home.z).distance_to(Vector2(128,128))
	var rank:=1+floori(distance/450)
	if distance>220 and hash([world_seed,a.key])%4==0: rank+=1
	a.rank=clampi(maxi(rank,minimum),1,5)
	var boss:bool=a.group=='boss'
	var base:int=BASE.get(a.kind,25)
	# Towering or shield-bearing variants are sturdier even in the same region.
	if a.kind in ['orc','troll','dark_knight','bandit','skeleton','zombie']:
		var foes=preload('res://scripts/monsters.gd')
		var relative:float=a.base_scale.y/float(foes.SCALES.get(a.kind,1.0))
		if relative>1.02: base+=roundi(base*.15)
		if a.node.profile.shield: base+=4
	var bonus:=clampi(level-1,0,15)
	a.max_hp=roundi((base+(80 if boss else 0))*(1+.32*(a.rank-1)))+bonus*(3 if boss else 1)
	a.hp=a.max_hp
	a.title=('Warden '+str(a.rank)+' ' if boss else PREFIX[a.rank-1])+a.kind.capitalize()
	a.sound='necromancer' if a.kind in ['witch','sorcerer'] else a.kind
	a.power=(4 if boss else (3 if base>=38 else 2))+floori(a.rank*.6)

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
				if not live.clear_body(start,.3): continue
				live.add_actor(key,'enemy','bandit',start)
				if live.actors.has(key): live.actors[key].patrol=Vector3(xx+.5,dest,z+10.5)