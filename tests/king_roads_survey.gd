extends SceneTree

const B = Blocks.Id
const Sites = preload("res://scripts/realm_sites.gd")
const Vault = preload("res://scripts/deep_vault.gd")
const Witch = preload("res://scripts/wood_witch.gd")
const DIRS = [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]
var failures := 0
var seams := 0
var rivers := 0
var total := 0
var ends := {}
var sea := 0
var widest := 0
var crossings := 0
var roads := 0
var terrain_ms := 0
var max_deck := 0
var omitted := 0
var signed_join := false

func check(ok:bool,message:String):
	if ok: return
	if failures<15: print("FAIL ",message)
	failures += 1

func _initialize():
	var started := Time.get_ticks_msec()
	for key in [1337,1234,72039]:
		for z in range(-1,2):
			for x in range(-1,2): survey(key,Vector2i(x,z))
	for spec in [[1234,-3,-4],[501337,21,-32],[501337,39,-32],[1337,-12,-32],[72039,-1,-2]]:
		survey(spec[0],Vector2i(spec[1],spec[2]))
	# Natural ruin with its west arch one block behind the original street edge.
	survey(72039,Vector2i(-16,-15))
	for cell:Vector3i in ends:
		for d:Vector2i in [Vector2i.RIGHT,Vector2i.DOWN]:
			var neighbor := cell+Vector3i(d.x,d.y,0)
			if not ends.has(neighbor): continue
			check(ends[cell].has(d)==ends[neighbor].has(-d),"orphan seam %s %s"%[cell,d])
			if not ends[cell].has(d): omitted += 1
			if ends[cell].has(d) and ends[neighbor].has(-d):
				seams += 1
				if cell.x<0 or cell.y<0: signed_join = true
				check(ends[cell][d]+Vector3(d.x,0,d.y)==ends[neighbor][-d],"unequal seam %s"%cell)
	print("ROAD_METRICS roads=",roads," points=",total," sea_tracks=",sea," river_runs=",crossings," river_points=",rivers," longest=",widest," deck=",max_deck," omitted=",omitted," gen_ms=",terrain_ms)
	check(sea==0 and widest<=26,"highway runs through open water")
	check(signed_join and seams>=8 and omitted>0 and crossings>=3,"need real joins, omissions and natural crossings")
	check(roads>=30 and total>3500,"no useful regional network")
	if not failures: print("KING_ROADS_SURVEY_OK seams=",seams," rivers=",rivers," points=",total," elapsed_ms=",Time.get_ticks_msec()-started)
	quit(int(failures>0))

func survey(key:int,cell:Vector2i):
	var gen := WorldGen.new()
	gen._setup(key)
	var town := Sites.plan(gen,cell.x,cell.y)
	var vault := Vault.plan(gen,cell.x,cell.y)
	var tick := Time.get_ticks_msec()
	var rd := WorldGen.generate_region(key,cell.x,cell.y)
	terrain_ms += Time.get_ticks_msec()-tick
	var witch := Witch.new().find_site(gen,cell,rd)
	if key==1234 and cell==Vector2i(-3,-4): check(witch==Vector3(-713.5,102,-813.5),"witch displaced")
	var paths:Array = rd.king_roads
	if key==1234 and cell==Vector2i.DOWN:
		var repeat := WorldGen.generate_region(key,cell.x,cell.y)
		check(repeat.king_roads==paths and repeat.blocks==rd.blocks,"generation order or nondeterminism")
	check(paths.size()<=4,"too many roads at %s"%cell)
	if town.is_empty(): check(paths.size()!=1,"unmatched wilderness road at %s"%cell)
	roads += paths.size()
	if key==72039:
		var file := "user://signed-road.gdr"
		check(RegionIO.save_region(file,rd)==OK,"write signed routes")
		check(RegionIO.load_region(file).get("king_roads",[])==paths,"signed route restore")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	ends[Vector3i(cell.x,cell.y,key)] = {}
	var count := 0
	var spokes := {}
	var prev := -1
	for i in paths.size():
		var route:PackedVector3Array = paths[i]
		check(route.size()>=2 and route.size()<=255,"empty or unbounded branch")
		if route.size()<2: continue
		spokes[route[1]] = true
		var end := Vector2i(floori(route[-1].x),floori(route[-1].z))-cell*256
		var d := Vector2i(int(end.x==255)-int(end.x==0),int(end.y==255)-int(end.y==0))
		check(DIRS.find(d)>prev,"invalid seam direction or order %s"%end)
		prev = DIRS.find(d)
		for lane in range(-1,2):
			var landing := end+Vector2i(d.y,-d.x)*lane
			check(rd.heightmap[landing.x+256*landing.y]==route[-1].y-1,"uneven seam")
		var seam := Vector3i(cell.x,cell.y,key)
		check(not ends[seam].has(d),"duplicate crossing")
		ends[seam][d] = route[-1]
		var run := 0
		var deck := 0
		var way := Vector3.ZERO
		var visited := {}
		if town.is_empty(): check(route[0]==paths[0][0],"broken junction")
		else: check(route[0].y==town.center.y+1,"raised town approach at %s"%route[0])
		for j in route.size():
			total += 1
			var point := route[j]
			var p := Vector2i(floori(point.x),floori(point.z))-cell*256
			check(point==point.floor()+Vector3(.5,0,.5),"off-center feet")
			check(not visited.has(p),"backtrack at %s"%point)
			visited[p] = true
			if j:
				var delta := (point-route[j-1]).abs()
				check(maxf(delta.x,delta.z)==1 and delta.y<=1,"grade or duplicate at %s"%point)
			if not vault.is_empty():
				var v:Vector3i = vault.entry
				check(not Rect2i(v.x-29,v.z-16,59,118).grow(1).has_point(p),"vault overlap %s"%point)
			if witch.is_finite(): check(Vector2(point.x,point.z).distance_to(Vector2(witch.x,witch.z))>8,"witch")
			if WorldGen.block_at(rd,p.x,point.y-1,p.y)==B.PLANKS:
				check(j>0 and j+1<route.size(),"bridge ends without a bank")
				if not deck: way = point-route[j-1]
				check(way.length_squared()==1 and point-route[j-1]==way,"turn or gap on bridge %s"%point)
				deck += 1
				max_deck = maxi(max_deck,deck)
			if rd.biomes[p.x+p.y*256]==WorldGen.Biome.RIVER:
				check(WorldGen.block_at(rd,p.x,88,p.y)==B.WATER,"channel blocked")
				if not run:
					crossings += 1
					print("river seed=",key," cell=",cell," dir=",d," index=",j," at=",point)
				run += 1
				widest = maxi(run,widest)
				count += 1
				check(WorldGen.block_at(rd,p.x,point.y-1,p.y)==B.PLANKS,"river deck")
			else: run = 0
			for dx in range(-1,2):
				for dz in range(-1,2):
					var q := p+Vector2i(dx,dz)
					if not Rect2i(0,0,256,256).has_point(q): continue
					if rd.biomes[q.x+q.y*256]==WorldGen.Biome.SEA: sea += 1
					if rd.biomes[q.x+q.y*256]==WorldGen.Biome.RIVER:
						check(WorldGen.block_at(rd,q.x,88,q.y)==B.WATER and WorldGen.block_at(rd,q.x,92,q.y)==B.PLANKS,"river shoulder blocked")
					var y:int = rd.heightmap[q.x+q.y*256]
					check(absf(y-point.y+1)<=1 and WorldGen.block_at(rd,q.x,y,q.y) in [B.PLANKS,B.GRAVEL],"wheel track %s at %s"%[q,point])
					for dy in range(1,5): check(WorldGen.block_at(rd,q.x,y+dy,q.y)==B.AIR,"clearance %s"%point)
		check(deck<=26,"excessive timber span")
	if town.is_empty() and not paths.is_empty(): check(spokes.size()>=2,"junction has a dead tail at %s"%cell)
	rivers += count
	print("survey ",key," ",cell," roads=",paths.size()," town=",town.get("center")," vault=",vault.get("entry")," river=",count)
