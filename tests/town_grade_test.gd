extends SceneTree

const Sites = preload('res://scripts/realm_sites.gd')
const B = Blocks.Id
const ROADS = {Vector2i.UP:Vector2i(0,-59),Vector2i.RIGHT:Vector2i(28,-34),Vector2i.LEFT:Vector2i(-36,0),Vector2i.DOWN:Vector2i(0,28)}
var failures := 0

func perimeter(rd:Dictionary,center:Vector3i):
	var peak := 0
	var cliffs := 0
	var total := 0
	for line in [[-28,-52,57,0],[-29,-51,0,34],[29,-51,0,34],[-37,-14,0,28],[-25,29,28,0],[3,38,33,0],[36,4,0,34],[57,-6,0,13]]:
		for i in maxi(line[2],line[3]):
			var x:int = center.x+line[0]+(i if line[2] else 0)
			var z:int = center.z+line[1]+(i if line[3] else 0)
			if z==center.z-52 and x-center.x in range(-10,3): continue
			var h:int = rd.heightmap[x+256*z]
			while WorldGen.block_at(rd,x,h,z) in [B.LOG,B.LEAF,B.AIR]: h -= 1
			var delta := absi(h-center.y)
			peak = maxi(peak,delta)
			if delta>1: cliffs += 1
			total += 1
	print('perimeter peak=',peak,' cliffs=',cliffs,' samples=',total)
	if peak>1: failures += 1

const Grade = preload('res://scripts/town_grade.gd')
const Homes = preload('res://scripts/village_homes.gd')
const Gear = preload('res://scripts/frontier_assets.gd')

func check(ok:bool,message:String):
	if not ok:
		print('FAIL: ',message)
		failures += 1

func _initialize():
	run.call_deferred()

func run():
	# Keep the uphill fixtures as well as walking the new level ward boulevard.
	for sample in [[501337,false],[1337,false],[501337,true],[1337,true]]:
		var seed_value:int=sample[0]
		var joined:bool=sample[1]
		var gen := WorldGen.new()
		gen._setup(seed_value)
		var center:Vector3i = Sites.plan(gen,0,0).center
		var rd := WorldGen.generate_region(seed_value,0,0) if joined else gen._generate(0,0,false)
		print('seed=',seed_value,' town=',center)
		check(rd.heightmap[128+128*256]==center.y,'saved plan height')
		perimeter(rd,center)
		for i in 10:
			check(WorldGen.block_at(rd,167+i,center.y-i,128)==B.COBBLESTONE,'crypt stair')
		for z in range(-15,16):
			check(WorldGen.block_at(rd,150,center.y-1,128+z)==B.WATER,'leat')
		var village := Homes.new()
		village.position = Vector3(center)+Vector3(.5,1,.5)
		root.add_child(village)
		var world := WorldRoot.new()
		world.rd = rd
		Grade.dress(village,world)
		var stairs := {}
		for item in village.get_children():
			if item is MeshInstance3D and item.mesh==Gear.model(802):
				stairs[Vector3i(item.position)] = item
				check(item.find_children('*','CollisionShape3D',true,false).size()==4,'four tread colliders')
		print('stair modules=',stairs.size())
		for d:Vector2i in ROADS:
			var last := center.y
			var worst := 0
			var rises := 0
			for i in range(1,13):
				var offset:Vector2i = ROADS[d]+d*i
				var p := offset+Vector2i(128,128)
				var h:int = rd.heightmap[p.x+256*p.y]
				worst = maxi(worst,absi(h-last))
				if h!=last:
					var low := offset-d if h>last else offset
					var key := Vector3i(low.x,mini(last,h)-center.y,low.y)
					check(stairs.has(key),'missing stair at %s'%key)
					if stairs.has(key):
						var up := Vector3(d.x,0,d.y)*signi(h-last)
						check((-stairs[key].basis.z).is_equal_approx(up),'reversed stair')
					if h>last: rises += 1
				last = h
			print(d,' max step=',worst,' outward rises=',rises)
			check(worst<=1,'road cliff')
			if d==Vector2i.RIGHT:
				if joined: check(worst==0,'east boulevard is not level')
				else: check(rises>0,'east approach must climb')
		for exit in Grade.EXITS:
			var d:Vector2i = exit[1]
			var peak := 0
			for i in range(1,13):
				var p:Vector2i = Vector2i(128,128)+exit[0]+d*i
				for side in [-1,1]:
					var j:int = p.x+256*p.y+side*2*(d.y-256*d.x)
					var h:int = rd.heightmap[j]
					while rd.blocks[(j<<8)+h] in [B.LOG,B.LEAF,B.AIR]: h -= 1
					peak = maxi(peak,absi(h-rd.heightmap[p.x+256*p.y]))
			check(peak<=1,'shoulder cliff %s at %s'%[peak,exit[0]])
		await walk_roads(rd,village)
		village.free()
		world.free()
	flat_land()
	print('TOWN_GRADE failures=',failures)
	if failures==0: print('GRADE_OK')
	quit(int(failures>0))

func flat_land():
	var world := WorldRoot.new()
	var hm := PackedByteArray()
	hm.resize(65536)
	hm.fill(95)
	var blocks := PackedByteArray()
	blocks.resize(65536*256)
	for j in 65536: blocks[(j<<8)+95] = B.GRASS
	world.rd = {'blocks':blocks,'heightmap':hm}
	var gen := WorldGen.new()
	gen._setup(501337)
	Sites.new().build(Sites.plan(gen,0,0),blocks,hm)
	var village := Homes.new()
	village.position = Vector3(128.5,96,128.5)
	Grade.dress(village,world)
	check(village.get_child_count()==0,'flat land acquired steps')
	print('flat modules=',village.get_child_count())
	village.free()
	world.free()

func walk_roads(rd:Dictionary,village):
	var terrain := StaticBody3D.new()
	root.add_child(terrain)
	var chunks := {}
	for d:Vector2i in ROADS:
		for i in range(-1,14):
			var p:Vector2i = ROADS[d]+d*i+Vector2i(128,128)
			chunks[Vector2i(p.x>>4,p.y>>4)] = true
	for c:Vector2i in chunks:
		var shape := CollisionShape3D.new()
		shape.shape = WorldRoot.build_column_geometry(rd,c.x,c.y).shape
		terrain.add_child(shape)
	var player = preload('res://scenes/player.tscn').instantiate()
	player.external_drive = true
	village.add_child(player)
	for d:Vector2i in ROADS:
		var start:Vector2i = ROADS[d]
		player.position = Vector3(start.x,.86,start.y)
		player.velocity = Vector3.ZERO
		for end:Vector2i in [start+d*11,start]:
			var h:int = rd.heightmap[128+end.x+256*(128+end.y)]
			for frame in 240:
				await physics_frame
				var delta := Vector2(end.x-player.position.x,player.position.z-end.y)
				if delta.length()<.12 and absf(player.global_position.y-h-1.85)<.15: break
				player.move_and_turn(1.0/60,delta.normalized() if delta.length()>.1 else Vector2.ZERO,0,0)
			check(player.position.distance_to(Vector3(end.x,h+1.85-village.position.y,end.y))<.25,'capsule stopped at %s heading %s'%[player.position,d])
		print('capsule round trip ',d,' final=',player.position)
	terrain.free()
