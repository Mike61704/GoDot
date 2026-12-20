extends RefCounted
const B=Blocks.Id
const POSTS=[Vector2i(-31,-5),Vector2i(30,-5),Vector2i(-5,-54),Vector2i(-5,24)]
const HUTS=[Vector2i(-6,-5),Vector2i(6,-5),Vector2i(6,5)]

static func hamlet(site):
	for x in range(-11,12):
		for z in range(-10,11): site.level(x,z,B.GRAVEL if absi(z)<=1 or absi(x)<=1 else B.GRASS)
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

static func dress_hamlet(village):
	furnish(village,HUTS)
	for x in [-9,-8,-7,-5,-4]:
		for z in range(4,9): village.prop(1055+posmod(x,5),Vector3(x,0,z))

static func outskirts(site):
	for x in range(-36,-25):
		for z in range(-14,14): site.level(x,z,B.GRAVEL if absi(z)<=1 else B.GRASS)
	for x in range(-25,3):
		for z in range(18,29): site.level(x,z,B.GRAVEL if absi(x)<=1 or absi(z-19)<=1 else B.GRASS)
	for x in range(-10,3):
		for z in range(-59,-51): site.level(x,z,B.GRAVEL if absi(x)<=1 else B.GRASS)
	for x in range(26,36):
		for z in range(-12,-1): site.level(x,z,B.GRASS)
	for c in COTTAGES:
		hut(site,c)
		# Mixed flower borders flank the path from each cottage to the road.
		for side in [-1,1]:
			for i in 4:
				var x:int=c.x+side*(1+i)
				var z:int=c.y-4
				site.put(x,1,z,[B.FLOWER_YELLOW,B.FLOWER_ORANGE,B.FLOWER_RED,B.FLOWER_YELLOW][i])
	for c in POSTS:
		for x in range(-2,3):
			for z in range(-2,3):
				var a:int=c.x+x
				var b:int=c.y+z
				var corner:=absi(x)==2 and absi(z)==2
				site.level(a,b,B.COBBLESTONE)
				if corner:
					for y in range(1,10): site.put(a,y,b,B.STONE_BRICKS if y<6 else B.HEWN_OAK)
				if z>=0 or x==2: site.put(a,6,b,B.PLANKS)
				if absi(x)==2 or absi(z)==2:
					if (x+z)%2==0: site.put(a,7,b,B.ASHLAR)
				site.put(a,10+2-maxi(absi(x),absi(z)),b,B.OAK_SHINGLES)
		for i in 6:
			var stair:Vector2i=[Vector2i(-1,1),Vector2i(-1,0),Vector2i(-1,-1),Vector2i(0,-1),Vector2i(1,-1),Vector2i(1,0)][i]
			site.put(c.x+stair.x,i+1,c.y+stair.y,B.HEWN_OAK)
