extends SceneTree
## Exercise a non-origin, signed region. Travel coordinates are never local.
const Living = preload('res://scripts/living_world.gd')
const Fixture = preload('res://tests/realms_test.gd').Fixture
const CELL = Vector2i(-1,1)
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
	for path in roads:
		var p:Vector3 = path[path.size()>>1]
		var starts := {}
		var riding := false
		var walking := false
		var cap := 0
		var moved := [0.0,0.0]
		var nearest := INF
		var planks := 0
		for i in 300:
			live.clock += .05
			fleet.tick(live,p)
			cap = maxi(cap,fleet.travelers.size())
			for t in fleet.travelers:
				var q:Vector3 = t.node.position
				if w.get_block_world(floori(q.x),roundi(q.y)-1,floori(q.z))==Blocks.Id.PLANKS:
					planks+=1
					if not crossed and DisplayServer.get_name()!='headless':
						live.get_node('Status').hide()
						if not await photograph(w,rd,t): failed = true
					crossed = true
				if not starts.has(t.key): starts[t.key] = q
				var length:float = starts[t.key].distance_to(q)
				moved[int(t.mounted)] = maxf(moved[int(t.mounted)],length)
				if q.distance_to(t.road[t.i])>4.2 or not live.clear_body(q,.26): failed = true
				for other in fleet.travelers:
					if t.node!=other.node: nearest = minf(nearest,q.distance_to(other.node.position))
				riding = riding or t.mounted
				walking = walking or not t.mounted
		print('seed=',w._cfg_seed,' at ',p,' cap=',cap,' separation=',nearest,' walked/ridden=',moved,' deck samples=',planks)
		if cap>4 or nearest<1.1 or not riding or not walking or moved.min()<8: failed = true
		w.regions.clear()
		fleet.tick(live,p)
		if not fleet.travelers.is_empty(): failed = true
		w.regions[CELL] = rd
	if not crossed: failed = true
	w.free()
	if not failed: print('ROAD_FOLK_GENERATED_OK')
	quit(int(failed))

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
	eye.position = t.road[clampi(t.i+t.dir*5,0,t.road.size()-1)]+Vector3.UP*1.66
	eye.position += t.node.basis.x*.85
	eye.look_at(feet+Vector3.UP*(1.68 if t.mounted else .96))
	for i in 6: await RenderingServer.frame_post_draw
	var file := 'user://road_folk_generated.png'
	print('bridge at ',feet,' ',ProjectSettings.globalize_path(file))
	return root.get_texture().get_image().save_png(file)==OK