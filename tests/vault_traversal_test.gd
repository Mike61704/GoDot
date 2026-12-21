extends SceneTree

const Vault = preload("res://scripts/deep_vault.gd")
const SEED := 5531

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	legacy_roundtrip()
	var gen := WorldGen.new()
	gen._setup(SEED)
	var p := Vault.plan(gen,-5,1)
	var region := WorldGen.generate_region(SEED,-5,1)
	assert(region.vault_version==Vault.GEOMETRY_VERSION)
	var save := "user://vault_traversal_fresh.gdr"
	var err := RegionIO.save_region(save,region)
	assert(err==OK)
	region = RegionIO.load_region(save)
	assert(Vault.plan(gen,-5,1,region.vault_version)==p)
	var gaps := []
	for link in p.get("shortcuts",[]):
		assert(Vault.Traversal.intact(region,link))
		assert(not p.links.has([link[0],link[1]]) and not p.links.has([link[1],link[0]]))
		var mid:Vector3i = (link[0]+link[1])/2
		if WorldGen.block_at(region,mid.x,mid.y-1,mid.z)==Blocks.Id.AIR:
			gaps.append(link)
	print("Entry ",p.entry," broken crossings ",gaps)
	if gaps.size()<3 or p.shortcuts.size()<=gaps.size():
		push_error("No choice of broken crossings")
		quit(1)
		return
	var legacy := Vault.plan(gen,-5,1,1)
	var crossing_era := Vault.plan(gen,-5,1,2)
	for key in legacy: assert(crossing_era[key]==legacy[key])
	assert(p.entry==legacy.entry and p.rooms!=legacy.rooms)
	var bends := 0
	for link in p.links:
		var mid:Vector3i = (link[0]+link[1])/2
		if Blocks.is_solid(WorldGen.block_at(region,mid.x,mid.y,mid.z)): bends+=1
	if bends<3:
		push_error("Every passage still has a straight sight line")
		quit(1)
		return
	var stage := Node3D.new()
	root.add_child(stage)
	Vault.dress(stage,p,region)
	assert(stage.has_node("Crossing0"))
	var chunks := {}
	for edge in p.shortcuts.slice(0,2):
		var mid:Vector3i = (edge[0]+edge[1])/2
		for x in range((mid.x-15)>>4,((mid.x+15)>>4)+1):
			for z in range((mid.z-7)>>4,((mid.z+7)>>4)+1):
				for y in range((mid.y-2)>>4,((mid.y+6)>>4)+1):
					var chunk := Vector3i(x,y,z)
					if chunks.has(chunk): continue
					chunks[chunk] = true
					var mi := MeshInstance3D.new()
					mi.mesh = Mesher.build_chunk_mesh(region,x,y,z)
					mi.position = Vector3(chunk)*16
					stage.add_child(mi)
					if mi.mesh.get_surface_count(): mi.create_trimesh_collision()
		await cross(stage,edge)
	stage.free()
	print("VAULT_TRAVERSAL_OK bends=",bends)
	quit()

func cross(stage:Node3D,edge:Array) -> void:
	var m := Vector3((edge[0]+edge[1])/2)+Vector3(.5,0,.5)
	var d := Vector3(edge[1]-edge[0]).normalized()
	var s := Vector3(d.z,0,d.x)
	var player = preload("res://scenes/player.tscn").instantiate()
	player.external_drive = true
	stage.add_child(player)
	if edge[2]==1:
		player.position = m-d*4-s+Vector3.UP*.9
		await view(stage,m-d*4-s+Vector3.UP*1.6,m-d-s,"slalom")
		for target in [m-s,m+s,m+d*4+s,m+s,m-s,m-d*4-s]:
			await walk(player,target,false)
			assert(absf(player.position.y-m.y-.85)<.03)
		print("Slalom both ways ",m)
	else:
		player.position = m-d*4+Vector3.UP*.9
		await walk(player,m-d*3.6,false)
		await view(stage,m-d*2+Vector3.UP*2.6,m+d*.5,"breach")
		for n in [-1,2,-1]:
			await walk(player,m+d*n,true)
			assert(absf(player.position.y-m.y-1.85)<.03)
		print("Deck, outward jump, return jump ",m)
		await walk(player,m+d*.5,false)
		assert(absf(player.position.y-m.y+.15)<.03)
		await walk(player,m+d*.5+s,true)
		assert(absf(player.position.y-m.y-.85)<.03)
		await walk(player,m+d*2+s,true)
		assert(absf(player.position.y-m.y-1.85)<.03)
		print("Miss, escape shelf, far deck ",player.position)
	player.free()

func walk(player,target:Vector3,jump:bool) -> void:
	for tick in 90:
		await physics_frame
		var delta:Vector3 = target-player.position
		var dir := Vector2(delta.x,-delta.z)
		if dir.length()<.07: dir = Vector2.ZERO
		player.move_and_turn(1.0/60,dir.normalized(),0,0,jump and tick==0)
		if tick>5 and dir.is_zero_approx() and player.is_on_floor(): return
	assert(false,"Blocked at %s toward %s"%[player.position,target])

func legacy_roundtrip() -> void:
	var gen := WorldGen.new()
	gen._setup(1234)
	var old := Vault.plan(gen,0,0,1)
	var fresh := Vault.plan(gen,0,0)
	for key in old: assert(old[key]==fresh[key])
	var blocks := PackedByteArray()
	blocks.resize(1<<24)
	blocks.fill(Blocks.Id.STONE)
	var hm := PackedByteArray()
	hm.resize(1<<16)
	hm.fill(old.entry.y)
	Vault.build(old,blocks,hm)
	var m:Vector3i = old.marker
	blocks[m.y+(m.x<<8)+(m.z<<16)] = Blocks.Id.AIR
	var path := "user://vault_traversal_fixture.gdr"
	var err := RegionIO.save_region(path,{"blocks":blocks,"heightmap":hm,"size":256,
		"height":256,"seed":1234,"rx":0,"rz":0,"sea":80,"sites53":true})
	assert(err==OK)
	var loaded := RegionIO.load_region(path)
	assert(loaded.sites53 and loaded.vault_version==1 and loaded.blocks==blocks)
	assert(Vault.plan(gen,0,0,loaded.vault_version)==old)
	var edge:Array = fresh.shortcuts[0]
	var mid:Vector3i = (edge[0]+edge[1])/2
	assert(Blocks.is_solid(WorldGen.block_at(loaded,mid.x,mid.y-1,mid.z)))
	var stage := Node3D.new()
	Vault.dress(stage,fresh,loaded)
	assert(not stage.has_node("Crossing0"))
	stage.free()
	print("1234 legacy edited terrain retained; new crossing ",edge)

func view(stage:Node3D,at:Vector3,target:Vector3,label:String) -> void:
	if DisplayServer.get_name()=="headless": return
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.current = true
	cam.position = at
	cam.look_at(target)
	for frame in 5: await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://traversal_"+label+".png"
	var result := root.get_texture().get_image().save_png(path)
	print(ProjectSettings.globalize_path(path)," ",result)
	cam.free()
