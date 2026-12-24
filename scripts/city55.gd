extends RefCounted
## Ground is y=0 in site space. Homes already accounts for the block underfoot.
const B = Blocks.Id
const Shire = preload('res://scripts/shire_city.gd')
const Keep = preload("res://scripts/royal_keep.gd")
const Royal = preload("res://scripts/royal_fittings.gd")
const Kit = preload("res://scripts/house_kit.gd")
const Grade = preload("res://scripts/town_grade.gd")
const Streets = preload("res://scripts/settlement_variety.gd")
const EXITS = [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]

static func build(site,layout:Dictionary) -> void:
	for x in range(-50,51):
		for z in range(-50,51):
			var road := absi(z)<=1 or absi(x)<=2 or absi(x) in [30,31,32] or absi(z)>=49
			var paving := B.COBBLESTONE if absi(x)<=27 and z>=3 and z<=47 else B.GRASS
			site.level(x,z,B.GRAVEL if road else paving)
	var shire := Shire.new(layout.district_seed) if layout.has('district_seed') else null
	if shire: shire.build(site)
	else: _districts(site,layout.variety)
	_grade(site)
	_curtain(site,layout.variety,shire)
	_hall(site,layout.variety,shire)
	if shire: shire.keep.build(site)
	site.put(0,-4,0,B.SMOOTH_STONE)

# Feather the rim into existing soil. Roads grade to the actual outer landing,
# with a flat run at either end. Sample before modifying the shoulders.
static func _grade(site) -> void:
	var origin:int = site.center.x+256*site.center.z
	var level:int = site.center.y
	for d in EXITS:
		var step:int = d.x+256*d.y
		var side:int = d.y-256*d.x
		var delta := clampi(Grade.ground(site,origin+61*step)-level,-9,9)
		for i in range(51,61):
			for lane in range(1-i,i+1):
				var j:int = origin+i*step+lane*side
				var old := Grade.ground(site,j)
				var h := level+roundi((old-level)*(i-50)*.1)
				if absi(lane)<=2:
					h = level+roundi(delta*((i-51)/9.0))
					# Support causeways across water too; do not touch the shore outside.
					for y in range(h+1,site.hm[j]+2): site.blocks[(j<<8)+y] = B.AIR
					for y in range(mini(old,h-2),h): site.blocks[(j<<8)+y] = B.COBBLESTONE
					site.blocks[(j<<8)+h] = B.GRAVEL if absi(lane)<2 else B.COBBLESTONE
					site.hm[j] = h
				elif h!=old: Grade.shape(site,j,h,B.GRASS)

static func _stairs(v,world) -> void:
	var center := Vector3i(v.position.floor())-Vector3i.UP
	for d in EXITS:
		for lane in [-1,0,1]:
			var last := center.y
			for i in range(51,61):
				var p:Vector2i = d*i+Vector2i(d.y,-d.x)*lane
				var x := center.x+p.x
				var z := center.z+p.y
				var h := -1
				for y in [last,last+1,last-1]:
					if world.get_block_world(x,y,z)==B.GRAVEL and world.get_block_world(x,y+1,z)==B.AIR:
						h = y
						break
				if h<0: break
				if h==last: continue
				var low:Vector2i = p-d if h>last else p
				var up:Vector2i = d if h>last else -d
				var stair = v.prop(802,Vector3(low.x,mini(h,last)-center.y,low.y),atan2(-up.x,-up.y))
				for j in 4:
					var rise := .25*(j+1)
					v.collider(stair,Vector3(0,rise*.5,.375-j*.25),Vector3(1,rise,.25))
				last = h

static func _hall(site,roll:int,shire:Shire) -> void:
	var tile:int = [B.OAK_SHINGLES,B.BRICK][(roll>>4)&1]
	for x in range(-21,22):
		var a := absi(x)
		var wing := a>10
		var width := 19
		var front := 24 if wing else 18
		var back := 36 if wing else 42
		var height := 6 if wing else 12
		if wing and shire:
			var bay:Dictionary = shire.keep.wings[signi(x)]
			width = bay.width
			front = bay.front
			back = bay.back
			height = bay.height
		if a>width: continue
		for z in range(front,back+1):
			var end := z in [front,back]
			var rib := z in [20,25,30,35,40]
			var floor_id := B.PLANKS if wing else (B.SMOOTH_STONE if a in [3,7] or rib else B.ASHLAR)
			site.put(x,0,z,floor_id)
			if a in [10,width] or end:
				for y in range(1,height+1):
					if z==18 and a<=2 and y<=6-int(a==2): continue
					if a==10 and z in [29,30,31] and y<=4: continue
					var glass := a in [10,width] and z in [22,27,33,38]
					if end: glass = a in [5,6,8,13,16] or (a<=1 and y>=8)
					var trim := y in [1,6,height] or (end and a in [10,width])
					site.put(x,y,z,B.GLASS if glass and not trim else (B.ASHLAR if trim else B.STONE_BRICKS))
			var pitch := mini(6,mini(z-front,back-z)) if wing else 10-a
			var peak := height+1+pitch
			if (wing and a==width) or (not wing and end):
				for y in range(height+1,peak):
					var beam := a%3==0 or y==peak-1 or y==height+4
					site.put(x,y,z,B.HEWN_OAK if beam else B.TIMBER_FRAME)
			site.put(x,peak,z,tile)
			if rib and not wing and a<10:
				site.put(x,11,z,B.HEWN_OAK)
				site.put(x,peak-1,z,B.HEWN_OAK)
				if a==6:
					for y in range(4 if z==30 else 1,11): site.put(x,y,z,B.ASHLAR if y in [1,9,10] else B.STONE_BRICKS)
				elif a in [4,5,7,8]: site.put(x,8+absi(a-6),z,B.ASHLAR)
			if a<=3 and z>=39 and z<42: site.put(x,1,z,B.HEWN_OAK)

static func stations(layout:Dictionary) -> Dictionary:
	var side := _guild_side(layout.variety)
	var posts := {
		"archer":[Vector3(-24,18,6),Vector3(24,18,6),Vector3(-24,18,44),Vector3(24,18,44)],
		"king":[Vector3(0,1,39)],
		"knight":[Vector3(-4,0,38),Vector3(4,0,38),Vector3(-4,0,16),Vector3(4,0,16)],
		"guard":[Vector3(-2,0,5),Vector3(2,0,5),Vector3(-31,0,0),Vector3(31,0,0)],
		"smith":[Vector3(-15,0,9.1)],"squire":[Vector3(14,0,12),Vector3(-12,0,12)],
		"servant":[Vector3(8,0,28),Vector3(-8,0,28)],"bard":[Vector3(-4,0,21)],
		"merchant":[Vector3(-4,0,-7),Vector3(4,0,-7),Vector3(-4,0,-19),Vector3(4,0,-19)],
		"farmer":[Vector3(-side*25,0,-25),Vector3(side*25,0,-13)],
		"villager":[Vector3(10*side,0,-16),Vector3(-10*side,0,-13),Vector3(34,0,25),
			Vector3(-34,0,25),Vector3(20,0,-37),Vector3(-20,0,-37)]
	}
	if layout.has('district_seed'): Shire.new(layout.district_seed).staff(posts)
	return posts

static func dress(v,world,layout:Dictionary) -> void:
	if v.has_meta("city55"): return
	v.set_meta("city55",true)
	_stairs(v,world)
	var shire := Shire.new(layout.district_seed) if layout.has('district_seed') else null
	_fort(v,layout.variety,shire)
	if shire: shire.keep.dress(v)
	_market(v,layout.variety,shire)
	# Move the complete throne group, including its collision and lights.
	var first:int = v.get_child_count()
	Royal._throne(v)
	for i in range(first,v.get_child_count()): v.get_child(i).position += Vector3(-19,0,8)
	Keep._flight(v,Vector3(0,0,38),1,7,1)
	for z in [3,18]:
		v.prop(856,Vector3(0,0,z-.4),PI).scale = Vector3(6.5,6.4,2)
		var crest := Vector3(0,7.55,.3) if shire and z==3 else Vector3(0,6.3,z-.67)
		v.prop(609,crest,PI).scale = Vector3.ONE*2.3
		for s in [-1,1]:
			v.prop(526,Vector3(s*4,2,z-.64),PI).scale = Vector3(2,3,1)
			v.prop(524,Vector3(s*3,2,z-.95),PI)
			v.lamp(Vector3(s*3,2.5,z-1),3,6)
	for z in [20,25,30,35,40]:
		v.prop(735,Vector3(0,6.25,z)).scale = Vector3.ONE*2
		v.lamp(Vector3(0,7.5,z),6,12)
		for s in [-1,1]:
			v.prop(526,Vector3(6*s,4,z-.6),PI).scale = Vector3(1.8,2.8,1)
			v.prop(524,Vector3(5.4*s,3.6 if z==30 else 2.6,z),-s*PI/2)
			v.lamp(Vector3(5*s,3,z),3,6)
	for z in range(20,38,3): v.prop(527,Vector3(0,.01,z),PI/2).scale = Vector3(1.5,1,2)
	for s in [-1,1]:
		for z in [23,25,27,33,35]:
			v.prop(934,Vector3(3*s,0,z),PI/2,true)
			v.prop(519,Vector3(4*s,0,z),PI/2,true)

static func _curtain(site,roll:int,shire:Shire) -> void:
	for side in [-1,1]:
		for z in [3,47]:
			var run := 1 if z==3 else -1
			_tower(site,24*side,z+3*run,run)
			if not shire and (z==47)==bool(roll&8):
				for x in [21,27]:
					for dz in [0,6]:
						for h in [20,21,22]: site.put(x*side,h,z+dz*run,B.HEWN_OAK)
			for x in range(0 if side<0 else 1,21):
				var gate:bool = z==3 and x<=2
				var height := 10 if z==3 and x<=5 else 8
				for y in range(7 if gate else 1,height+1):
					if y==height and x%2: continue
					site.put(side*x,y,z,B.ASHLAR if y in [1,6,height] or x%6==0 else B.STONE_BRICKS)
				for lane in [1,2]: site.put(side*x,6,z+run*lane,B.ASHLAR)
			# Bridge between the side walk and the middle return of each stair.
			for x in range(24,27): site.put(side*x,6,z+7*run,B.ASHLAR)
		for z in range(10,41):
			for y in range(1,9):
				if y==8 and z%2: continue
				site.put(side*27,y,z,B.ASHLAR if y in [1,6,8] or z%6==0 else B.STONE_BRICKS)
			for x in [25,26]: site.put(x*side,6,z,B.ASHLAR)
		for z in [12,38]:
			for x in range(8,25): site.put(side*x,0,z,B.GRAVEL)
		for z in range(10,41): site.put(24*side,0,z,B.GRAVEL)
		Streets.pavilion(site,Vector2i(14*side,9),5,3,B.OAK_SHINGLES)

# Three stacked switchbacks. The central spine serves both ground entrances
# and the curtain; leave the entire returning half open above the head turn.
static func _tower(site,cx:int,cz:int,run:int) -> void:
	for dx in range(-3,4):
		for dz in range(-3,4):
			var x := cx+dx
			var z := cz+dz*run
			if absi(dx)==3 or absi(dz)==3:
				var door := (dx==-3*signi(cx) and dz==-2) or (dz==3 and dx==0)
				for y in range(1,21):
					if door and y in [1,2,3,7,8,9]: continue
					if y==20 and (dx+dz)%2: continue
					if (dx==0 or dz==0) and y%6 in [3,4]: continue
					var trim := y%6==0 or y in [1,19,20] or absi(dx)==absi(dz)
					site.put(x,y,z,B.ASHLAR if trim else B.STONE_BRICKS)
			else:
				for base in [0,6,12]:
					if absi(dz)<2 and dx!=0:
						var step:int = base+(dz+1 if dx<0 else 4-dz)
						if step>0: site.put(x,step,z,B.STONE_BRICKS)
					if dz==2: site.put(x,base+3,z,B.ASHLAR)
					if dz==-2 or dx==0 or (base==12 and dx<0): site.put(x,base+6,z,B.ASHLAR)

static func _fort(v,roll:int,shire:Shire) -> void:
	for s in [-1,1]:
		for z in [6,44]:
			var x:int = 24*s
			var run := 1 if z==6 else -1
			for i in 6:
				var dir := 1 if i%2==0 else -1
				Keep._flight(v,Vector3(x-1.5*dir,3*i,z),dir*run,2,3)
			for y in [4,10,16]:
				v.prop(735,Vector3(x,y-.85,z))
				v.lamp(Vector3(x,y,z),3,6)
			for dx in [-1.8,1.8]:
				v.prop(526,Vector3(x+dx,10,z-3.6*run),PI if run>0 else 0).scale = Vector3(1.6,3,1)
			# A pair of high covered lookouts; the other pair are open battlements.
			if not shire and (z==44)==bool(roll&8):
				for dx in [-3,3]:
					for dz in [-3,3]:
						v.prop(526,Vector3(x+dx,18,z+dz-.6),PI)
				Kit.hip(v,Vector3(x,22,z),4,839)
				v.prop(892,Vector3(x,25.9,z))
		var bed := Vector3(16*s,0,34)
		v.prop(940 if s>0 else 516,bed,PI,true)
		v.prop(527,bed+Vector3(0,.01,-2.5)).scale = Vector3(2,1,1.5)
		v.prop(942,bed+Vector3(-s*2,0,0),PI,true)
		v.prop(948,Vector3(16*s,0,25),0,true)
		v.prop(520,Vector3(12*s,0,25),0,true)
		v.prop(518,Vector3(14*s,0,27),0,true)
		v.prop(517,Vector3(14*s,0,26),0,true)
		if not shire: v.prop(609,Vector3(16*s,2.7,35.4),PI)
		v.lamp(Vector3(15*s,3.5,30),5,10)
	v.prop(628,Vector3(-17,0,8),PI/2,true)
	# Homes.tick animates guild.brazier even without a standard guild street.
	v.lamp(Vector3(-16,1.4,8),4,6)
	v.guild.brazier = v.lamps.back()[0]
	v.guild.brazier.light_color = Color("ff893d")
	v.prop(506,Vector3(-15,0,10),0,true)
	v.prop(532,Vector3(-17,0,10),0,true)
	v.prop(622,Vector3(16,0,9),PI/2,true)
	v.prop(624,Vector3(12,0,8),0,true)
	for x in [11,12,13]: v.prop(522,Vector3(x,0,10),0,true)

static func _guild_side(roll:int) -> int:
	return 1 if roll&64 else -1

# A bell court, cloth hall and two irrigated fields displace different houses.
# Rear lanes turn out toward the edge; the central market stays cart-width.
static func _lots(roll:int) -> Array[Vector2i]:
	var lots:Array[Vector2i] = []
	var guild := _guild_side(roll)
	for side in [-1,1]:
		for z in [-43,-31,-19,-7,7,19,31,43]:
			var bend := posmod((roll>>6)+z*side,5)-2
			lots.append(Vector2i(side*(40+bend),z))
		for z in [-43,-31,-19,-7]:
			if z<=-31: lots.append(Vector2i(6*side,z))
			if z!=-19: lots.append(Vector2i(15*side,z))
			if z!=(-19 if side==guild else -31): lots.append(Vector2i(25*side,z))
	return lots

static func _districts(site,roll:int) -> void:
	for z in range(-48,49):
		var cross := absi(z)%12 in [0,1,11]
		for x in range(-46,47):
			if z>1 and absi(x)<31: continue
			if (cross and absi(x)>2) or (z<0 and absi(x) in [10,20]) or absi(x)==34: site.put(x,0,z,B.GRAVEL)
			elif absi(x)<=10 and absi(x)>2 and z in range(-24,-1): site.put(x,0,z,B.COBBLESTONE)
	for p in _lots(roll):
		site.house(p.x,p.y,0,false,true)
		var front := -signi(p.y)
		# The raised sill needs extra headroom for the controller stepping out.
		site.put(p.x,3,p.y+3*front,B.AIR)
		for i in [4,5,6]: site.put(p.x,0,p.y+i*front,B.GRAVEL)
		for dx in [-3,-2,2,3]:
			var bloom:int = [B.FLOWER_YELLOW,B.FLOWER_RED,B.FLOWER_BLUE][posmod(roll+dx+p.y,3)]
			site.put(p.x+dx,1,p.y+4*front,bloom)
	var guild := _guild_side(roll)
	Streets.belfry(site,Vector2i(15*guild,-19))
	Streets.pavilion(site,Vector2i(-15*guild,-19),3,3,B.BRICK)
	for p in _fields(roll):
		for x in range(-3,4):
			for z in range(-3,4): site.put(p.x+x,0,p.y+z,B.WATER if x==0 else B.DIRT)

static func _fields(roll:int) -> Array:
	var side := _guild_side(roll)
	return [Vector2i(side*25,-19),Vector2i(-side*25,-31)]

static func _market(v,roll:int,shire:Shire) -> void:
	v.modern = true
	for p in ([] if shire else _lots(roll)):
		var c := Vector3(p.x,0,p.y)
		var variant := posmod(hash(Vector3i(p.x,roll,p.y)),4)
		v.add_cottage(c,variant)
		v.prop(872,c+Vector3(0,2,-3.36*signi(p.y)),0 if p.y<0 else PI)
		v.prop(521 if variant%2 else 522,c+Vector3(4*signi(p.x),0,1),.12,true)
	for s in [-1,1]:
		for z in [-7,-19]:
			var cloth:bool = (z==-7)==(s==_guild_side(roll))
			v.prop(611 if cloth else 610,Vector3(6.5*s,0,z),-s*PI/2,true)
			v.prop(613 if cloth else 612,Vector3(6*s,0,z-2.6),-s*PI/2,true)
			v.prop(521,Vector3(7*s,0,z+2.4),0,true)
		v.prop(620 if s==1 else 616,Vector3(7*s,0,-13),0,true)
		if not shire:
			v.prop(622,Vector3(s*47,0,20),0,true)
			v.prop(538,Vector3(s*35,0,-31),0,true)
		for z in ([-13,-2] if shire else [-37,-25,-13,-2]):
			v.prop(617,Vector3(3*s,0,z),-s*PI/2,true)
			v.lamp(Vector3(3*s,2.6,z),2,6)
	if shire:
		shire.dress(v,roll)
		return
	var guild := _guild_side(roll)
	v.prop(535,Vector3(-16*guild,0,-19),0,true)
	v.prop(534,Vector3(-14*guild,0,-19),0,true)
	v.prop(619,Vector3(15*guild,0,-19),0,true)
	for p in _fields(roll):
		for x in [-3,-2,-1,1,2,3]:
			for z in range(-3,4): v.prop(1055+posmod(roll+x,10),Vector3(p.x+x,0,p.y+z))
