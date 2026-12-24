extends 'res://tests/settlement_variety.gd'
## Count solid ground plans and front/rear curtain lines, independently of color or roof height.
const Fort=preload('res://scripts/shire_fort.gd')
class Bounds:
	func put(x:int,y:int,z:int,_id:int):
		assert(x>=2 and x<=20 and z>=2 and z<=17 and y>=0 and y<=31)

func samples(world_seed:int) -> Array:
	var gen:=WorldGen.new()
	gen._setup(world_seed)
	var keeps:=[]
	for radius in range(1,30):
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				if maxi(absi(x),absi(z))!=radius: continue
				var plan:=Sites.plan(gen,x,z)
				if not plan.has('district_seed') or not plan.keep or plan.get('city',false): continue
				keeps.append(plan)
		if keeps.size()>=20: break
	return keeps

func run():
	for world_seed in [51708,1337,72039]:
		var keeps:=samples(world_seed)
		var count:=keeps.size()
		var stats:={'plans':{},'fronts':{},'towers':{},'mouths':{},'approaches':{},'halls':{},'watches':{}}
		for i in count:
			Fort.build(Bounds.new(),keeps[i])
			measure(keeps[i],i==0,stats)
		print('SHIRE_FORT ',world_seed,' sampled=',count,' plans=',stats.plans.size(),
			' curtains=',stats.fronts.size(),' towers=',stats.towers.keys(),' gates=',stats.mouths.size(),
			' approaches=',stats.approaches.size(),' halls=',stats.halls.size(),' watches=',stats.watches.size())
		check(stats.watches.size()>=3,'Same guard-room entrance '+str(world_seed))
		check(stats.halls.size()>=3,'Same audience hall shell '+str(world_seed))
		check(stats.mouths.size()>=3 and stats.approaches.size()==2,'Identical entrance shapes or approaches '+str(world_seed))
		check(count>=20 and stats.plans.size()>=12 and stats.fronts.size()>=6,'Repeated plan or curtain '+str(world_seed))
		for n in [1,2,3]: check(stats.towers.has(n),'Missing tower count: '+str(n))
	if not errors: print('SHIRE_FORT_OK')
	quit(int(errors!=0))

func measure(plan:Dictionary,first:bool,stats:Dictionary):
	plan.center=CENTER
	var site=fixture()
	site.build(plan,site.blocks,site.hm)
	var walls:=PackedByteArray()
	var curtain:=PackedByteArray()
	# Count only tall masonry returns, excluding gate finials and chimneys.
	var high:=0
	for u in range(2,21):
		for v in range(4,18):
			var solid:=int(Blocks.is_solid(block(site,u,1,v)))
			walls.append(solid)
			if v in [4,5,16,17]: curtain.append(solid)
			if u in [7,15] and v in [4,11] and block(site,u,9,v)!=B.AIR:
				high+=1
				var trim:=false
				for y in range(5,16): trim=trim or block(site,u,y,v-1)!=B.AIR
				check(trim,'Blank lookout wall at '+str(Vector2i(u,v)))
	var hall:=PackedByteArray()
	for u in range(8,15):
		for v in range(8,16):
			hall.append(int(Blocks.is_solid(block(site,u,1,v))))
			hall.append(int(block(site,u,6,v)!=B.AIR))
	stats.halls[hash(hall)]=true
	check_fittings(site,plan)
	# Normalize the stair flank so a mirror alone cannot count as a new room.
	var direction:=-1 if block(site,7,1,11)==B.STONE_BRICKS else 1
	var watch:=PackedByteArray()
	for u in range(6,9):
		for v in [10,11]: watch.append(int(block(site,11+direction*u,1,v)!=B.AIR))
	stats.watches[hash(watch)]=true
	for u in [5,6,7,8,14]:
		for y in range(1,5):
			check(Blocks.is_solid(block(site,u,y,4)) and block(site,u,y,3)==B.AIR,'Unsupported gate signs or flags '+str(Vector2i(u,y)))
	var arch:=PackedByteArray()
	for u in range(9,14):
		for y in range(1,8): arch.append(int(Blocks.is_solid(block(site,u,y,4))))
	stats.mouths[hash(arch)]=true
	for u in range(10,13):
		for v in range(2,11): clear(site,u,v)
	var postern:=block(site,17,1,4)==B.AIR and block(site,17,0,4)==B.ASHLAR
	stats.approaches[postern]=true
	if postern:
		for v in range(2,10): clear(site,17,v)
		for u in range(11,18): clear(site,u,9)
	else:
		for u in range(2,12): clear(site,u,9)
	stats.plans[hash(walls)]=true
	stats.fronts[hash(curtain)]=true
	stats.towers[high]=true
	if first:
		var again=fixture()
		again.build(plan,again.blocks,again.hm)
		check(again.blocks==site.blocks,'Keep not repeatable')

func check_fittings(s,plan:Dictionary):
	var village=Homes.new()
	Border.dress_town(village,plan)
	var rooms:={}
	var secondary:=Vector2i(17,4)
	if block(s,17,1,4)!=B.AIR:
		for x in range(2,5):
			if block(s,x,4,9)!=B.AIR:
				secondary=Vector2i(x,9)
				break
	var marked:=false
	var aisle:=AABB(Vector3(7.5,0,8.55),Vector3(7,2.1,.9))
	for item in village.get_children():
		if not item is MeshInstance3D: continue
		var p:Vector3=item.position
		if p.x<2 or p.x>20 or p.z<4 or p.z>17: continue
		var box:AABB=item.transform*item.mesh.get_aabb()
		if absf(p.x-secondary.x)<.1 and absf(p.z-secondary.y)<.1 and box.position.y>=2.15 and absf(box.end.y-3)<.035:
			marked=block(s,secondary.x,4,secondary.y)==B.HEWN_OAK
		check(not box.intersects(aisle.grow(-.05)),'Prop across the guard route: '+str(p))
		if p.y!=0 or absf(p.x-11)<4: continue
		var x:=roundi(p.x)
		var z:=roundi(p.z)
		if block(s,x,0,z)!=B.PLANKS: continue
		var bay:=Vector2i(signi(x-11),signi(z-9))
		rooms[bay]=rooms.get(bay,0)+1
		check(absf(box.position.y)<.1,'Unsupported fitting: '+str(p))
		for u in range(ceili(box.position.x-.45),floori(box.end.x+.45)+1):
			for v in range(ceili(box.position.z-.45),floori(box.end.z+.45)+1):
				for y in range(1,ceili(box.end.y-.05)+1):
					check(block(s,u,y,v)==B.AIR,'Furniture embedded at %s: %s'%[Vector3i(u,y,v),p])
	for side:int in [-1,1]:
		for end:int in [-1,1]:
			var bay:=Vector2i(side,end)
			if block(s,11+side*6,0,6 if end<0 else 13)==B.PLANKS or end>0:
				check(rooms.get(bay,0)>=2,'Unfurnished guard bay: '+str(bay))
	check(marked,'Unmarked secondary entry at '+str(secondary))
	village.free()
