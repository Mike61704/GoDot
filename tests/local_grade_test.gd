extends SceneTree

const Grade = preload('res://scripts/local_grade.gd')
const Sites = preload('res://scripts/realm_sites.gd')
const Border = preload('res://scripts/borderlands.gd')
const Homes = preload('res://scripts/village_homes.gd')
const B = Blocks.Id
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool, message:String):
	if not ok:
		failures += 1
		print('FAIL ',message)

const CASES = [[501337,21,-32],[501337,39,-32],[1337,-12,-32],[1337,-23,-32]]

func run():
	protected_cells()
	for spec in CASES:
		var gen := WorldGen.new()
		gen._setup(spec[0])
		var plan:Dictionary = Sites.plan(gen,spec[1],spec[2])
		var rd := WorldGen.generate_region(spec[0],spec[1],spec[2])
		var c:Vector3i = plan.center
		check(plan.get('expansion',false) and not plan.get('city',false),'wrong site version')
		var hamlet:bool = plan.get('hamlet',false)
		var village := Homes.new()
		village.position = Vector3(c)+Vector3(.5,1,.5)
		root.add_child(village)
		if hamlet: Border.dress_hamlet(village,plan)
		else:
			village.build()
			Border.dress_town(village,plan)
		var world := WorldRoot.new()
		world.rd = rd
		var before := village.get_child_count()
		Grade.dress(village,world,plan)
		Grade.dress(village,world,plan)
		var modules := village.get_child_count()-before
		# Towns also have three intact lanes of nine rises at the east crypt.
		var expected := 0 if hamlet else 3*9
		var roads := [Vector2i(0,-10),Vector2i(0,10),Vector2i(-11,0),Vector2i(11,0)] if hamlet else [Vector2i(0,-51),Vector2i(0,17),Vector2i(-25,0),Vector2i(-28,-34),Vector2i(28,-34)]
		var terrain := StaticBody3D.new()
		root.add_child(terrain)
		var chunks := {}
		var routes := []
		print(spec,' center=',c)
		for p:Vector2i in roads:
			var d := Vector2i(signi(p.x),0) if p.x else Vector2i(0,signi(p.y))
			var profile := []
			for i in range(-1,Grade.LIMIT+1):
				var q := Vector2i(c.x,c.z)+p+d*i
				var j := q.x+256*q.y
				var h:int = rd.heightmap[j]
				if i>0 and (rd.blocks[(j<<8)+h]!=B.GRAVEL or rd.blocks[(j<<8)+h-1]!=B.COBBLESTONE): break
				profile.append(h-c.y)
				if i>0:
					check(absi(profile[-1]-profile[-2])<=1,'cliff')
					if profile[-1]!=profile[-2]: expected += 3
					for lane in [-1,1]:
						var k:int = j+lane*(d.y-256*d.x)
						check(rd.heightmap[k]==h and rd.blocks[(k<<8)+h]==B.GRAVEL,'uneven approach')
				for lane in [-1,0,1]:
					var cell := q+Vector2i(d.y,-d.x)*int(lane)
					chunks[Vector2i(cell.x>>4,cell.y>>4)] = true
			print(p,' ',profile)
			check(profile.size()>=14,'short road')
			for lane in [-1,0,1]:
				var offset := Vector2i(d.y,-d.x)*int(lane)
				routes.append([p-d+offset,p+d*(profile.size()-2)+offset])
		check(modules==expected,'missing or duplicate stairs')
		var render := DisplayServer.get_name()!='headless'
		if render:
			for x in range(-2,3):
				for z in range(-2,3): chunks[Vector2i(c.x>>4,c.z>>4)+Vector2i(x,z)] = true
		for chunk:Vector2i in chunks:
			var g := WorldRoot.build_column_geometry(rd,chunk.x,chunk.y)
			var shape := CollisionShape3D.new()
			shape.shape = g.shape
			terrain.add_child(shape)
			if render:
				var mesh := MeshInstance3D.new()
				mesh.mesh = g.mesh
				terrain.add_child(mesh)
		if render: await capture(village,spec)
		else: await walk(village,rd,routes)
		terrain.free()
		village.free()
		world.free()
	if not failures: print('LOCAL_GRADE_OK')
	quit(int(failures>0))

func capture(village,spec):
	var camera := Camera3D.new()
	root.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-30,0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color('adcfea')
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color('e2edff')
	env.ambient_light_energy = .72
	camera.environment = env
	var z := 10 if spec in [CASES[0],CASES[2]] else 17
	camera.position = village.position+Vector3(5,6,z+13)
	if spec==CASES[3]: camera.position = village.position+Vector3(1,2.3,z-3)
	camera.look_at(village.position+Vector3(0,1 if spec==CASES[3] else 0,z+4))
	for frame in 4: await RenderingServer.frame_post_draw
	var path := 'user://graded_%s_%s.png'%[spec[0],spec[1]]
	check(root.get_texture().get_image().save_png(path)==OK,'capture')
	print(ProjectSettings.globalize_path(path))
	sun.free()
	camera.free()

func walk(village,rd,routes):
	var player = preload('res://scenes/player.tscn').instantiate()
	player.external_drive = true
	village.add_child(player)
	for pair in routes:
		var start:Vector2i = pair[0]
		player.position = Vector3(start.x,.86,start.y)
		player.velocity = Vector3.ZERO
		for end:Vector2i in [pair[1],start]:
			var x := floori(village.position.x)+end.x
			var z := floori(village.position.z)+end.y
			var h:int = rd.heightmap[x+256*z]
			for frame in 480:
				await physics_frame
				var delta := Vector2(end.x-player.position.x,player.position.z-end.y)
				if delta.length()<.12 and absf(player.global_position.y-h-1.85)<.15: break
				player.move_and_turn(1.0/60,delta.normalized() if delta.length()>.1 else Vector2.ZERO,0,0)
			check(player.position.distance_to(Vector3(end.x,h+1.85-village.position.y,end.y))<.25,'capsule stopped at %s heading %s'%[player.position,end])
	print('capsule round trips=',routes.size())

func protected_cells():
	var site = preload('res://tests/settlement_variety.gd').fixture()
	for x in range(-2,3):
		for z in range(10,43): site.put(x,0,z,B.GRAVEL if z in [10,17] else B.GRASS)
	var first:int = ((site.center.x+256*(site.center.z+11))<<8)+site.center.y
	for layout in [{'hamlet':true},{'town':true,'prototype':true,'expansion':true},{'town':true,'city':true,'expansion':true}]:
		Grade.apply(site,layout)
		check(site.blocks[first]==B.GRASS and site.blocks[first+7*65536]==B.GRASS,'graded legacy or reserved site')
	site.put(1,0,15,B.WATER)
	site.put(-2,1,12,B.HEWN_OAK)
	Grade.apply(site,{'hamlet':true,'expansion':true})
	check(site.blocks[first]==B.GRAVEL,'missing landing')
	check(site.blocks[first+4*65536+256]==B.WATER,'buried water')
	check(site.blocks[first+65536-512+1]==B.HEWN_OAK,'erased structure')
