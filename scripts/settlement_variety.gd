extends RefCounted

const B = Blocks.Id
# Each croft leaves the grower's path at x=-3, the miller's approach
# to (6,2) and the full east-west patrol lane open.
const CROFTS = [
	[Vector2i(-7,-6),Vector2i(6,-5),Vector2i(7,7)],
	[Vector2i(-6,-6),Vector2i(6,6)],
	[Vector2i(-7,-5),Vector2i(7,-7)],
]
const YARDS = [Vector2i(-7,6),Vector2i(6,-6),Vector2i(6,6)]
const WALLS = [B.LOG_WALL,B.LIMEWASH,B.TIMBER_FRAME]
const ROOFS = [B.THATCH,B.OAK_SHINGLES,B.BRICK]

# Use the same lot offsets for terrain and streamed furniture.
static func crofts(roll:int) -> Array:
	var lots:Array = CROFTS[posmod(roll,3)].duplicate()
	if roll&16: lots[0] += Vector2i(-1,-1)
	if roll&64: lots[1] += Vector2i(1,0)
	return lots

static func hamlet(site, roll:int) -> void:
	var kind := posmod(roll,3)
	var lots := crofts(roll)
	for i in lots.size():
		var c:Vector2i = lots[i]
		var wide := 3 if kind==1 and i==0 else 2
		croft(site,c,wide,WALLS[posmod(i+(roll>>3),3)],i==kind,kind==2 and i==0,i==0)
	var yard:Vector2i = YARDS[kind]
	if kind!=0:
		# Orchard and threshing green share a narrow irrigated kitchen garden.
		for x in [-10,-9,-8,-7,-6,-5]:
			for z in range(3,10): site.put(x,0,z,B.WATER if x==-7 else B.DIRT)
	for x in range(-3,4):
		for z in range(-3,4):
			var id := B.WATER if x==0 else B.DIRT
			if kind==1: id = B.GRAVEL if absi(x)<=1 or absi(z)<=1 else B.COBBLESTONE
			if kind==2: id = B.GRASS if absi(x)>0 else B.GRAVEL
			site.put(yard.x+x,0,yard.y+z,id)

static func croft(site,c:Vector2i,wide:int,wall:int,crossed:bool,hip:bool,chimney:bool,height:=3,road:=0,tile:=B.THATCH,offset:=-1):
	var front := -signi(c.y)
	for z in range(road-2*front,c.y+2*front,-front): site.put(c.x,0,z,B.GRAVEL)
	for x in range(-wide,wide+1):
		for z in range(-2,3):
			site.put(c.x+x,0,c.y+z,B.PLANKS)
			if absi(x)<wide and absi(z)<2: continue
			for y in range(1,height+1):
				if x==0 and z==2*front and y<=2: continue
				var id:int = wall
				if y==height or (absi(x)==wide and absi(z)==2): id = B.HEWN_OAK
				elif y==1: id = B.COBBLESTONE
				elif z==0 or (wide==3 and absi(x)==2): id = B.GLASS
				site.put(c.x+x,y,c.y+z,id)
	roof(site,c,wide,2,height,tile,crossed,hip)
	if chimney:
		for y in range(1,height+6): site.put(c.x+offset,y,c.y-2*front,B.BRICK)

# Ridged, cross-gabled or hipped roofs. Fill both ends right up to the
# pitch, including the corner beneath each overhanging course.
static func roof(site,c:Vector2i,w:int,d:int,h:int,tile:int,crossed:bool,hip:bool):
	for x in range(-w-1,w+2):
		for z in range(-d-1,d+2):
			var dx := w+1-absi(x)
			var dz := d+1-absi(z)
			var rise := dz if crossed else dx
			if hip: rise = mini(dx,dz)
			var top := h+1+rise
			if mini(dx,dz)==1:
				for y in range(h+1,top):
					var beam := (z==0 if crossed else x==0)
					site.put(c.x+x,y,c.y+z,B.HEWN_OAK if beam else B.TIMBER_FRAME)
			site.put(c.x+x,top-1,c.y+z,tile)
			site.put(c.x+x,top,c.y+z,tile)

static func dress_hamlet(village, roll:int) -> void:
	var kind := posmod(roll,3)
	var yard:Vector2i = YARDS[kind]
	for x in [-10,-9,-8,-6,-5,-4]:
		if kind!=0 and x==-4: continue
		for z in range(3,10):
			var crop := 1055+posmod((roll>>4)+x,10)
			village.prop(1075 if x==-9 and z==8 else crop,Vector3(x,0,z))
	if kind==1:
		village.prop(631,Vector3(yard.x,0,yard.y))
		village.prop(536,Vector3(4,0,-3))
		village.prop(539,Vector3(9,0,-4))
	elif kind==2:
		for x in [4,9]:
			for z in [5,9]: village.prop(1024+posmod(x+z+roll,2),Vector3(x,0,z))
		village.prop(616,Vector3(6,0,7))
		village.prop(538,Vector3(8,0,3),PI*.5)

# Preserve the five resident rooms, guild street, mill and NPC paths. Change
# their skyline, and run a second street to a different working quarter.
const HOMES = [Vector2i(-16,-7),Vector2i(-6,-7),Vector2i(6,-7),Vector2i(16,-7),Vector2i(-16,8)]
const WEST = [Vector2i(-23,8),Vector2i(-23,-6),Vector2i(-23,5)]
const NORTH = [Vector2i(-12,-15),Vector2i(14,-15),Vector2i(5,-15)]

static func town(site,plan:Dictionary) -> void:
	var roll:int = plan.variety
	var kind := posmod(roll,3)
	for i in HOMES.size():
		var c:Vector2i = HOMES[i]
		var style := posmod(i+kind+(roll>>5),3)
		resident(site,c,style,style,style)

	# The rear lane joins the central road, never crossing resident thresholds.
	var north:Vector2i = NORTH[kind]
	var west:Vector2i = WEST[kind]
	for x in range(mini(north.x,0),maxi(north.x,0)+1):
		for z in [-14,-13]: site.put(x,0,z,B.GRAVEL)
	for z in range(mini(west.y,0),maxi(west.y,0)+1): site.put(-22,0,z,B.GRAVEL)
	match kind:
		0: # Cloth exchange: deep arcade and an open wagon yard.
			pavilion(site,west,2,4,B.BRICK)
		1: # Stone guild: open belfry above a fountain court.
			belfry(site,west)
		2: # Brewers: rear drying shed, orchard on the west green.
			pavilion(site,north,4,2,B.OAK_SHINGLES)
	if plan.keep: return
	# The same routes through the commons stay three blocks wide.
	for x in range(3,20):
		for z in range(5,16):
			if absi(x-11)<=1 or absi(z-10)<=1: site.put(x,0,z,B.GRAVEL)
	match kind:
		0:
			for x in [6,16]: pavilion(site,Vector2i(x,7),3,2,B.THATCH)
		1:
			for x in [6,16]:
				for z in [7,13]:
					for y in range(1,5): site.put(x,y,z,B.ASHLAR if y in [1,4] else B.STONE_BRICKS)
				for z in range(7,14): site.put(x,5,z,B.ASHLAR)
				for z in [8,12]: site.put(x,4,z,B.ASHLAR)
				for z in [7,10,13]: site.put(x,6,z,B.STONE_BRICKS)
		2:
			pavilion(site,Vector2i(16,10),3,5,B.THATCH)
			for x in range(4,9):
				for z in [6,7,8,12,13,14]: site.put(x,0,z,B.DIRT)

static func resident(site,c:Vector2i,style:int,tile:int,pitch:int):
	for x in range(-4,5):
		for z in range(-4,5):
			var r := maxi(absi(x),absi(z))
			for y in range(5,9): site.put(c.x+x,y,c.y+z,B.AIR)
			if r==4: site.put(c.x+x,4,c.y+z,B.AIR)
			if r!=3: continue
			var beam := absi(x)==3 and absi(z)==3
			if not (x==0 and z==-3*signi(c.y)):
				site.put(c.x+x,1,c.y+z,B.ASHLAR if style==2 else B.COBBLESTONE)
			site.put(c.x+x,3,c.y+z,B.HEWN_OAK if beam else WALLS[style])
			site.put(c.x+x,4,c.y+z,B.HEWN_OAK)
	roof(site,c,3,3,4,ROOFS[tile],pitch==1,pitch==2)
	for y in range(5,10): site.put(c.x+2,y,c.y+1,B.BRICK)

static func pavilion(site,c:Vector2i,w:int,d:int,tile:int):
	for x in range(-w,w+1):
		for z in range(-d,d+1):
			site.put(c.x+x,0,c.y+z,B.COBBLESTONE)
			if absi(x)==w and absi(z)==d:
				for y in range(1,4): site.put(c.x+x,y,c.y+z,B.ASHLAR if y==1 else B.HEWN_OAK)
			if absi(x)==w or absi(z)==d: site.put(c.x+x,4,c.y+z,B.HEWN_OAK)
	roof(site,c,w,d,4,tile,w>d,true)

static func belfry(site,c:Vector2i):
	for x in range(-2,3):
		for z in range(-2,3):
			if absi(x)==2 and absi(z)==2:
				for y in range(1,10): site.put(c.x+x,y,c.y+z,B.ASHLAR if y<6 else B.HEWN_OAK)
			site.put(c.x+x,5,c.y+z,B.STONE_BRICKS)
			if absi(x)==2 or absi(z)==2: site.put(c.x+x,6,c.y+z,B.ASHLAR)
			site.put(c.x+x,9,c.y+z,B.HEWN_OAK)
	roof(site,c,2,2,9,B.OAK_SHINGLES,false,true)

static func dress_town(village,plan:Dictionary):
	var kind := posmod(plan.variety,3)
	var n:Vector2i = NORTH[kind]
	var w:Vector2i = WEST[kind]
	village.prop([535,620,1025][kind],Vector3(w.x,0,w.y))
	village.prop([622,610,521][kind],Vector3(n.x,0,n.y))
	match kind:
		0:
			village.prop(521,Vector3(-24,0,11))
			village.prop(538,Vector3(-23,0,5))
		1:
			for z in [6,11]: village.prop(1024,Vector3(-23,0,z))
		2:
			village.prop(1025,Vector3(-23,0,11))
			for x in [3,7]: village.prop(536,Vector3(x,0,-15))
	if plan.keep: return
	match kind:
		0:
			for x in [6,16]:
				village.prop(610,Vector3(x,0,7))
				village.prop(622,Vector3(x,0,13),PI*.5)
		1:
			village.prop(620,Vector3(11,0,10))
			for x in [4,18]: village.prop(1024,Vector3(x,0,10))
		2:
			for z in [7,10,13]: village.prop(521,Vector3(17,0,z))
			for x in [4,6,8]:
				for z in [6,8,12,14]: village.prop(1071,Vector3(x,0,z))

# One broad, unobstructed processional way leads east. Never write into
# the crypt footprint (x >= 39) or place a column on the approach.
static func ruin(site,roll:int):
	var kind := posmod(roll,3)
	var side := 1 if (roll&8)==0 else -1
	ruins_ground(site,roll)
	match kind:
		0: # Fallen abbey: cloister, broken nave and high west window.
			for x in [-10,-5,0,5,10]:
				for z in [-4,4]:
					var h := 2+posmod(x+z+roll,5)
					for y in range(1,h+1): site.put(x,y,z,B.ASHLAR if y in [1,h] else B.STONE_BRICKS)
			arch(site,-14,3,6,B.ASHLAR)
			for x in range(-12,13):
				if absi(x)>2: broken_wall(site,x,9*side,4,roll,B.STONE_BRICKS)
			for x in [-12,12]:
				for z in range(4,9): broken_wall(site,x,z*side,5,roll,B.ASHLAR)
		1: # Toll road between two shattered square watch posts.
			for c in [Vector2i(-10,6*side),Vector2i(8,-7*side)]:
				for x in range(-3,4):
					for z in range(-3,4):
						site.put(c.x+x,0,c.y+z,B.COBBLESTONE)
						if maxi(absi(x),absi(z))<3: continue
						if absi(x)<=1 and z==-3*signi(c.y): continue
						broken_wall(site,c.x+x,c.y+z,8+x,roll,B.STONE_BRICKS)
			for x in [-4,14]: arch(site,x,3,4,B.BRICK)
		2: # Fire-scarred village, offset foundations and surviving chimneys.
			for c in [Vector2i(-12,-6*side),Vector2i(-4,7*side),Vector2i(6,-8*side),Vector2i(12,5*side)]:
				var w := 2+posmod(roll+c.x,3)
				for x in range(-w,w+1):
					for z in range(-2,3):
						site.put(c.x+x,0,c.y+z,B.PLANKS)
						if absi(x)<w and absi(z)<2: continue
						if x==0 and z==-2*signi(c.y): continue
						broken_wall(site,c.x+x,c.y+z,3,roll,B.TIMBER_FRAME)
				for y in range(1,5+posmod(c.x+roll,3)):
					site.put(c.x+1,y,c.y+2*signi(c.y),B.BRICK)

static func ruins_ground(site,roll:int):
	for x in range(-18,39):
		var edge := 2 if x>18 else (13 if absi(x)<15 else 10)
		for z in range(-edge,edge+1):
			var road := absi(z)<=1 or (absi(x)<=1 and x<=18)
			var wear := hash(Vector3i(x,roll,z))
			var ground := B.GRASS if posmod(wear,9)>0 else B.DIRT
			site.level(x,z,B.GRAVEL if road else ground)

static func broken_wall(site,x:int,z:int,height:int,roll:int,wall:int):
	var wear := posmod(hash(Vector3i(x,roll,z)),5)
	var h := maxi(0,height-wear)
	for y in range(1,h+1):
		var chipped := y==1 or posmod(y+x+z+roll,6)==0
		site.put(x,y,z,B.COBBLESTONE if chipped else wall)
	if h==0: site.put(x,1,z,B.GRASS_TUFT)

static func arch(site,x:int,r:int,h:int,stone:int):
	for side in [-1,1]:
		for y in range(1,h+1): site.put(x,y,r*side,stone)
		site.put(x,h-1,(r-1)*side,B.COBBLESTONE)
		site.put(x,1,(r+1)*side,B.COBBLESTONE)
	for z in range(-r,r+1): site.put(x,h,z,stone)
	site.put(x,h+1,0,B.ASHLAR)
