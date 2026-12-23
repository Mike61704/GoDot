extends SceneTree

const B = Blocks.Id
const Flow = preload("res://scripts/water_flow.gd")
const DIRECTIONS = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
var failures := 0

# Same junction and dry seam; move only the intervening channel. Even one SEA
# pixel on the shoulder must veto the apparent single-column pass.
class Basin extends WorldGen:
	var width := 10
	var shore := false
	var gap := 0
	var pass_x := 128
	var cliff := false
	var bar := false
	func landscape(x:int,z:int) -> Vector2i:
		if cliff and z<=18: return Vector2i(127,Biome.FOOTHILLS)
		if bar and z==29: return Vector2i(89,Biome.COAST)
		if z>=24 and z<24+width and absi(x-pass_x)>=gap:
			return Vector2i(84,Biome.SEA if shore else Biome.RIVER)
		return Vector2i(97,Biome.MEADOW)

# A short way around the east headland crosses the straight gate approach.
# The longer western way reaches the same seam without doubling back.
class Headland extends WorldGen:
	func landscape(x:int,z:int) -> Vector2i:
		var inlet := x>=94 and x<=141 and z>=(157 if x>=135 else 164) and z<=173
		if inlet or (x>=135 and z>=208):
			return Vector2i(84,Biome.SEA)
		return Vector2i(97,Biome.MEADOW)

func _gate_detour():
	var gen := Headland.new()
	gen._setup(1337)
	var town := {"center":Vector3i(131,97,126),"town":false,"hamlet":true,"expansion":true}
	var survey := preload("res://scripts/king_roads_plan.gd").new()
	var arms := survey.survey(gen,Vector2i.ZERO,town,{})
	check(arms.has(Vector2i.DOWN),"lost the dry route around the headland")
	if not arms.has(Vector2i.DOWN): return
	var path:Array[Vector2i] = arms[Vector2i.DOWN].path
	check(path[-1]==Vector2i(128,255),"detour missed the southern seam")
	var seen := {}
	for i in path.size():
		var p := path[i]
		if i<=24: check(p==Vector2i(131,136+i),"detour cut the gate approach")
		if i: check((p-path[i-1]).length_squared() in [1,2],"disconnected gate detour")
		if p.y==168: check(p.x<94,"detour missed the dry western passage")
		if seen.has(p):
			check(false,"%d-point detour revisits %s at %d and %d"%[path.size(),p,seen[p],i])
		seen[p] = i

func _north(gen:Basin) -> Dictionary:
	var survey := preload("res://scripts/king_roads_plan.gd").new()
	return survey.survey(gen,Vector2i.ZERO,{},{}).get(Vector2i.UP,{})

func _barriers():
	var gen := Basin.new()
	gen._setup(1337)
	check(_north(gen).has("span"),"narrow bounded stream should be bridgeable")
	gen.cliff = true
	check(_north(gen).is_empty(),"short bank cannot meet a cliff-high seam at one-block grade")
	gen.cliff = false
	gen.bar = true
	check(_north(gen).is_empty(),"two channels separated by land cannot share one deck")
	gen.bar = false
	gen.pass_x = 144
	gen.gap = 6
	var detour := _north(gen)
	check(not detour.is_empty() and not detour.has("span"),"prefer a dry detour")
	gen.pass_x = 128
	gen.gap = 0
	gen.width = 32
	check(_north(gen).is_empty(),"broad water must stop a route even with a dry seam")
	gen.width = 6
	gen.shore = true
	gen.gap = 1
	check(_north(gen).is_empty(),"one dry column is not enough for a three-wide shore road")
	gen.gap = 2
	check(not _north(gen).is_empty(),"full width dry land blocked")

func check(ok:bool, message:String) -> void:
	if not ok:
		if failures < 10: print("FAIL ", message)
		failures += 1

func _initialize():
	_barriers()
	_gate_detour()
	var gen := WorldGen.new()
	gen._setup(1337)
	var home := WorldGen.generate_region(1337,0,0)
	var south := Vector3.INF
	var gates := {Vector2i.UP:Vector2i(128,69),Vector2i.DOWN:Vector2i(128,156),
		Vector2i.LEFT:Vector2i(92,128),Vector2i.RIGHT:Vector2i(156,94)}
	for road:PackedVector3Array in home.king_roads:
		var end := road[-1]
		var d := Vector2i(int(end.x==255.5)-int(end.x==.5),int(end.z==255.5)-int(end.z==.5))
		check(gates.get(d)==Vector2i(floori(road[0].x),floori(road[0].z)),"street entrance")
		if d==Vector2i.DOWN: south = end
		print("road ",road[0]," -> ",end," points=",road.size())
	check(south.is_finite(),"lost the southern road from the starter castle")
	var rd := WorldGen.generate_region(1337,0,1)
	var routes:Array = rd.king_roads
	var bridge := Vector3i.ZERO
	var water := 0
	var piers := 0
	var rails := 0
	var joined := false
	for i in routes.size():
		var road:PackedVector3Array = routes[i]
		if road[-1]==south+Vector3.BACK: joined = true
		for j in road.size():
			var p := Vector3i(road[j].floor())-Vector3i(0,0,256)
			check(road[j]==Vector3(p)+Vector3(.5,0,256.5),"feet center")
			if j:
				var delta:Vector3 = (road[j]-road[j-1]).abs()
				check(maxf(delta.x,delta.z)==1 and delta.y<=1,"unrideable step %s at %s"%[delta,p])
			check(WorldGen.block_at(rd,p.x,p.y-1,p.z) in [B.GRAVEL,B.PLANKS],"no road at %s"%p)
			for dy in 4: check(WorldGen.block_at(rd,p.x,p.y+dy,p.z)==B.AIR,"lack of clearance at %s"%p)
			var sample := gen.landscape(p.x,p.z+256)
			if sample.x<WorldGen.SEA_LEVEL:
				water += 1
				bridge = p
				if water==1: print("crossing ",road[j]," route=",i," at ",j)
				check(WorldGen.block_at(rd,p.x,p.y-1,p.z)==B.PLANKS,"road dams water at %s"%p)
				check(WorldGen.block_at(rd,p.x,WorldGen.SEA_LEVEL,p.z)==B.WATER,"missing channel")
				check(WorldGen.block_at(rd,p.x,WorldGen.SEA_LEVEL+1,p.z)==B.AIR,"underdeck clearance")
				for d:Vector2i in DIRECTIONS:
					var q := Vector2i(p.x,p.z)+d*2
					if WorldGen.block_at(rd,q.x,p.y,q.y) in [B.HEWN_OAK,B.LOG]:
						rails += 1
						if WorldGen.block_at(rd,q.x,WorldGen.SEA_LEVEL,q.y)==B.LOG: piers += 1
	print("water=",water," rails=",rails," piers=",piers)
	check(joined,"unmatched southern gate")
	check(water>=3 and rails>0 and piers>0,"unsupported crossing")
	if water and not routes.is_empty(): _reload(rd,routes,bridge)
	if not failures: print("KING_ROADS_OK")
	quit(int(failures>0))

func _reload(rd:Dictionary,routes:Array,bridge:Vector3i):
	var path := "user://roads.gdr"
	var p := Vector3i(routes[0][-8].floor())-Vector3i(0,0,256)
	WorldGen.set_block(rd,p.x,p.y-1,p.z,B.AIR)
	WorldGen.set_block(rd,p.x,p.y,p.z,B.BRICK)
	WorldGen.set_block(rd,bridge.x,bridge.y-1,bridge.z,B.AIR)
	var flow := Flow.new()
	var water := Vector3i(bridge.x,WorldGen.SEA_LEVEL,bridge.z+256)
	flow.levels[water] = 4
	check(flow.save_region(path,Vector2i.DOWN,rd),"write road edit and flow trailer")
	var loaded := RegionIO.load_region(path)
	var restored := Flow.new()
	restored.restore(path,Vector2i.DOWN,loaded)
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
	restored.restore(path,Vector2i.DOWN,loaded)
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
