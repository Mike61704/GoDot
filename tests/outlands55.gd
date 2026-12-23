extends "res://tests/settlement_variety.gd"

const LEGACY = {"hamlet":3823829241,"town":2623781449,"keep":933164741,"ruin":1201367510}

func run():
	for kind in ["hamlet","town","keep","ruin"]:
		var silhouettes := {}
		var footprints := {}
		for n in 48:
			# Same modulo 3, town/keep parity and site selector across every sample.
			var roll:int = {"hamlet":38,"town":35,"keep":30,"ruin":31}[kind]+30*n
			var plan := {"center":CENTER,"hamlet":kind=="hamlet","town":kind in ["town","keep"],
				"style":roll%3,"keep":kind=="keep","variety":roll,"expansion":true}
			var s = fixture()
			s.build(plan,s.blocks,s.hm)
			routes(s,plan,n)
			var heights := PackedByteArray()
			var walls := PackedByteArray()
			for x in (range(3,20) if kind=="keep" else range(-25,21)):
				for z in (range(4,17) if kind=="keep" else range(-17,18)):
					heights.append(s.hm[CENTER.x+x+256*(CENTER.z+z)])
					walls.append(int(Blocks.is_solid(block(s,x,1,z))))
			silhouettes[hash(heights)] = true
			footprints[hash(walls)] = true
			if n==0:
				var repeat = fixture()
				repeat.build(plan,repeat.blocks,repeat.hm)
				check(s.blocks==repeat.blocks,"Nonrepeatable "+kind)
				plan.erase("expansion")
				var old = fixture()
				old.build(plan,old.blocks,old.hm)
				check(hash(old.blocks)==LEGACY[kind],"Changed pre-expansion "+kind)
				plan.expansion = false
				var saved = fixture()
				saved.build(plan,saved.blocks,saved.hm)
				check(old.blocks==saved.blocks,"Legacy changed "+kind)
		print(kind," skylines=",silhouettes.size()," plans=",footprints.size())
		check(silhouettes.size()>=32 and footprints.size()>=12,"Repetitive "+kind)
	world_seeds()
	if not errors: print("OUTLANDS55_OK")
	quit(int(errors!=0))

func routes(s,plan:Dictionary,n:int):
	if plan.hamlet:
		check(block(s,-6,5,-5)==B.THATCH,"Northwest croft eave lost")
		for x in range(-11,12): clear(s,x,0)
		for z in range(-10,11): clear(s,0,z)
		for z in range(2,9): clear(s,-3,z)
		clear(s,6,2)
		var village = Homes.new()
		Border.dress_hamlet(village,plan)
		props(s,village,0)
		var beds := 0
		for item in village.get_children():
			if item.mesh==Homes.Gear.model(516): beds+=1
		check(beds==2,"Expected two crofter beds, found %d"%beds)
		for x in range(-10,11):
			for z in [-4,-5,4,5]:
				if block(s,x,0,z)==B.PLANKS and block(s,x,1,z)==B.AIR and block(s,x,0,z-signi(z))!=B.PLANKS:
					for step in range(absi(z)+3): clear(s,x,step*signi(z))
		village.free()
	elif plan.town:
		for x in range(-25,39): clear(s,x,0)
		for z in range(-51,18): clear(s,0,z)
		for p in preload("res://scripts/living_world.gd").POSTS: clear(s,p.x,p.y)
		if not plan.keep:
			for z in range(4,17): check(block(s,11,0,z)==B.GRAVEL,"Missing center lane")
		if plan.keep:
			for x in [6,16]:
				for z in [5,14]:
					var entry:int = z if block(s,x,1,z)==B.AIR else z+1
					for dx in range(-1,2): clear(s,x+dx,entry)
			for x in range(10,13):
				for z in range(2,11): clear(s,x,z)
		if n<16:
			var village = Homes.new()
			village.build()
			var first:int = village.get_child_count()
			Border.dress_town(village,plan)
			if plan.keep: props(s,village,first)
			check(village.beds.size()==8 and village.doors.size()>=5,"Resident rooms lost")
			for door in village.doors:
				var p:Vector3 = door.point
				if absf(p.z)>15: continue
				for step in range(absi(p.z)+2): clear(s,p.x,step*signi(p.z))
			village.free()
	else:
		for x in range(-18,39):
			for z in [-1,0,1]: clear(s,x,z)
	if not plan.hamlet:
		for step in 10:
			for z in [-1,0,1]: check(block(s,39+step,-step,z)==B.COBBLESTONE,"Crypt stair lost")

# Exercise real selector constraints, not just hand-picked rolls. Normalize only
# the fixture origin so clearance checks can use the same local coordinates.
func world_seeds():
	var totals := {}
	for seed_value in range(101,125):
		var gen := WorldGen.new()
		gen._setup(seed_value)
		check(not Sites.plan(gen,0,0).get("expansion",false),"Prototype opted in")
		var found := {}
		for i in range(1,2000):
			var cell := Vector2i(i%41-20,floori(i/41.0)-20)
			var plan := Sites.plan(gen,cell.x,cell.y,3)
			if not plan.get("expansion",false) or plan.get("city",false): continue
			plan.hamlet = plan.get("hamlet",false)
			var kind := "hamlet" if plan.hamlet else ("ruin" if not plan.town else ("keep" if plan.keep else "town"))
			if found.has(kind): continue
			check(not Sites.plan(gen,cell.x,cell.y,2).get("expansion",false),"Old region opted in")
			plan.center = CENTER
			var s = fixture()
			s.build(plan,s.blocks,s.hm)
			routes(s,plan,0)
			found[kind] = true
			totals[kind] = totals.get(kind,0)+1
			if found.size()==4: break
		check(found.size()==4,"Missing real site in seed %d"%seed_value)
	print("World seeds 101-124: ",totals)
