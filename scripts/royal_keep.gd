extends RefCounted
## Local origin is the top centre of the town square block (Homes.position).
const B = Blocks.Id
const TOWERS = [Vector2i(6,7),Vector2i(32,7),Vector2i(6,34),Vector2i(32,34)]

static func stations() -> Dictionary:
	return {
		"king": [Vector3(19,1,31)],
		"knight": [Vector3(16,0,30),Vector3(22,0,30),Vector3(16,0,17),Vector3(22,0,17)],
		"archer": [Vector3(6,12,7),Vector3(32,12,7),Vector3(6,12,34),Vector3(32,12,34)],
		"smith": [Vector3(8,0,19)],
		"guard": [Vector3(10,0,7),Vector3(13,0,7)],
		"squire": [Vector3(11,0,16),Vector3(27,0,16)],
		"bard": [Vector3(14,0,31)],
		"servant": [Vector3(21,0,20),Vector3(17,0,20)],
	}

static func beds() -> Dictionary:
	return {"king":Vector3(29,.775,28.2), "guest":Vector3(9,.52,28.3)}

static func build(site) -> void:
	for x in range(3,36):
		for z in range(4,38):
			# The mill leat runs through a water gate under the north walk.
			if x in [21,22,23] and z<=15:
				site.level(x,z,B.WATER)
				site.put(x,-1,z,B.WATER)
				site.put(x,-2,z,B.COBBLESTONE)
			else:
				var road:bool = x in [10,11,12] or x in [18,19,20] or z in [13,14,15]
				site.level(x,z,B.GRAVEL if road else B.COBBLESTONE)
			var edge := x in [3,35] or z in [4,37]
			if edge:
				var gate:bool = z==4 and x in [10,11,12]
				var sluice:bool = z==4 and x in [21,22,23]
				for y in range(5 if gate else (3 if sluice else 1),8+(x+z)%2):
					site.put(x,y,z,B.ASHLAR if y in [1,6,8] else B.STONE_BRICKS)
			elif x in [4,34] or z in [5,36]:
				# The east walk would fill the last tread and its approach.
				# Inside the towers _tower lays its own landings at this level.
				if x!=34 or z not in [6,7,8,33,34,35]: site.put(x,6,z,B.ASHLAR)
	for c in TOWERS:
		_tower(site,c)
		for dx in [0,1]:
			site.put(c.x+dx*(-1 if c.x==6 else 1),6,11 if c.y==7 else 30,B.ASHLAR)
	_hall(site)
	# Covered smithy: open east side, solid fireback, flue through the roof.
	for x in range(5,11):
		for z in range(15,21):
			if x==5 or (x==10 and z in [15,20]):
				for y in range(1,5): site.put(x,y,z,B.BRICK if x==5 else B.HEWN_OAK)
			site.put(x,5 if x<8 else 4,z,B.OAK_SHINGLES)
	for y in range(4,9): site.put(6,y,18,B.BRICK)

# Open sentry galleries: keep four blocks clear over all stair landings.
static func crowns(site,mask:int,style:int) -> void:
	for i in TOWERS.size():
		if not (mask & (1<<i)): continue
		var c:Vector2i=TOWERS[i]
		var tile:int=[B.OAK_SHINGLES,B.BRICK,B.STONE_BRICKS][style]
		for x in range(-3,4):
			for z in range(-3,4):
				var r:=maxi(absi(x),absi(z))
				if absi(x)==3 and absi(z)==3:
					for y in range(15,18): site.put(c.x+x,y,c.y+z,B.HEWN_OAK)
				if r==3: site.put(c.x+x,17,c.y+z,B.TIMBER_FRAME)
				var height:=18+(3-r)*(1+style%2)
				for y in range(height-style%2,height+1): site.put(c.x+x,y,c.y+z,tile)
		var tip:=22+3*(style%2)
		for y in range(tip,tip+3): site.put(c.x,y,c.y,B.HEWN_OAK)
		site.put(c.x,tip+3,c.y,B.ASHLAR)

static func _tower(site,c:Vector2i) -> void:
	var inward := 1 if c.x==6 else -1
	var run := 1 if c.y==7 else -1
	for dx in range(-3,4):
		for dz in range(-3,4):
			var x:int = c.x+dx
			var z:int = c.y+dz*run
			if abs(dx)==3 or abs(dz)==3:
				for y in range(1,15):
					var door:bool = (dx==3*inward and dz==-2) or (dz==3 and dx==0 and y>6)
					if door and y in [1,2,3,7,8,9]: continue
					if dz==3 and dx==0 and y<=2: continue
					if y==14 and (dx+dz)%2: continue
					if (dx==0 or dz==0) and y in [3,4,9,10]: continue
					site.put(x,y,z,B.ASHLAR if y in [1,6,12,13,14] or abs(dx)==abs(dz) else B.STONE_BRICKS)
			else:
				# Two switchback pairs, with headroom above each return.
				if abs(dz)<2 and dx!=0:
					var base:int = dz+1 if dx<0 else 4-dz
					if base>0: site.put(x,base,z,B.STONE_BRICKS)
					site.put(x,base+6,z,B.STONE_BRICKS)
				if dz==2:
					for h in [3,9]: site.put(x,h,z,B.ASHLAR)
				if dz==-2 or dx==0: site.put(x,6,z,B.ASHLAR)
				# Clear the controller's extra half-step over the last turn.
				if dx<=0 or dz==-2: site.put(x,12,z,B.ASHLAR)

static func _hall(site) -> void:
	for x in range(7,32):
		for z in range(18,35):
			var wing := x<13 or x>25
			if wing and (z<22 or z>30): continue
			var front := 22 if wing else 18
			var end := 30 if wing else 34
			var side := x in [7,13,25,31]
			var height := 5 if wing else 8
			site.put(x,0,z,B.PLANKS if wing else B.ASHLAR)
			if side or z==front or z==end:
				for y in range(1,height+1):
					if z==18 and abs(x-19)<=1 and y<=4: continue
					if x in [13,25] and z in [25,26] and y<=3: continue
					var glass:bool = (side and z in [20,24,28,32]) or (not side and x in [10,15,16,22,23,28])
					var stone := B.ASHLAR if y in [1,height] or (side and z in [front,end]) else B.STONE_BRICKS
					site.put(x,y,z,B.GLASS if glass and y>=2 and y<height-1 else stone)
			var rise := (3-absi(z-26)) if wing else 6-absi(x-19)
			var ridge := height+1+maxi(0,rise)
			if (wing and side) or (not wing and z in [front,end]):
				for y in range(height+1,ridge): site.put(x,y,z,B.TIMBER_FRAME)
			site.put(x,ridge,z,B.OAK_SHINGLES)
			if not wing and z in [20,26,32] and not side: site.put(x,height,z,B.HEWN_OAK)
			if z>=31 and z<34 and abs(x-19)<=2: site.put(x,1,z,B.HEWN_OAK)

static func dress(village) -> void:
	if village.has_node("Throne"): return
	village.set_meta("royal_beds",beds())
	preload("res://scripts/royal_fittings.gd").install(village,beds())
	for c in TOWERS:
		var run := 1 if c.y==7 else -1
		for flight in 4:
			var dir := 1 if flight%2==0 else -1
			_flight(village,Vector3(c.x-1.5*dir,3*flight,c.y),dir*run,2,3)
	preload("res://scripts/house_kit.gd").threshold(village,Vector3(19,0,17),-1,3,802,.36)
	_flight(village,Vector3(19,0,30),1,5,1)

static func _flight(village,p:Vector3,dir:int,width:int,rise:int) -> void:
	for i in rise:
		for lane in width:
			var step := Vector3(lane-(width-1)*.5,i,(i-(rise-1)*.5)*dir)
			village.prop(802,p+step,PI if dir>0 else 0.0)
	# A single continuous envelope avoids capsule snagging at tread seams.
	# Extend slightly onto both landings to stay below the 45° slope limit.
	var ramp := StaticBody3D.new()
	village.add_child(ramp)
	ramp.position = p+Vector3.UP*rise*.5
	ramp.rotation.x = -dir*atan2(rise,rise+.3)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(width,.18,Vector2(rise,rise+.3).length())
	shape.position.y = -.06
	ramp.add_child(shape)
