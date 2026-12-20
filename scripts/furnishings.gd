extends Node3D

const Gear = preload("res://scripts/frontier_assets.gd")
const Homes = preload("res://scripts/village_homes.gd")
const IDS = [508,509,510,511,598,599,600,507,516,517,518,519,520,521,524,525,527,528]
var pieces := {}
var records := {}
var world

func setup(host, state:Dictionary) -> void:
	world = host
	if not state.has("furniture"): state.furniture = {}
	records = state.furniture

func box_for(data:Array) -> AABB:
	var mesh:Mesh = Gear.model(int(data[0]))
	var at := Vector3(data[1],data[2],data[3])
	return Transform3D(Basis(Vector3.UP,float(data[4])),at)*mesh.get_aabb()

func mount(key:String) -> void:
	var data:Array = records[key]
	var item := MeshInstance3D.new()
	item.mesh = Gear.model(int(data[0]))
	item.position = Vector3(data[1],data[2],data[3])
	item.rotation.y = data[4]
	add_child(item)
	var bounds := item.mesh.get_aabb()
	if int(data[0]) in [508,509]:
		Homes.collider(item,Vector3(0,.25,0),Vector3(1,.5,1))
		Homes.collider(item,Vector3(0,.75,-.25),Vector3(1,.5,.5))
	elif int(data[0]) in [510,511]:
		Homes.collider(item,Vector3(0,.25,0),Vector3(1,.5,1))
	elif int(data[0]) in [598,599,600]:
		item.create_trimesh_collision()
	elif int(data[0])!=527: Homes.collider(item,bounds.get_center(),bounds.size*.96)
	if int(data[0]) in [524,525]:
		var glow := OmniLight3D.new()
		glow.position.y = .45
		glow.light_color = Color("ffb365")
		glow.light_energy = 1.55
		glow.omni_range = 4.5
		item.add_child(glow)
	pieces[key] = item

func stream(p:Vector3) -> void:
	for key in records:
		var data:Array = records[key]
		var dist := Vector3(data[1],data[2],data[3]).distance_to(p)
		if dist>88 and pieces.has(key):
			pieces[key].queue_free()
			pieces.erase(key)
		elif dist<76 and not pieces.has(key): mount(key)

func occupied(cell:Vector3i) -> bool:
	var bounds := AABB(Vector3(cell),Vector3.ONE).grow(-.01)
	for key in pieces:
		if bounds.intersects(box_for(records[key]).grow(-.009)): return true
	return false

func place(id:int,cell:Vector3i,look:Vector3,p:Vector3) -> bool:
	if id not in IDS: return false
	var yaw := snappedf(atan2(-look.x,-look.z),PI*.5)
	if id in [598,599,600]: yaw+=PI*.5 # roof meshes rise along local X
	var pos := Vector3(cell)+Vector3(.5,0,.5)
	var data := [id,pos.x,pos.y,pos.z,yaw]
	var box := box_for(data).grow(-.009)
	if box.intersects(AABB(p-Vector3(.36,0,.36),Vector3(.72,1.75,.72))): return false
	for x in range(floori(box.position.x),ceili(box.end.x)):
		for z in range(floori(box.position.z),ceili(box.end.z)):
			var floor_id:int = world.get_block_world(x,cell.y-1,z)
			if floor_id<0 or not Blocks.is_solid(floor_id): return false
			for y in range(cell.y,ceili(box.end.y)):
				if world.get_block_world(x,y,z)!=Blocks.Id.AIR: return false
				if world.get("_torch_cells")!=null and world._torch_cells.has(Vector3i(x,y,z)): return false
	for key in pieces:
		if box.intersects(box_for(records[key])): return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = BoxShape3D.new()
	query.shape.size = box.size
	query.transform = Transform3D(Basis.IDENTITY,box.get_center())
	if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return false
	var key := str(cell)
	if records.has(key) or not world._inventory.consume_place(id): return false
	records[key] = data
	mount(key)
	return true

func target(cam:Camera3D) -> String:
	if not cam or pieces.is_empty(): return ""
	var eye := cam.global_position
	var dir := -cam.global_basis.z
	var nearest:float = WorldRoot.raycast_voxel(eye,dir,4).get("dist",4.0)
	var found := ""
	for key in pieces:
		var hit = box_for(records[key]).intersects_ray(eye,dir)
		if hit!=null and eye.distance_to(hit)<nearest:
			found = key
			nearest = eye.distance_to(hit)
	return found

func take(key:String) -> bool:
	if not pieces.has(key): return false
	if not world._inventory.is_creative() and world._inventory.add(int(records[key][0]))!=1: return false
	pieces[key].queue_free()
	pieces.erase(key)
	records.erase(key)
	return true
