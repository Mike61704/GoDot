extends SceneTree
## Walk from a real road to the hearth and back, on actual mesher collision.
const Live = preload('res://scripts/living_world.gd')
const Land = preload('res://tests/road_folk_generated.gd').Land
class World extends Land:
	var _edit_counter := 0

func _initialize(): run.call_deferred()

func run():
	assert(await visit(1337,Vector2i(-3,2),'woodcutter'))
	assert(await visit(1234,Vector2i.ZERO,'wayhouse'))
	print('WAYSIDE_HUTS_WALK_OK')
	quit()

func visit(seed_id:int,cell:Vector2i,tag:String):
	var w := World.new()
	w._cfg_seed = seed_id
	root.add_child(w)
	w.player.free()
	w.player = preload('res://scenes/player.tscn').instantiate()
	w.player.external_drive = true
	w.add_child(w.player)
	w.add_child(w._inventory)
	var live := Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	live.get_node('Status').hide()
	var huts = live.wayside_huts
	var rd := WorldGen.generate_region(w._cfg_seed,cell.x,cell.y)
	w.regions[cell] = rd
	var site := huts.find_site(live.gen,cell,rd)
	assert(not site.is_empty())
	var player = w.player
	player.position = site.road+Vector3.UP*.86
	live._physics_process(1.0/60)
	assert(huts.active.has(cell))
	var marker:Array = live.wayfinder.book.places['wayhouse/'+str(cell)]
	assert(marker==[site.base.x,site.base.z,'wayhouse',site.title])
	var house:Node3D = huts.active[cell].house
	assert(house.global_position==site.base and huts.active[cell].title.length()<=22)
	assert(house.find_child('FireSource',true,false)!=null)
	# Check weather using the production parent without starting another stream.
	var room := preload('res://tests/rain_shelter.gd').Room.new()
	root.add_child(room)
	var weather := WorldRoot.Weather.new()
	room.add_child(weather)
	room._living = live
	var inside := house.to_global(Vector3(0,2.5,0))
	assert(weather.sheltered(inside,w.regions),'rain leaks through '+tag)
	assert(not weather.sheltered(inside+Vector3.UP*9,w.regions))
	assert(not live.homes.values().has(house))
	place_ground(w,rd,site,cell)
	await physics_frame
	await physics_frame
	assert(not live.clear_body(house.to_global(Vector3(2.3,1,0)),.28))
	assert(live.clear_body(site.road,.28))
	await capture(w,house,tag)
	for dir in [1,-1]:
		var reached := false
		for step in 240:
			await physics_frame
			player.move_and_turn(1.0/60,Vector2(0,dir),site.yaw,0,false)
			var p := house.to_local(player.position)
			if (dir==1 and p.z<0 and p.y>1.8) or (dir==-1 and p.z>=site.base.distance_to(site.road)-.15 and p.y<.9):
				reached = true
				break
		print('seed=',w._cfg_seed,' ',site,' dir=',dir,' capsule=',house.to_local(player.position))
		assert(reached)
	w.regions.erase(cell)
	huts.tick(live,site.road)
	await process_frame
	assert(huts.active.is_empty() and not is_instance_valid(house) and get_nodes_in_group('open_fire_source').is_empty())
	assert(not weather.sheltered(inside,{cell:rd}),'streamed-out roof still blocks rain')
	room._living = null
	room.free()
	# Old regions and loading placeholders must not suspend, synthesize or retain sites.
	w.regions[cell] = null
	live.clock += 1
	huts.tick(live,site.road)
	w.regions[cell] = {king_roads=[]}
	live.clock += 1
	huts.tick(live,site.road)
	assert(huts.candidates.is_empty() and huts.active.is_empty())
	var file := 'user://wayside_huts.gdr'
	assert(RegionIO.save_region(file,rd)==OK)
	var restored := RegionIO.load_region(file)
	w.regions[cell] = restored
	assert(huts.find_site(live.gen,cell,restored)==site)
	var q:Vector3 = site.base
	live.decor.records['placed'] = [519,q.x,q.y,q.z,0.0]
	live.clock += 1
	huts.tick(live,site.road)
	assert(huts.active.is_empty(),'overlap with saved furniture')
	live.decor.records.erase('placed')
	WorldGen.set_block(restored,floori(q.x)&255,int(q.y)+1,floori(q.z)&255,Blocks.Id.BRICK)
	live.clock += 1
	huts.tick(live,site.road)
	assert(huts.active.is_empty(),'cached site covered a player wall')
	# Reload the edited region. Do not move an already discovered hut away
	# from its persisted map pin, or resurrect it on the player build.
	assert(RegionIO.save_region(file,restored)==OK)
	w.regions[cell] = RegionIO.load_region(file)
	live.clock += 1
	huts.tick(live,q)
	assert(huts.active.is_empty(),'discovered hut moved after an edit')
	w.regions[cell] = rd
	live.clock += 1
	huts.tick(live,site.road)
	assert(huts.active[cell].base==q)
	huts.tick(live,q+Vector3.RIGHT*110)
	assert(huts.active.is_empty())
	w.free()
	return true

func place_ground(w,rd,site,cell):
	var origin := Vector3(cell.x*256,0,cell.y*256)
	var chunk := Vector3i((site.base-origin).floor())/16
	var render := DisplayServer.get_name()!='headless'
	var radius := 2 if render else 1
	for x in range(maxi(0,chunk.x-radius),mini(16,chunk.x+radius+1)):
		for z in range(maxi(0,chunk.z-radius),mini(16,chunk.z+radius+1)):
			for y in range(chunk.y-1,chunk.y+2):
				var at := origin+Vector3(x,y,z)*16
				if render:
					var part := MeshInstance3D.new()
					part.mesh = Mesher.build_chunk_mesh(rd,x,y,z)
					part.position = at
					w.add_child(part)
				var a:Array = Mesher.build_chunk_arrays(rd,x,y,z)[0]
				if a.is_empty(): continue
				var body := StaticBody3D.new()
				var col := CollisionShape3D.new()
				col.shape = WorldRoot._collide(a[Mesh.ARRAY_VERTEX],a[Mesh.ARRAY_NORMAL],a[Mesh.ARRAY_INDEX])
				body.add_child(col)
				body.position = at
				w.add_child(body)

func capture(w,house,tag:String):
	if DisplayServer.get_name()=='headless': return
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43,32,0)
	sun.shadow_enabled = true
	house.add_child(sun)
	var eye := Camera3D.new()
	w.add_child(eye)
	eye.make_current()
	eye.environment = Environment.new()
	eye.environment.background_mode = Environment.BG_COLOR
	eye.environment.background_color = Color('a9d9ff')
	eye.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	eye.environment.ambient_light_energy = .5
	eye.environment.ambient_light_color = Color.WHITE
	for inside in [false,true]:
		eye.fov = 78 if inside else 53
		eye.position = house.to_global(Vector3(0,2.56,2.35) if inside else Vector3(-4,1.6,11))
		eye.look_at(house.to_global(Vector3(0,1.96,-1) if inside else Vector3(0,2.85,0)))
		for i in 4: await RenderingServer.frame_post_draw
		var file := 'user://'+tag+('_inside' if inside else '_outside')+'.png'
		print(ProjectSettings.globalize_path(file))
		assert(root.get_texture().get_image().save_png(file)==OK)
