extends SceneTree

const B = Blocks.Id
const Sites = preload("res://scripts/realm_sites.gd")
const Vault = preload("res://scripts/deep_vault.gd")
const Flow = preload("res://scripts/water_flow.gd")
const DIRECTIONS = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
var failures := 0

func check(ok:bool, message:String) -> void:
	if not ok:
		if failures < 10: print("FAIL ", message)
		failures += 1

func _initialize():
	var gen := WorldGen.new()
	gen._setup(1337)
	var rd := WorldGen.generate_region(1337,0,0)
	var routes:Array = rd.get("king_roads",[])
	var bridge := Vector3i.ZERO
	var water := 0
	var piers := 0
	var rails := 0
	print("home=",Sites.plan(gen,0,0)," vault=",Vault.plan(gen,0,0).get("entry"))
	check(routes.size()==4,"four town roads must run to shared border crossings")
	for i in routes.size():
		var road:PackedVector3Array = routes[i]
		var gate:Vector2i = [Vector2i(128,69),Vector2i(128,156),Vector2i(92,128),Vector2i(156,94)][i]
		check(Vector2i(floori(road[0].x),floori(road[0].z))==gate,"street entrance")
		var end:Vector3 = road[-1]
		check([end.z,end.z,end.x,end.x][i]==[.5,255.5,.5,255.5][i],"road ends short of seam")
		print("road ",road[0]," -> ",end," points=",road.size())
		for j in road.size():
			var p:Vector3i = Vector3i(road[j].floor())
			check(road[j]==Vector3(p)+Vector3(.5,0,.5),"feet center")
			if j:
				var delta:Vector3 = (road[j]-road[j-1]).abs()
				check(maxf(delta.x,delta.z)==1 and delta.y<=1,"unrideable step %s at %s"%[delta,p])
			check(WorldGen.block_at(rd,p.x,p.y-1,p.z) in [B.GRAVEL,B.PLANKS],"no road at %s"%p)
			for dy in 4: check(WorldGen.block_at(rd,p.x,p.y+dy,p.z)==B.AIR,"lack of clearance at %s"%p)
			var sample := gen.landscape(p.x,p.z)
			if sample.x<WorldGen.SEA_LEVEL:
				water += 1
				bridge = p
				if water==1: print("crossing ",p," route=",i," at ",j)
				check(WorldGen.block_at(rd,p.x,p.y-1,p.z)==B.PLANKS,"road dams water at %s"%p)
				check(WorldGen.block_at(rd,p.x,WorldGen.SEA_LEVEL,p.z)==B.WATER,"missing channel")
				check(WorldGen.block_at(rd,p.x,WorldGen.SEA_LEVEL+1,p.z)==B.AIR,"underdeck clearance")
				for d:Vector2i in DIRECTIONS:
					var q := Vector2i(p.x,p.z)+d*2
					if WorldGen.block_at(rd,q.x,p.y,q.y) in [B.HEWN_OAK,B.LOG]:
						rails += 1
						if WorldGen.block_at(rd,q.x,WorldGen.SEA_LEVEL,q.y)==B.LOG: piers += 1
	print("water=",water," rails=",rails," piers=",piers)
	check(rails>0 and piers>0,"unsupported crossing")
	if not routes.is_empty(): _reload(rd,routes,bridge)
	if not failures: print("KING_ROADS_OK")
	quit(int(failures>0))

func _reload(rd:Dictionary,routes:Array,bridge:Vector3i):
	var path := "user://roads.gdr"
	var p := Vector3i(routes[0][15].floor())
	WorldGen.set_block(rd,p.x,p.y-1,p.z,B.AIR)
	WorldGen.set_block(rd,p.x,p.y,p.z,B.BRICK)
	WorldGen.set_block(rd,bridge.x,bridge.y-1,bridge.z,B.AIR)
	var flow := Flow.new()
	var water := Vector3i(bridge.x,WorldGen.SEA_LEVEL,bridge.z)
	flow.levels[water] = 4
	check(flow.save_region(path,Vector2i.ZERO,rd),"write road edit and flow trailer")
	var loaded := RegionIO.load_region(path)
	var restored := Flow.new()
	restored.restore(path,Vector2i.ZERO,loaded)
	check(restored.levels==flow.levels,"lost water trailer")
	check(loaded.get("king_roads",[])==routes,"lost roads after editing bridge or gravel")
	check(rd.blocks==loaded.blocks and rd.heightmap==loaded.heightmap,"lost player edit")
	var file := FileAccess.open(path,FileAccess.READ_WRITE)
	file.seek(32)
	var end := RegionIO.HEADER_SIZE+file.get_32()+file.get_32()
	file.seek(end-4)
	file.store_32(0xffffffff)
	file.close()
	loaded = RegionIO.load_region(path)
	check(loaded.get("king_roads",[]).is_empty() and loaded.blocks==rd.blocks,"damage confined to optional survey")
	restored = Flow.new()
	restored.restore(path,Vector2i.ZERO,loaded)
	check(restored.levels==flow.levels,"bad survey footer displaced water trailer")
	_check_truncated_survey(path,rd)
	rd.erase("king_roads")
	check(RegionIO.save_region(path,rd)==OK,"legacy fixture")
	loaded = RegionIO.load_region(path)
	check(loaded.get("king_roads",[]).is_empty(),"false road from legacy gravel or generation identity")
	check(rd.blocks==loaded.blocks and rd.heightmap==loaded.heightmap,"regenerated old road")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _check_truncated_survey(path:String,rd:Dictionary) -> void:
	check(RegionIO.save_region(path,rd)==OK,"write roads without a water trailer")
	var data := FileAccess.get_file_as_bytes(path)
	var table_len := data.decode_u32(data.size()-4)
	check(data[7]==1 and table_len>1 and not rd.biomes.is_empty(),"expected roads and climate")
	# Lose one footer byte, part of the last record, or the entire survey.
	for cut:int in [1,5,4+table_len]:
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_buffer(data.slice(0,data.size()-cut))
		file.close()
		var loaded := RegionIO.load_region(path)
		check(not loaded.is_empty(),"lost edited region after cutting %d survey bytes"%cut)
		if loaded.is_empty(): continue
		check(loaded.king_roads.is_empty(),"read partial survey after cutting %d bytes"%cut)
		check(loaded.blocks==rd.blocks and loaded.heightmap==rd.heightmap and loaded.biomes==rd.biomes,
			"changed terrain or climate after cutting %d survey bytes"%cut)
