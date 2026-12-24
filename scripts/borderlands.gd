extends RefCounted
const B=Blocks.Id
const Tower = preload("res://scripts/watchtower.gd")
const Crofts = preload('res://scripts/shire_crofts.gd')
const POSTS=[Vector2i(-31,-5),Vector2i(30,-5),Vector2i(-5,-54),Vector2i(-5,24)]
const HUTS=[Vector2i(-6,-5),Vector2i(6,-5),Vector2i(6,5)]

# Hook contract: site plan contains integer "variety" (seed + region hash),
# omitted on legacy saves. Call hamlet(self,plan), dress_hamlet(village,plan),
# town(self,plan) AFTER the mill, dress_town(village,plan) AFTER village.build(),
# ruin(self,plan) INSTEAD of the three surface houses. Leave crypt() unchanged.
static func hamlet(site,plan:Dictionary={}):
	for x in range(-11,12):
		for z in range(-10,11): site.level(x,z,B.GRAVEL if absi(z)<=1 or absi(x)<=1 else B.GRASS)
	if plan.has('district_seed'): return Crofts.hamlet(site,null,plan)
	if plan.has("variety"):
		if plan.get("expansion",false): return Expansion.hamlet(site,null,plan.variety,plan.get('charter',-1))
		Variety.hamlet(site,plan.variety)
		return
	for c in HUTS: hut(site,c)
	for x in range(-10,-2):
		for z in range(3,9): site.put(x,0,z,B.WATER if x==-6 else B.DIRT)

static func hut(site,c:Vector2i):
	for x in range(-3,4):
		for z in range(-3,4):
			var a:=c.x+x
			var b:=c.y+z
			if maxi(absi(x),absi(z))<=2:
				site.put(a,0,b,B.PLANKS)
				if absi(x)==2 or absi(z)==2:
					for y in range(1,6-absi(x)):
						if x==0 and z==-2*signi(c.y) and y<=2: continue
						var wood:=absi(x)==2 and absi(z)==2
						site.put(a,y,b,B.HEWN_OAK if wood else (B.GLASS if y==2 and z==0 else B.LOG_WALL))
			for y in range(maxi(3,5-absi(x)),7-absi(x)): site.put(a,y,b,B.THATCH)

const COTTAGES=[Vector2i(-31,6),Vector2i(-20,25),Vector2i(-11,25)]

static func furnish(village,lots):
	for c in lots:
		var p:=Vector3(c.x,0,c.y)
		var front:float=-signi(c.y)
		village.prop(516,p+Vector3(-.95,0,0),0.0 if front>0 else PI)
		village.prop(521,p+Vector3(1,0,-front))
		village.prop(1002+posmod(c.x,9),p+Vector3(1.5,0,3*front))
		village.prop(519,p+Vector3(-1.4,0,3*front))

const Expansion = preload("res://scripts/outlands55.gd")
const Variety = preload("res://scripts/settlement_variety.gd")

# LivingWorld strips variety if the saved region lacks the generation marker.
static func dress_hamlet(village,plan:Dictionary={}):
	if plan.has('district_seed'): return Crofts.hamlet(null,village,plan)
	if plan.has("variety"):
		if plan.get("expansion",false): return Expansion.hamlet(null,village,plan.variety,plan.get('charter',-1))
		furnish(village,Variety.crofts(plan.variety))
		Variety.dress_hamlet(village,plan.variety)
		return
	furnish(village,HUTS)
	for x in [-9,-8,-7,-5,-4]:
		for z in range(4,9): village.prop(1055+posmod(x,5),Vector3(x,0,z))

static func town(site,plan:Dictionary):
	if plan.has("variety") and not plan.get("prototype",false):
		if plan.get("expansion",false): return Expansion.town(site,null,plan)
		Variety.town(site,plan)

static func dress_town(village,plan:Dictionary):
	if plan.has('charter') and plan.keep:
		preload('res://scripts/charter_keep.gd').dress(village,plan.charter,plan.get('prototype',false),plan)
	if plan.has("variety") and not plan.get("prototype",false):
		if plan.get("expansion",false): return Expansion.town(null,village,plan)
		Variety.dress_town(village,plan)

static func ruin(site,plan:Dictionary):
	if plan.get("expansion",false): return Expansion.ruin(site,plan.variety)
	Variety.ruin(site,plan.variety)

static func outskirts(site,plan:Dictionary={}):
	for x in range(-36,-25):
		for z in range(-14,14): site.level(x,z,B.GRAVEL if absi(z)<=1 else B.GRASS)
	for x in range(-25,3):
		for z in range(18,29): site.level(x,z,B.GRAVEL if absi(x)<=1 or absi(z-19)<=1 else B.GRASS)
	for x in range(-10,3):
		for z in range(-59,-51): site.level(x,z,B.GRAVEL if absi(x)<=1 else B.GRASS)
	for x in range(26,36):
		for z in range(-12,-1): site.level(x,z,B.GRASS)
	if plan.has('district_seed'): Crofts.fringe(site,null,plan)
	else: _old_outskirts(site)
	for c in POSTS: Tower.build(site,c)

static func _old_outskirts(site):
	for c in COTTAGES:
		hut(site,c)
		# Mixed flower borders flank the path from each cottage to the road.
		for side in [-1,1]:
			for i in 4:
				var x:int=c.x+side*(1+i)
				var z:int=c.y-4
				site.put(x,1,z,[B.FLOWER_YELLOW,B.FLOWER_ORANGE,B.FLOWER_RED,B.FLOWER_YELLOW][i])

static func dress_towers(village) -> void:
	if village.has_meta("watchtowers"): return
	var world = village.get_parent().world
	var base := Vector3i(village.global_position.floor())
	for c in POSTS:
		# Both generations have a plank marker. Only the new stone ring
		# extends to radius three; never place ramps inside old oak stairs.
		var x:int = base.x+c.x
		var z:int = base.z+c.y
		if world.get_block_world(x-1,base.y,z+1)==B.HEWN_OAK: continue
		for offset in [Vector2i(3,0),Vector2i(0,3),Vector2i(0,-3)]:
			if world.get_block_world(x+offset.x,base.y+5,z+offset.y)==B.ASHLAR:
				Tower.dress(village,c)
				break
	village.set_meta("watchtowers",true)
