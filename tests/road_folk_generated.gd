extends SceneTree
## Exercise a non-origin, signed region. Travel coordinates are never local.
const Living = preload('res://scripts/living_world.gd')
const Fixture = preload('res://tests/realms_test.gd').Fixture
const CELL = Vector2i(-3,2)
class Land extends Fixture:
	func get_block_world(x:int,y:int,z:int) -> int:
		var rd:Variant = regions.get(Vector2i(x>>8,z>>8))
		if not rd is Dictionary: return Blocks.Id.AIR
		return WorldGen.block_at(rd,x&255,y,z&255)

func _initialize(): run.call_deferred()

func run():
	var w := Land.new()
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	var live := Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var fleet = live.road_folk
	var rd := WorldGen.generate_region(w._cfg_seed,CELL.x,CELL.y)
	w.regions[CELL] = rd
	var roads:Array = rd.get('king_roads',[])
	var failed := roads.is_empty()
	var crossed := false
	for path:PackedVector3Array in roads:
		var p := path[path.size()>>1]
		# Visit a fresh time slot after eviction. A quiet slot is intentional.
		for attempt in 8:
			live.clock += 43
			fleet.tick(live,p)
			if not fleet.travelers.is_empty(): break
		if fleet.travelers.is_empty():
			print('FAIL no encounters near ',p)
			failed = true
			continue
		var actor:Dictionary = fleet.travelers[0]
		var start_time:float = live.clock
		var start:Vector3 = actor.node.position
		var moved := 0.0
		for i in 300:
			live.clock += .05
			fleet.tick(live,p)
			if fleet.travelers.is_empty(): break
			var q:Vector3 = actor.node.position
			moved = maxf(moved,start.distance_to(q))
			if fleet.travelers.size()>1 or q.distance_to(actor.road[actor.i])>4.2 or not live.clear_body(q,.26): failed = true
		print('seed=',w._cfg_seed,' start_s=',start_time,' at ',p,' ',actor.role,' from ',start,' moved=',moved)
		if moved<8: failed = true
		w.regions.clear()
		fleet.tick(live,p)
		if not fleet.travelers.is_empty(): failed = true
		w.regions[CELL] = rd
		var deck := []
		for i in path.size():
			if plank(w,path[i]): deck.append(i)
		if deck.size()<8: continue
		print('deck ',path[deck.front()],' to ',path[deck.back()])
		for role in ['carriage','family','merchant','scout','knight']:
			var dir := -1 if role in ['knight','family'] else 1
			var from:int = deck.front()-7 if dir==1 else deck.back()+7
			var to:int = deck.back()+6 if dir==1 else deck.front()-6
			if not fleet._spawn(live,CELL,roads,path,from,dir,role,516):
				print('FAIL spawn ',role)
				failed = true
				continue
			var t:Dictionary = fleet.travelers[0]
			var samples := 0
			for j in 800:
				live.clock += .05
				fleet.tick(live,path[deck[deck.size()>>1]])
				if fleet.travelers.is_empty() or (t.i-to)*dir>=0: break
				var feet:Vector3 = t.node.position
				if not plank(w,feet): continue
				samples += 1
				if not live.clear_body(feet,.27): failed = true
				if samples<45: continue
				for member in t.node.family:
					if not plank(w,member.global_position): failed = true
				if role=='carriage':
					for wheel in t.node.coach.wheels:
						if not plank(w,wheel.global_position-Vector3.UP*.46): failed = true
					if not crossed and DisplayServer.get_name()!='headless':
						live.get_node('Status').hide()
						if not await photograph(w,rd,t): failed = true
					crossed = true
			print(role,' deck samples=',samples,' next=',t.i,' goal=',to,' last=',t.node.position)
			if samples<45 or (t.i-to)*dir<0: failed = true
			w.regions.clear()
			fleet.tick(live,p)
			w.regions[CELL] = rd
	if not crossed: failed = true
	w.free()
	if not failed: print('ROAD_FOLK_GENERATED_OK')
	quit(int(failed))

func plank(w,q:Vector3) -> bool:
	return w.get_block_world(floori(q.x),roundi(q.y)-1,floori(q.z))==Blocks.Id.PLANKS

func photograph(w,rd:Dictionary,t:Dictionary) -> bool:
	var feet:Vector3 = t.node.position
	var base := Vector3(CELL.x*256,0,CELL.y*256)
	var chunk := Vector3i((feet-base).floor())/16
	for x in range(maxi(chunk.x-2,0),mini(chunk.x+3,16)):
		for z in range(maxi(chunk.z-2,0),mini(chunk.z+3,16)):
			for y in range(chunk.y-1,chunk.y+3):
				var terrain := MeshInstance3D.new()
				terrain.mesh = Mesher.build_chunk_mesh(rd,x,y,z)
				terrain.position = base+Vector3(x,y,z)*16
				w.add_child(terrain)
	var sun := DirectionalLight3D.new()
	w.add_child(sun)
	sun.rotation_degrees = Vector3(-45,35,0)
	sun.shadow_enabled = true
	var eye := Camera3D.new()
	w.add_child(eye)
	eye.environment = Environment.new()
	eye.environment.background_mode = Environment.BG_COLOR
	eye.environment.background_color = Color('a9d9ff')
	eye.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	eye.environment.ambient_light_energy = .55
	eye.environment.ambient_light_color = Color.WHITE
	eye.fov = 55
	eye.position = feet+t.node.basis.z*2.4+t.node.basis.x*5.4+Vector3.UP*3.8
	eye.look_at(feet-t.node.basis.z*1.15+Vector3.UP*1.21)
	for i in 6: await RenderingServer.frame_post_draw
	var file := 'user://road_folk_generated.png'
	print('bridge at ',feet,' ',ProjectSettings.globalize_path(file))
	return root.get_texture().get_image().save_png(file)==OK