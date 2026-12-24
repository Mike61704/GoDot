extends 'res://tests/settlement_variety.gd'

# Count occupancy at walking height, not timber, paint, floor tiles or roofs.
func footprint_key(s,start:bool) -> PackedByteArray:
	var key:=PackedByteArray()
	for area in ([Rect2i(-36,2,11,12),Rect2i(-25,21,18,8)] if start else [Rect2i(-11,-10,23,21)]):
		for x in range(area.position.x,area.end.x):
			for z in range(area.position.y,area.end.y):
				key.append(int(Blocks.is_solid(block(s,x,1,z))))
	return key

func arcade_walks():
	var cases:={}
	var seeds:=[3713298973021567524]
	for i in 1200: seeds.append(WorldGen._hash2(51708,i,-7))
	for roll in seeds:
		if Border.Crofts.pick(roll,0,1,5)!=4 or Border.Crofts.pick(roll,8,0,4)!=1: continue
		var side:=Border.Crofts.shop_side(roll)
		var z:=6+Border.Crofts.pick(roll,3+side,2,2)
		if cases.has(Vector2i(side,z)): continue
		cases[Vector2i(side,z)]=true
		var site=fixture()
		Border.hamlet(site,{district_seed=roll,charter=1})
		# Both gravel and pavilion floor, from main axis through the entire stall.
		var x:=2
		while x<=11 and block(site,x*side,0,z) in [B.GRAVEL,B.COBBLESTONE]:
			clear(site,x*side,z)
			x+=1
		check(x>=7,'Short or unpaved arcade spur')
	check(cases.size()==4,'Missing east/west arcade and gate combinations')

func run():
	arcade_walks()
	if errors:
		quit(1)
		return
	for starter in [false,true]:
		var keys:={}
		var legacy:={}
		var mills:={}
		var lanes:={}
		var gen:=WorldGen.new()
		for index in 96:
			var seed_id:=51708+index
			gen._setup(seed_id)
			var plan:Dictionary=Sites.plan(gen,0,0) if starter else {center=CENTER,town=false,keep=false,hamlet=true,expansion=true,variety=18+index*10,charter=index%3,district_seed=gen._hash2(seed_id,-3,2)}
			if not plan.has('district_seed'): continue
			plan.center=CENTER
			var old:=plan.duplicate()
			old.erase('district_seed')
			var prior=fixture()
			prior.build(old,prior.blocks,prior.hm)
			legacy[footprint_key(prior,starter)]=true
			var s=fixture()
			s.build(plan,s.blocks,s.hm)
			keys[footprint_key(s,starter)]=true
			if starter:
				# The streamed west cottage needs its entire 7 × 7 lawn, including eaves.
				var lawn:=true
				for x in range(-27,-20):
					for z in range(4,11):
						if block(s,x,0,z)!=B.GRASS: lawn=false
						for y in range(1,9):
							if block(s,x,y,z)!=B.AIR: lawn=false
				check(lawn,'West gate overlaps Hazel Lodge: '+str(seed_id))
				if index<8:
					var village=Homes.new()
					Border.Crofts.fringe(null,village,plan)
					props(s,village,0)
					village.free()
				for z in range(21,28):
					for y in range(1,3): check(block(s,-8,y,z)==B.AIR,'Cottage wall touches guard tower')
				for x in range(-25,2): clear(s,x,19)
				for x in range(-36,0): clear(s,x,0)
				for z in range(18,29): clear(s,0,z)
			else:
				var path:=PackedByteArray()
				for z in range(-10,11):
					for x in range(-11,12):
						if absi(x)<=1 or absi(z)<=1: path.append(int(block(s,x,0,z)!=B.GRASS))
				lanes[path]=true
				for end in preload('res://scripts/local_grade.gd').HAMLET: check(block(s,end.x,0,end.y)==B.GRAVEL,'Lost road')
				for z in range(-7,1): clear(s,7,z)
				for x in range(-11,12): clear(s,x,0)
				for z in range(-10,11): clear(s,0,z)
				for z in range(2,9): clear(s,-3,z)
				for p in [Vector2i(-6,1),Vector2i(6,2),Vector2i(2,-2)]: clear(s,p.x,p.y)
				if plan.charter==0:
					for x in [-7,7]:
						if block(s,x,13,-7)==B.OAK_SHINGLES: mills[x]=true
		print('SHIRE_LOTS starter=',starter,' old=',legacy.size(),' new=',keys.size(),' mill sides=',mills.keys())
		check(keys.size()>=38 and keys.size()>legacy.size(),'Same footprints at walking height')
		if not starter:
			print('SHIRE_ROADS ',lanes.size())
			check(lanes.size()>=10,'Same crossroads everywhere')
			check(mills.size()==2,'Every mill on same corner')
	if not errors: print('SHIRE_CROFTS_OK')
	quit(int(errors!=0))
