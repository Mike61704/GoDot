extends RefCounted

const B = Blocks.Id
const ROAD = -34
const LOTS = [Vector2i(-21,-44),Vector2i(-7,-44),Vector2i(7,-44),Vector2i(21,-44),
	Vector2i(-21,-24),Vector2i(-7,-24),Vector2i(7,-24),Vector2i(21,-24)]
const JOBS = ["blacksmith","innkeeper","merchant","farmer","bard","hunter","guard","healer"]
const TITLES = ["Ironworks","The Red Stag","Cloth and fruit","Village bakery","Sun chapel","Livery and paddock","East watch","Star apothecary"]
var site
var lot:Vector2i
var front:int

static func center(i:int) -> Vector3:
	return Vector3(LOTS[i].x,0,LOTS[i].y)

var legacy:=false
var deck_opening := 5
func build(builder,old_roofs:=false,full_clearance:=true) -> void:
	# Reproducing a pre-expansion plan must retain the original deck footprint.
	deck_opening = 5 if full_clearance else 3
	legacy=old_roofs
	site = builder
	for z in range(-51,-17):
		for x in range(-28,29):
			var road:bool = abs(z-ROAD)<=2 or abs(x)<=1 or (abs(z-ROAD)<8 and abs(posmod(x,14)-7)<=1)
			site.level(x,z,B.GRAVEL if road else B.GRASS)
	for i in LOTS.size():
		lot = LOTS[i]
		front = 1 if i<4 else -1
		match i:
			0: hall(B.COBBLESTONE,4,true)
			1: hall(B.TIMBER_FRAME,6,false)
			2:
				for x in range(-5,6):
					for z in range(-4,6): put(x,0,z,B.COBBLESTONE if abs(x)==5 or abs(z)==4 else B.GRAVEL)
			3: hall(B.LIMEWASH,4,false)
			4: hall(B.ASHLAR,6,false)
			5: hall(B.LOG_WALL,4,true)
			6: tower(false)
			7: tower(true)
	site = null

func put(x:int,y:int,z:int,id:int) -> void:
	site.put(lot.x+x,y,lot.y+front*z,id)

func hall(wall:int,height:int,porch:bool) -> void:
	for x in range(-4,5):
		for z in range(-4,5):
			put(x,0,z,B.COBBLESTONE if porch or wall==B.ASHLAR else B.PLANKS)
			if abs(x)==4 or abs(z)==4:
				for y in range(1,height+1):
					var post:bool = abs(x)==4 and abs(z)==4
					if z==4 and abs(x)<=1 and y<=3: continue
					if porch and z>=1 and not post and y<height: continue
					var id := wall
					if post or y==height: id = B.HEWN_OAK
					elif y in [2,3] and (abs(x)==2 or abs(z)==2): id = B.GLASS
					elif wall==B.TIMBER_FRAME and y!=4: id = B.LIMEWASH
					put(x,y,z,id)
	if legacy:
		var roof:int=B.OAK_SHINGLES if wall in [B.ASHLAR,B.COBBLESTONE] else (B.BRICK if wall==B.TIMBER_FRAME else B.THATCH)
		for x in range(-5,6):
			for z in range(-5,6):
				var eave:int=height+1+(5-abs(x) if wall==B.ASHLAR else (5-abs(x)) >> 1)
				if abs(z)==4:
					for y in range(height+1,eave): put(x,y,z,wall)
				put(x,eave,z,roof)
				if x==0: put(x,eave+1,z,B.HEWN_OAK)
	if wall==B.ASHLAR:
		for x in range(-1,2):
			for z in range(-1,2):
				if legacy: put(x,15,z+3,B.OAK_SHINGLES)
				for y in range(9,15):
					if y!=13 or (x!=0 and z!=0): put(x,y,z+3,B.ASHLAR)
	elif wall!=B.LOG_WALL:
		for y in range(1,height+5):
			if wall==B.COBBLESTONE and y<4: continue
			put(-2,y,-4 if wall!=B.COBBLESTONE else -3,B.BRICK)

func tower(magic:bool) -> void:
	var height := 12 if magic else 9
	for x in range(-4,5):
		for z in range(-4,5):
			var r := maxi(abs(x),abs(z))
			if magic and abs(x)+abs(z)>7: continue
			put(x,0,z,B.STONE_BRICKS)
			if r==4:
				for y in range(1,height+1):
					if z==4 and abs(x)<=1 and y<=3: continue
					var id := B.ASHLAR if y%4==0 else B.STONE_BRICKS
					if y in [2,3,6,7,10,11] and (x==0 or z==0): id = B.GLASS
					put(x,y,z,id)
			put(x,height,z,B.PLANKS)
			if not magic and r==4 and (x+z)%2==0: put(x,height+1,z,B.ASHLAR)
			if magic:
				if legacy: put(x,height+3+(4-r),z,B.OAK_SHINGLES)
				if r==4 and (x+z)%2==0: put(x,height+1,z,B.ASHLAR)
				if r==4 and abs(x)==3:
					for level in [1,2]: put(x,height+level,z,B.HEWN_OAK)
			elif abs(x)==4 and abs(z)==4:
				for y in range(1,height+3): put(x,y,z,B.ASHLAR)
	# Oak supports below HouseKit.flight. Open five cells so a stepping capsule
	# clears the trailing edge of the deck as well as the tread ahead.
	for n in height:
		var x := 3-mini(n,6)
		var z := -3+maxi(0,n-6)
		if n>=height-deck_opening: put(x,height,z,B.AIR)
		put(x,n+1,z,B.HEWN_OAK)
