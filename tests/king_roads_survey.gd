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

func check(ok:bool,message:String):
	if ok: return
	if failures<15: print("FAIL ",message)
	failures += 1

func _initialize():
	var started := Time.get_ticks_msec()
	for z in range(-1,2):
		for x in range(-1,2): survey(1337,Vector2i(x,z))
	for spec in [[1234,-3,-4],[1234,0,0],[501337,21,-32],[501337,39,-32],[1337,-12,-32],[72039,-1,-2]]:
		survey(spec[0],Vector2i(spec[1],spec[2]))
	# Natural ruin with its west arch one block behind the original street edge.
	survey(72039,Vector2i(-16,-15))
	check(seams==12 and rivers>0,"need all quadrants and a natural river crossing")
	if not failures: print("KING_ROADS_SURVEY_OK seams=",seams," rivers=",rivers," points=",total," elapsed_ms=",Time.get_ticks_msec()-started)
	quit(int(failures>0))

func survey(key:int,cell:Vector2i):
	var gen := WorldGen.new()
	gen._setup(key)
	var town := Sites.plan(gen,cell.x,cell.y)
	var vault := Vault.plan(gen,cell.x,cell.y)
	var rd := WorldGen.generate_region(key,cell.x,cell.y)
	var witch := Witch.new().find_site(gen,cell,rd)
	if key==1234 and cell==Vector2i(-3,-4): check(witch==Vector3(-713.5,102,-813.5),"witch displaced")
	var paths:Array = rd.get("king_roads",[])
	check(paths.size()==4,"missing roads at %s"%cell)
	if key==72039:
		var file := "user://signed-road.gdr"
		check(RegionIO.save_region(file,rd)==OK,"write signed routes")
		check(RegionIO.load_region(file).get("king_roads",[])==paths,"signed route restore")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	var count := 0
	for i in paths.size():
		var route:PackedVector3Array = paths[i]
		var d:Vector2i = DIRS[i]
		var seam := Vector3i(cell.x,cell.y,i)
		var other := Vector3i(cell.x+d.x,cell.y+d.y,i^1)
		if key==1337:
			if ends.has(other):
				seams += 1
				check(ends[other]==route[-1]+Vector3(d.x,0,d.y),"bad seam %s"%seam)
			ends[seam] = route[-1]
		if town.is_empty(): check(route[0]==paths[0][0],"broken junction")
		else: check(route[0].y==town.center.y+1,"raised town approach at %s"%route[0])
		for j in route.size():
			total += 1
			var point := route[j]
			var p := Vector2i(floori(point.x),floori(point.z))-cell*256
			if j:
				var delta := (point-route[j-1]).abs()
				check(maxf(delta.x,delta.z)==1 and delta.y<=1,"grade or duplicate at %s"%point)
			if not vault.is_empty():
				var v:Vector3i = vault.entry
				check(not Rect2i(v.x-29,v.z-16,59,118).has_point(p),"vault overlap %s"%point)
			if witch.is_finite(): check(Vector2(point.x,point.z).distance_to(Vector2(witch.x,witch.z))>8,"witch")
			if rd.biomes[p.x+p.y*256]==WorldGen.Biome.RIVER and WorldGen.block_at(rd,p.x,88,p.y)==B.WATER:
				if not count: print("river seed=",key," cell=",cell," road=",i," index=",j," at=",point)
				count += 1
				check(WorldGen.block_at(rd,p.x,point.y-1,p.y)==B.PLANKS,"river deck")
			for dx in range(-1,2):
				for dz in range(-1,2):
					var q := p+Vector2i(dx,dz)
					if not Rect2i(0,0,256,256).has_point(q): continue
					var y:int = rd.heightmap[q.x+q.y*256]
					check(absf(y-point.y+1)<=1 and WorldGen.block_at(rd,q.x,y,q.y) in [B.PLANKS,B.GRAVEL],"wheel track %s at %s"%[q,point])
					for dy in range(1,5): check(WorldGen.block_at(rd,q.x,y+dy,q.y)==B.AIR,"clearance %s"%point)
	rivers += count
	print("survey ",key," ",cell," town=",town," vault=",vault.get("entry")," river=",count)
