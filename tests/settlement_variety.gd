extends SceneTree

const Sites = preload("res://scripts/realm_sites.gd")
const Border = preload("res://scripts/borderlands.gd")
const B = Blocks.Id
const CENTER = Vector3i(128,100,128)

static func fixture() -> RefCounted:
	var site = Sites.new()
	site.center = CENTER
	site.blocks.resize(256*256*256)
	site.hm.resize(256*256)
	site.hm.fill(CENTER.y)
	return site

func _initialize():
	run.call_deferred()

func run():
	for kind in ["hamlet","town","ruin"]:
		var signatures := {}
		for roll in [0,1,2,16,17,18,64,65,66]:
			var site = fixture()
			var plan := {"center":CENTER,"hamlet":kind=="hamlet","town":kind=="town",
				"style":0,"keep":false,"variety":roll}
			site.build(plan,site.blocks,site.hm)
			var signature := hash(site.hm)
			signatures[signature] = true
			var repeat = fixture()
			repeat.build(plan,repeat.blocks,repeat.hm)
			check(site.blocks==repeat.blocks,"Non-deterministic "+kind)
		check(signatures.size()>=6,"Repeated %s silhouettes: %d"%[kind,signatures.size()])
	paths()
	legacy()
	if errors==0: print("SETTLEMENT_VARIETY_OK")
	quit(int(errors!=0))

const Homes = preload("res://scripts/village_homes.gd")
var errors := 0

func check(ok:bool, reason:String):
	if ok: return
	if errors<12: push_error(reason)
	errors += 1

func block(s,x:int,y:int,z:int) -> int:
	return s.blocks[((CENTER.x+x+256*(CENTER.z+z))<<8)+CENTER.y+y]

func clear(s,x:int,z:int):
	check(Blocks.is_solid(block(s,x,0,z)) and block(s,x,1,z)==B.AIR and block(s,x,2,z)==B.AIR,
		"Blocked or unsupported route at %s"%Vector2i(x,z))

func props(s,village,first:int):
	for i in range(first,village.get_child_count()):
		var item = village.get_child(i)
		check(item.mesh!=null,"Missing mesh at %s"%item.position)
		var cell := Vector3i((item.position+Vector3(.5,0,.5)).floor())
		clear(s,cell.x,cell.z)
		var box:AABB = item.transform*item.mesh.get_aabb()
		check(box.position.y<.1 and box.position.y>-.3,"Wrong base %s at %s"%[box,item.position])
		for x in range(ceili(box.position.x-.45),floori(box.end.x+.45)+1):
			for z in range(ceili(box.position.z-.45),floori(box.end.z+.45)+1):
				for y in range(1,ceili(box.end.y-.05)+1):
					check(block(s,x,y,z)==B.AIR,"Prop at %s intersects %s"%[item.position,Vector3i(x,y,z)])

func paths():
	for roll in [0,1,2,3,4,5,16,17,18,64,65,66,127,100003]:
		var s = fixture()
		var plan := {"center":CENTER,"town":true,"style":0,"keep":roll%2==0,"variety":roll}
		Border.hamlet(s,plan)
		for c in Border.Variety.crofts(roll):
			for z in range(absi(c.y)+1): clear(s,c.x,z*signi(c.y))
		for x in range(-11,12): clear(s,x,0)
		for z in range(-10,11): clear(s,0,z)
		for z in range(2,9): clear(s,-3,z)
		for p in [Vector2i(-6,1),Vector2i(6,2),Vector2i(3,1)]: clear(s,p.x,p.y)
		var village = Homes.new()
		Border.dress_hamlet(village,plan)
		props(s,village,0)
		village.free()
		s = fixture()
		var old := plan.duplicate()
		old.erase("variety")
		s.build(old,s.blocks,s.hm)
		Border.town(s,plan)
		for x in range(-25,39): clear(s,x,0)
		for z in range(-50,17): clear(s,0,z)
		for c in Homes.LOTS:
			for z in range(absi(c.z)+1): clear(s,int(c.x),z*signi(c.z))
		for p in preload("res://scripts/living_world.gd").POSTS: clear(s,p.x,p.y)
		village = Homes.new()
		village.build()
		var first:int = village.get_child_count()
		Border.dress_town(village,plan)
		props(s,village,first)
		check(village.doors.size()>=5 and village.beds.size()==8,"Resident rooms lost")
		village.free()
		s = fixture()
		Border.ruin(s,plan)
		for x in range(-18,39):
			for z in [-1,0,1]: clear(s,x,z)
		check(block(s,39,0,0)==B.AIR,"Ruin overwrote stair")

const Fixture = preload("res://tests/realms_test.gd").Fixture
class RegionWorld extends Fixture:
	func get_block_world(x:int,y:int,z:int) -> int:
		var cell := Vector2i(x>>8,z>>8)
		if not regions.has(cell): return B.AIR
		return WorldGen.block_at(regions[cell],x&255,y,z&255)

func legacy():
	var gen := WorldGen.new()
	gen._setup(1337)
	check(not Sites.plan(gen,0,0).has("variety"),"Royal home was varied")
	var seen := {}
	for i in range(1,3000):
		var cell := Vector2i(i%51-25,floori(i/51.0)-25)
		var plan := Sites.plan(gen,cell.x,cell.y)
		if not plan.has("variety") or plan.get("city",false): continue
		var hamlet:bool = plan.get("hamlet",false)
		if seen.has(hamlet) or (not hamlet and not plan.town): continue
		if hamlet and plan.variety%3==0: continue
		seen[hamlet] = cell
		for fresh in [false,true]:
			var w := RegionWorld.new()
			root.add_child(w)
			w.add_child(w._inventory)
			w.add_child(w.player)
			var s = fixture()
			if fresh:
				var generated := WorldGen.generate_region(1337,cell.x,cell.y)
				WorldGen.set_block(generated,plan.center.x,plan.center.y-4,plan.center.z,B.AIR)
				var path:='user://settlement_edit_'+str(Time.get_ticks_usec())+'.gdr'
				assert(RegionIO.save_region(path,generated)==OK)
				w.regions[cell]=RegionIO.load_region(path)
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
				s.center = plan.center
				s.blocks = generated.blocks
				s.hm = generated.heightmap
			else:
				s.center = plan.center
				if hamlet: Border.hamlet(s)
				else:
					var old := plan.duplicate()
					old.erase("variety")
					s.build(old,s.blocks,s.hm)
			if not fresh: w.regions[cell] = {"blocks":s.blocks,"heightmap":s.hm}
			var live = preload("res://scripts/living_world.gd").new()
			w.add_child(live)
			live.set_physics_process(false)
			var base := Vector3(s.center)+Vector3(cell.x*256+.5,1,cell.y*256+.5)
			live.populate(base)
			check(live.sites[cell].has("variety")==fresh,"Saved settlement marker ignored")
			var key := str(cell)+"/"
			if hamlet:
				var beds := 0
				for p in live.hamlets[key].get_children():
					if p.mesh==preload("res://scripts/frontier_assets.gd").model(516): beds+=1
				check(beds==(2 if fresh else 3),"Wrong saved hamlet furniture: %d"%beds)
				for role in ["grower","miller","keeper"]: check(live.actors.has(key+role),"Missing "+role)
			else:
				for role in live.JOBS: check(live.actors.has(key+role),"Missing "+role)
				var landmark := false
				var west:Vector2i = Border.Variety.WEST[plan.variety%3]
				for p in live.homes[key].get_children():
					if p.position==Vector3(west.x,0,west.y): landmark = true
				check(landmark==fresh,"Town furniture marker ignored")
			w.free()
		if seen.size()==2: break
	check(seen.size()==2,"Did not find both settlement types")
	print("Seed 1337 test regions (hamlet? -> cell): ",seen)
