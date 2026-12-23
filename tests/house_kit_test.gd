extends SceneTree

const Homes = preload("res://scripts/village_homes.gd")
const Gear = preload("res://scripts/frontier_assets.gd")
const Street = preload("res://scripts/guild_street.gd")

# Materialize just the two towers' worldgen blocks in this physics fixture.
func level(_x:int,_z:int,_id:int) -> void: pass

var cells := {}

func put(x:int,y:int,z:int,id:int) -> void:
	assert(id not in [Blocks.Id.OAK_SHINGLES, Blocks.Id.THATCH])
	if z>=-28 and z<=-20 and x>=3 and id!=Blocks.Id.AIR:
		cells[Vector3(x,y-.5,z)] = id
	elif id==Blocks.Id.AIR:
		cells.erase(Vector3(x,y-.5,z))

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var v := Homes.new()
	root.add_child(v)
	assert("modern" in v, "Homes must opt into the modular kit")
	assert(not v.modern)
	v.cottage(0)
	assert(v.find_children("*", "MultiMeshInstance3D", true, false).is_empty())
	v.free()
	v = Homes.new()
	root.add_child(v)
	v.modern = true
	v.add_cottage(Vector3(12,0,10), 2)
	var pieces := 0
	for batch in v.find_children("*", "MultiMeshInstance3D", true, false):
		if batch.multimesh.mesh in [Gear.model(834), Gear.model(837), Gear.model(838)]:
			pieces += batch.multimesh.instance_count
	assert(pieces == 81)
	assert(v.windows.size()==6 and v.doors.size()==1 and v.beds.is_empty())
	v.cottage(1)
	assert(v.windows.back()[0].mesh == Gear.model(872))
	var beds := 0
	for item in v.get_children():
		if item is MeshInstance3D and item.mesh == Gear.model(940): beds += 1
	assert(beds == 3 and v.beds.size()==2)
	v.free()
	v = Homes.new()
	root.add_child(v)
	v.modern = true
	v.build()
	var guild_roofs := 0
	var hips := 0
	for batch in v.find_children("*", "MultiMeshInstance3D", true, false):
		if batch.multimesh.mesh == Gear.model(840):
			hips += batch.multimesh.instance_count
		if batch.position.z < -15 and batch.multimesh.instance_count == 11:
			guild_roofs += 1
	assert(guild_roofs == 5 and hips == 28)
	# Dummy renderer does not retain MultiMesh transforms. Check the layout directly.
	for i in 4:
		var xform := Homes.Kit.hip_corner(Basis(Vector3.UP,i*PI/2),5,4)
		var high := xform*Vector3(.4,0,-.4)
		assert(high.length() < xform.origin.length())
	Street.new().build(self)
	for p in cells: Homes.collider(v,p,Vector3.ONE)
	var player := preload("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	for i in [6,7]:
		var c := Street.center(i)
		var height := 9 if i==6 else 12
		player.position = c+Vector3(3.0,.86,1)
		player.velocity = Vector3.ZERO
		for frame in 240:
			await physics_frame
			var p:Vector3 = player.position-c
			var dir := Vector2.LEFT
			if p.z<3.02 and p.x>2.8: dir = Vector2.UP
			elif p.x<=-3: dir = Vector2.DOWN
			player.move_and_turn(1.0/60,dir,0,0)
			if p.y>=height+.84 and p.z<=9-height: break
		assert(player.position.y>=height+.84,"Flight %s stopped at %s" % [i,player.position-c])
	print("HOUSE_KIT_OK")
	quit()
