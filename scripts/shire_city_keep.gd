extends RefCounted
## The curtain, archer deck, stair returns and court entrance are shared.
## Shape only the space above them. No new solid below the wall walk.
const B = Blocks.Id
const Kit = preload('res://scripts/house_kit.gd')
const Stone = preload('res://scripts/stonework.gd')
enum { LOCKS, WOOL, BELLS }
const SIDES = [-1,1]
var order:int
var wings := {}
var crowns := {}

func _init(district_seed:int):
	order = posmod(district_seed>>52,3)
	var rng := RandomNumberGenerator.new()
	rng.seed = district_seed ^ 0x43524f574e
	for s:int in SIDES:
		wings[s] = {width=rng.randi_range(19,21), front=rng.randi_range(20,24),
			back=rng.randi_range(36,37), height=rng.randi_range(5,7)}
	for z in [6,44]: crowns[z] = rng.randi_range(0,3)

func build(site):
	for s:int in SIDES:
		for z:int in crowns:
			var roof:int = crowns[z]
			for dx in [-3,3]:
				for dz in [-3,3]:
					for y in range(21,22+roof):
						site.put(s*24+dx,y,z+dz,B.ASHLAR if roof==0 else B.HEWN_OAK)
			if roof>0:
				for i in range(-3,4):
					for edge in [-3,3]:
						site.put(24*s+edge,21+roof,z+i,B.HEWN_OAK)
						site.put(24*s+i,21+roof,z+edge,B.HEWN_OAK)
	match order:
		LOCKS: _locks(site)
		WOOL: _wool(site)
		BELLS: _bells(site)

# Two signal bastions with slit windows and a low crenellated bridge.
func _locks(site):
	for x in range(-8,9):
		var a := absi(x)
		var high := 17 if a>=4 else 11
		for z in range(1,4):
			for y in range(8,high+1):
				if y==high and (x+z)%2==0: continue
				if a==6 and y in [12,13,14]: continue
				var trim := y in [8,10,15,high] or a in [4,8]
				site.put(x,y,z,B.ASHLAR if trim else B.STONE_BRICKS)

# A deep, oak-framed counting house launched from the corbels at the parapet.
func _wool(site):
	for x in range(-7,8):
		var a := absi(x)
		var peak := 20-a
		for z in range(1,4):
			if x%2==0: site.put(x,8,z,B.HEWN_OAK)
			for y in range(9,peak):
				var wall := B.GLASS if y in [11,12] else B.TIMBER_FRAME
				if x%3==0 or y in [9,10,13,peak-1] or a==7: wall = B.HEWN_OAK
				site.put(x,y,z,wall)
			site.put(x,peak,z,B.BRICK)

# A hanging bell open to the market, with stepped slate shoulders.
func _bells(site):
	for x in range(-5,6):
		var a := absi(x)
		for z in range(1,4):
			for y in range(9,16):
				if a<=2 and y in [11,12,13,14]: continue
				if a>=4 and y>=12: continue
				site.put(x,y,z,B.ASHLAR if y in [9,10,15] or a==3 else B.STONE_BRICKS)
			if a<=3:
				for y in range(16,23-2*a):
					site.put(x,y,z,B.OAK_SHINGLES if y>=21-2*a else B.TIMBER_FRAME)

func dress(v):
	for s:int in SIDES:
		for z:int in crowns:
			var roof:int = crowns[z]
			var at := Vector3(s*24,21+roof,z)
			if roof==0:
				for dx in [-3,3]: v.prop(892,at+Vector3(dx,0,-3))
			else:
				Kit.hip(v,at,4,[829,834,839][roof-1])
				v.prop(892,at+Vector3.UP*3.9).scale.y = roof
		var wing:Dictionary = wings[s]
		v.prop(609,Vector3(16*s,2.7,wing.back-.6),PI)
		if wing.front<=22:
			v.prop(982 if s<0 else 980,Vector3(16*s,0,wing.front+1.35),0,true)
			v.prop(520,Vector3(12*s,0,wing.front+1),0,true)
			v.lamp(Vector3(15*s,2.8,wing.front+1.8),3,5)
		var x:int = [6,5,4][order]
		v.prop(524,Vector3(3*s,7.25,.25),PI)
		v.lamp(Vector3(3*s,7.65,-.2),4,6)
		var badge := Stone.detail(v,['Anvil','Sheaf','Chime'][order],Vector3(x*s,9.35,.36))
		badge.rotation.y=PI
		badge.scale=Vector3(1.5,1.25,1)
	if order==BELLS:
		Stone.detail(v,'Vesper',Vector3(0,11.9,1.7)).scale = Vector3.ONE*1.23
		v.lamp(Vector3(0,12,-.6),3,6)
