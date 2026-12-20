extends Node3D

const B = Blocks.Id
const Street = preload("res://scripts/guild_street.gd")
const CARGO = {"barrel":preload("res://assets/models/oak_barrel.glb"),"crate":preload("res://assets/models/shipping_crate.glb")}
const LEAVES = [Color("487639"),Color("638331"),Color("327052")]
const BLOOMS = [Color("ffba37"),Color("de5263"),Color("eee7ca"),Color("9088ed")]
var cube := BoxMesh.new()

# Owned by the streamed village; never stamp blocks or change a saved region.
static func sync(village:Node3D,world) -> void:
	var garden = village.get_node_or_null("StreetDetails")
	if not garden:
		garden = new()
		garden.name = "StreetDetails"
		village.add_child(garden)
		garden.build()
	garden.refresh(world)

func build() -> void:
	cube.material = StandardMaterial3D.new()
	cube.material.vertex_color_use_as_albedo = true
	# Leave the smithy, well, standing torches, mill and crop rows alone.
	for spot in [[-22,-3,"tree"],[-19,-3,"flowers"],[-14,-2,"bush"],[-13,-2,"flowers"],
		[-11,-3,"tree"],[-4,-3,"flowers"],[10,-3,"bush"],[12,-2,"barrel"],[13,-2,"crate"],
		[18,-3,"flowers"],[-21,3,"bush"],[-19,3,"crate"],[-14,3,"flowers"],[-13,3,"bush"],
		[-2,-10,"tree"],[2,-13,"flowers"],[3,-15,"bush"],[-2,-17,"flowers"]]:
		place(spot[0],spot[1],spot[2])
	for i in Street.LOTS.size():
		if i==5: continue # paddock reaches the verge
		var side := 1 if i<4 else -1
		var x:int = Street.LOTS[i].x
		var z := Street.ROAD-3*side
		place(x+3*side,z,["crate","barrel","crate","barrel","flowers","","bush","flowers"][i])
		place(x+5*side,z-side,"tree" if i in [0,3,4,7] else "bush")
		place(x-2*side,z,"flowers" if i%2==0 else "bush")

func place(x:int,z:int,kind:String) -> void:
	var item := Node3D.new()
	add_child(item)
	item.position = Vector3(x,0,z)
	item.set_meta("kind",kind)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(item.global_position.floor()))
	item.rotation.y = rng.randi_range(0,3)*PI/2
	if CARGO.has(kind):
		var model:Node3D = CARGO[kind].instantiate()
		item.add_child(model)
		var mesh:MeshInstance3D = model.find_children("*","MeshInstance3D",true,false)[0]
		var bounds := mesh.transform*mesh.get_aabb()
		var size := .84/bounds.size[bounds.size.max_axis_index()]
		model.scale = Vector3.ONE*size
		model.position = (Vector3.UP*bounds.size.y*.5-bounds.get_center())*size
		return
	var parts := []
	if kind=="flowers":
		var color:Color = BLOOMS[rng.randi_range(0,3)]
		for i in 5:
			var p := Vector3(.27,rng.randf_range(.23,.47),0).rotated(Vector3.UP,i*TAU/5)
			parts.append([Vector3(p.x,p.y/2,p.z),Vector3(.035,p.y,.035),LEAVES[0]])
			parts.append([p*.98-Vector3.UP*.14,Vector3(.16,.05,.07),LEAVES[1]])
			parts.append([p,Vector3(.15,.09,.15),color if i<4 else BLOOMS[2]])
			parts.append([p+Vector3.UP*.06,Vector3.ONE*.055,BLOOMS[0]])
	else:
		var leaf:Color = LEAVES[rng.randi_range(0,2)]
		var h := 0.0
		if kind=="tree":
			h = rng.randf_range(1.2,1.65)
			parts.append([Vector3.UP*h*.5,Vector3(.19,h,.19),Color("755031")])
		parts.append([Vector3.UP*(h+.29),Vector3(.68,.58,.64),leaf.darkened(.2)])
		parts.append([Vector3(.05,h+.55,0),Vector3(.55,rng.randf_range(.28,.54),.53),leaf.lightened(.13)])
		for i in 4:
			var p := Vector3(.29,h+rng.randf_range(.18,.41),.06).rotated(Vector3.UP,i*PI/2)
			parts.append([p,Vector3(.35,.36,.35),leaf])
	var cluster := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = cube
	batch.instance_count = parts.size()
	for i in parts.size():
		batch.set_instance_transform(i,Transform3D(Basis.from_scale(parts[i][1]),parts[i][0]))
		batch.set_instance_color(i,parts[i][2])
	cluster.multimesh = batch
	item.add_child(cluster)

func refresh(world) -> void:
	for item in get_children():
		var p := Vector3i(item.global_position.floor())
		item.visible = world.get_block_world(p.x,p.y-1,p.z)==B.GRASS
		if not item.visible: continue
		for y in (3 if item.get_meta("kind")=="tree" else 1):
			if world.get_block_world(p.x,p.y+y,p.z)!=B.AIR:
				item.visible = false
				break