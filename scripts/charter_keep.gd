extends RefCounted
## The three charters share the threshold, not the gatehouse or audience room.
const Stone=preload('res://scripts/stonework.gd')
const B=Blocks.Id

const Fort=preload('res://scripts/shire_fort.gd')

static func build(site,kind:int,home:bool,plan:Dictionary={}):
	if not home and plan.has('district_seed'):
		return Fort.build(site,plan)
	# Behind the starter curtain, the wall walk is at y=6 along z=5. Keep
	# this roof entirely forward of it and clear of both stair towers.
	var low:=8 if home else 6
	var width:=2 if home else 4
	for x in range(-width,width+1):
		var u:=11+x
		for y in range(5,low+1): site.put(u,y,4,B.ASHLAR if y==5 else B.STONE_BRICKS)
		if absi(x)%2==0: site.put(u,low-1,3,B.HEWN_OAK if kind==Stone.MALT else B.ASHLAR)
		for z in [3,4]:
			site.put(u,low,z,B.ASHLAR)
			match kind:
				Stone.MALT:
					# Hourd with open shooting slots and a deep projecting gable.
					var ridge:=low+5+width-absi(x)
					for y in range(low+1,ridge):
						var wall:=B.TIMBER_FRAME if y!=low+2 else B.LIMEWASH
						if absi(x)==width or x==0: wall=B.HEWN_OAK
						elif y==low+2 and x%2: wall=B.GLASS
						site.put(u,y,z,wall)
					for v in range(2,5): site.put(u,ridge,v,B.OAK_SHINGLES)
				Stone.KILN:
					# Battlements step up to two narrow red signal turrets.
					var h:=low+(7 if absi(x)>=width-1 else 2)
					for y in range(low+1,h+1):
						var id:=B.BRICK if y>low+2 else B.STONE_BRICKS
						if y==h or y==h-2: id=B.ASHLAR
						if y==h and (z+x)%2: continue
						if y==low+4 and absi(x)==width-1: continue
						site.put(u,y,z,id)
				Stone.BELLS:
					# Open lantern. The bronze bell hangs between the piers.
					if absi(x)<=2:
						for y in range(low+1,low+7):
							if absi(x)==2 or y>=low+5:
								site.put(u,y,z,B.ASHLAR if y%3 else B.STONE_BRICKS)
						for y in range(low+11-2*absi(x),low+13-2*absi(x)):
							site.put(u,y,z,B.STONE_BRICKS)
					elif x%2: site.put(u,low+1,z,B.ASHLAR)
	if home:
		# Carry the charter up to the great hall, above the existing feast,
		# bed chambers, torch mounts and the raised throne approach.
		for z in range(20,34):
			for x in range(14,25):
				var d:=absi(x-19)
				if kind==Stone.MALT and z in [21,25,29,33]:
					site.put(x,7+mini(4,5-d),z,B.HEWN_OAK)
				elif kind==Stone.KILN and d==5 and z in [22,26,30]:
					for y in range(5,14): site.put(x,y,z,B.BRICK if y%4 else B.ASHLAR)
				elif kind==Stone.BELLS and d<=1 and z in [23,24,27,28,31,32]:
					site.put(x,15-d,z,B.GLASS)
		return
	_court(site,kind)

static func _court(site,kind:int):
	for x in range(8,15):
		var d:=absi(x-11)
		for z in range(8,16):
			if d<=1: site.put(x,0,z,[B.PLANKS,B.BRICK,B.ASHLAR][kind])
			if kind==Stone.MALT:
				if d==3 and z in [8,11,15]:
					for y in range(1,6): site.put(x,y,z,B.HEWN_OAK)
				site.put(x,9-d,z,B.OAK_SHINGLES)
				if z in [8,11,15]: site.put(x,5,z,B.TIMBER_FRAME)
			elif kind==Stone.KILN:
				if d==3 and z in [8,12]:
					for y in range(1,4): site.put(x,y,z,B.BRICK)
				if d>1 and z in [9,10]: site.put(x,0,z,B.SMOOTH_STONE)
			else:
				if d==3 and z in [8,12]:
					for y in range(1,6): site.put(x,y,z,B.ASHLAR)
				if z in [8,12]:
					for y in range(7-mini(2,d),8): site.put(x,y,z,B.STONE_BRICKS)
				if d==3 and z in [9,10,11]: site.put(x,0,z,B.GRASS)

static func standards(v,kind:int,home:bool):
	for x in ([5,17] if home else [8,14]):
		var flag:=Stone.detail(v,Stone.BADGES[kind],Vector3(x,2.58,3.32))
		flag.rotation.y=PI
		v.standards.append(flag)

static func dress(v,kind:int,home:bool,plan:Dictionary={}):
	var shire:=not home and plan.has('district_seed')
	if shire: Fort.dress(v,plan)
	elif kind==Stone.BELLS:
		Stone.detail(v,'Vesper',Vector3(11,10 if home else 8,3.5))
	if home: return
	v.prop(609,Vector3(11,3.18,15.42),PI).scale=Vector3.ONE*1.8
	v.prop(527,Vector3(11,0,10)).scale=Vector3(1.35,1,3.3)
	v.prop(517,Vector3(11,0,14.67),PI).scale=Vector3.ONE*1.55
	v.lamp(Vector3(11,3,12),4,7)
	for s in [-1,1]:
		v.prop(526,Vector3(11+2*s,1.67,15.37),PI).scale=Vector3(1.4,1.6,1)
		v.prop(524,Vector3(11+2*s,2.28,15.1))
		if shire: continue
		match kind:
			Stone.MALT:
				v.prop(934,Vector3(11+2.6*s,0,9.5),PI*.5)
				v.prop(519,Vector3(11+1.66*s,0,9.5),PI*.5)
			Stone.KILN:
				v.prop(530,Vector3(11+3*s,3,8))
				v.prop(532,Vector3(11+3*s,0,10))
				v.prop(630,Vector3(11+3*s,1.5,11.43),PI)
			Stone.BELLS:
				for z in [9,10,11]: v.prop(1003+z%3,Vector3(11+3*s,0,z))
				v.prop(520,Vector3(11+2*s,0,14.95),PI)
