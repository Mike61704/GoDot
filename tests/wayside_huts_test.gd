extends SceneTree
## Use the real survey, not fabricated road stubs. No editor or save required.
const SEED := 1337

func _initialize(): run.call_deferred()

func run():
	var gen := WorldGen.new()
	gen._setup(SEED)
	var huts = preload('res://scripts/wayside_huts.gd').new()
	var eligible := 0
	var found := 0
	var kinds := {}
	for z in range(-3,4):
		for x in range(-3,4):
			var cell := Vector2i(x,z)
			if not huts.eligible(gen,cell): continue
			eligible += 1
			var rd := WorldGen.generate_region(SEED,x,z)
			var start := Time.get_ticks_usec()
			var site:Dictionary = huts.find_site(gen,cell,rd)
			print('Survey ',cell,' branches=',rd.king_roads.size(),' usec=',Time.get_ticks_usec()-start,' ',site)
			if site.is_empty(): continue
			if found==0 and not occupied_clearing(cell,rd,site):
				quit(1)
				return
			found += 1
			kinds[site.title] = true
			var closest := INF
			for path in rd.king_roads:
				for point:Vector3 in path:
					var v:Vector3 = site.base-point
					closest = minf(closest,Vector2(v.x,v.z).length())
			assert(closest>=9 and closest<=16 and site.base.distance_to(site.road)<=16)
			rd.king_roads.reverse()
			assert(huts.find_site(gen,cell,rd)==site)
	print('seed=',SEED,' eligible=',eligible,' found=',found)
	if kinds.size()!=2 or eligible>22:
		print('FAIL seeded variety: ',kinds)
		quit(1)
		return
	print('WAYSIDE_HUTS_SURVEY_OK')
	quit()

func occupied_clearing(cell:Vector2i,rd:Dictionary,site:Dictionary) -> bool:
	var w := preload('res://tests/road_folk_generated.gd').Land.new()
	w._cfg_seed = SEED
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	var live := preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	live.set_physics_process(false)
	w.regions[cell] = rd
	var huts = live.wayside_huts
	var base:Vector3 = site.base
	live.decor.records['placed'] = [519,base.x,base.y,base.z,0.0]
	huts.tick(live,site.road)
	assert(huts.active.is_empty() and huts.candidates[cell].site==site)
	live.decor.records.erase('placed')
	# Feet in the plinth, then a capsule grazing the outside of a wall.
	for feet in [base,base+Vector3(2.65,1,0)]:
		live.clock += 1
		huts.tick(live,feet)
		if huts.active.has(cell):
			print('FAIL hut remounted through player at ',feet)
			w.free()
			return false
	live.clock += 1
	huts.tick(live,site.road)
	assert(huts.active[cell].base==base,'did not retry after player left')
	var house = huts.active[cell].house
	live.clock += 1
	huts.tick(live,base+Vector3.UP)
	assert(huts.active[cell].house==house,'entering the hut removed it')
	w.free()
	return true
