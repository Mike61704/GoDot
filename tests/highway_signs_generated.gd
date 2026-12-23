extends SceneTree
## Travel surveyed roads both ways at player height, with the actual world clock,
## scene lighting, day/night transition and streaming ownership.
var w = preload("res://tests/dismantle_test.gd").Bench.new()
var live = preload("res://scripts/living_world.gd").new()
var signs = live.highway_signs
var render := DisplayServer.get_name()!="headless"
var failed := false
var photographed := {}

func _initialize(): run.call_deferred()

func check(ok:bool,message:String):
	if not ok:
		failed = true
		print("FAIL: ",message)

func tick(feet:Vector3,time:float):
	w._time = time
	w._apply_daylight()
	live.clock += .7
	signs.tick(live,feet)

func run():
	w.streaming = true
	w.scripted_drive = true
	w._cfg_seed = 1234
	w._save_base = "user://sign_trip_"+str(Time.get_ticks_usec())
	root.add_child(w)
	w._inventory = PlayerInventory.new()
	w._inventory.save_path_override = w._seed_save_dir().path_join("player_save.json")
	w.add_child(w._inventory)
	w._inventory.ensure_ready()
	w._inv_loaded = true
	w._living = live
	w._build_environment()
	w.add_child(live)
	live.set_physics_process(false)
	live.get_node("Status").hide()
	WorldRoot.worlds_ref = w.regions
	for cell:Vector2i in [Vector2i.ZERO,Vector2i(2,-1)]:
		var rd := WorldGen.generate_region(w._cfg_seed,cell.x,cell.y)
		w.regions[cell] = rd
		live.sites[cell] = live.Sites.plan(live.gen,cell.x,cell.y)
		var found := {}
		var towns := 0
		var lamps := 0
		for route in rd.king_roads:
			print("road ",route[0]," to ",route[-1])
			var journey:PackedVector3Array = route.duplicate()
			journey.reverse()
			journey.append_array(route)
			for i in range(0,journey.size(),7):
				tick(journey[i],.5)
				for post in live.find_children("HighwaySign*","Node3D",false,false):
					if post.is_queued_for_deletion(): continue
					var foot:Vector3 = post.position
					check(foot.distance_to(journey[i])<=81,"distant post still resident")
					if found.has(foot): continue
					found[foot] = true
					var nearest := INF
					var eye:Vector3
					for road in rd.king_roads:
						for j in road.size():
							var delta:Vector3 = foot-road[j]
							delta.y = 0
							if delta.length()>=nearest: continue
							nearest = delta.length()
							eye = road[mini(road.size()-1,j+3)]+Vector3.UP*1.65
					check(nearest>=3 and nearest<=4,"off road within four blocks")
					var titles := []
					for label in post.find_children("*","Label3D",true,false):
						if label.text not in titles: titles.append(label.text)
					var lamp := post.get_node_or_null("RoadLight")
					print("seed 1234 ",foot," survey distance ",nearest," ",titles," lamp=",lamp!=null)
					if "Castle town" in titles:
						check(cell==Vector2i.ZERO,"unverified castle town")
						towns += 1
					if not lamp: continue
					check(post.pane and post.pane.emission_energy_multiplier==0,"daytime glass still luminous")
					if "Castle town" in titles:
						var blade:Node3D = post.find_children("*","Label3D",true,false)[0].get_parent()
						check(absf(lamp.position.dot(blade.basis.z))>.2,"lantern cannot illuminate blade face")
					lamps += 1
					check(not lamp.visible and lamp.light_energy==0,"lamp burning at noon")
					tick(foot,0)
					check(lamp.visible and lamp.light_energy>0 and lamp.light_color.r>lamp.light_color.b,"no warm night light")
					check(post.pane and post.pane.emission_energy_multiplier>0,"dark glass at night")
					var scene := "town" if "Castle town" in titles else "fork" if titles.size()>=3 else ""
					if scene=="fork":
						for road in rd.king_roads:
							if road[0].distance_to(foot)<6: eye = road[0]+Vector3.UP*1.65
					if render and not scene.is_empty() and not photographed.has(scene):
						await photograph(rd,eye,post,scene)
						photographed[scene] = true
					tick(foot,.5)
					check(not lamp.visible,"still burning after dawn")
				await process_frame
		print("cell=",cell," sites=",found.size()," lamps=",lamps," approaches=",towns)
		if cell==Vector2i.ZERO:
			check(towns>0,"no directions back to the castle town")
			check(lamps>0 and lamps<found.size(),"occasional lanterns")
		else: check(not found.is_empty(),"no sign along negative coordinate routes")
		w.regions[cell] = null
		tick(Vector3.ZERO,0)
		await process_frame
		check(live.find_children("HighwaySign*","Node3D",false,false).is_empty() and signs.surveys.is_empty(),"placeholder failed to unload")
		if cell==Vector2i(2,-1) and not rd.king_roads.is_empty():
			w.regions[cell] = rd
			w.player = preload("res://scenes/player.tscn").instantiate()
			w.player.external_drive = true
			w.player.position = rd.king_roads[0][0]+Vector3.UP*.84
			w.add_child(w.player)
			live.clock += 1
			live._physics_process(1.0/60)
			check(not live.find_children("HighwaySign*","Node3D",false,false).is_empty(),"living world tick missed junction")
		w.regions.clear()
	if render: check(photographed.has("town"),"no lit approach photographed")
	w.free()
	WorldRoot.worlds_ref = {}
	if not failed: print("HIGHWAY_SIGNS_GENERATED_OK")
	quit(int(failed))

func photograph(rd:Dictionary,eye:Vector3,post:Node3D,scene:String):
	var base := Vector3(rd.rx*256,0,rd.rz*256)
	var chunk := Vector3i((post.position-base).floor())/16
	var stage := Node3D.new()
	w.add_child(stage)
	for x in range(chunk.x-2,chunk.x+3):
		for z in range(chunk.z-2,chunk.z+3):
			for y in range(chunk.y-1,chunk.y+3):
				var terrain := MeshInstance3D.new()
				terrain.mesh = Mesher.build_chunk_mesh(rd,x,y,z)
				terrain.position = base+Vector3(x,y,z)*16
				stage.add_child(terrain)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.position = eye
	cam.look_at(post.position+Vector3.UP*1.48)
	cam.fov = 65
	for title in ["before","noon","midnight"]:
		post.visible = title!="before"
		tick(eye,0 if title=="midnight" else .5)
		for i in 16: await RenderingServer.frame_post_draw
		var path:String = "user://highway_signs_"+scene+"_"+title+".png"
		print("camera ",eye," ",ProjectSettings.globalize_path(path))
		check(root.get_texture().get_image().save_png(path)==OK,"capture")
	stage.free()