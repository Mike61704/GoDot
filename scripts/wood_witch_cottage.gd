extends StaticBody3D

var finishes := {}

func build():
	name = "BriarHouse"
	set_collision_layer_value(19,true)
	# Two half-height treads lift the dry oak floor above the meadow.
	box(Vector3(0,-.08,0),Vector3(5.25,1.84,5.25),"cobblestone")
	box(Vector3(0,.92,0),Vector3(5.3,.16,5.3),"planks")
	box(Vector3(0,.25,3.05),Vector3(2,.5,.86),"stone_bricks")
	for side in [-1,1]:
		box(Vector3(side*2.43,2.38,0),Vector3(.24,2.76,5),"limewash")
		box(Vector3(side*1.65,2.38,2.43),Vector3(1.7,2.76,.24),"limewash")
		for z in [-2.44,0,2.44]:
			box(Vector3(side*2.44,2.36,z),Vector3(.36,2.72,.36),"hewn_oak",false)
		box(Vector3(side*.87,2.36,2.48),Vector3(.24,2.72,.32),"hewn_oak",false)
		for y in [1.18,3.56]:
			box(Vector3(side*2.48,y,0),Vector3(.29,.22,5.18),"hewn_oak",false)
			box(Vector3(side*1.66,y,2.49),Vector3(1.65,.22,.28),"hewn_oak",false)
		# Window surrounds and deep sills.
		box(Vector3(side*1.67,2.46,2.57),Vector3(.91,1.16,.13),"hewn_oak",false)
		prop("leaded_window",Vector3(side*1.67,2.46,2.66),Vector3(.76,1,.11),false)
		box(Vector3(side*1.67,1.87,2.65),Vector3(1.13,.12,.43),"planks",false)
		prop("flower_pot",Vector3(side*1.82,2.13,2.71),Vector3(.31,.42,.31),false)
	box(Vector3(0,2.38,-2.43),Vector3(4.8,2.76,.24),"timber_frame")
	box(Vector3(0,3.54,2.46),Vector3(1.66,.44,.34),"hewn_oak")
	for i in 8:
		var y := 3.65+i*.31
		for side in [-1,1]:
			var x:float = side*(2.84-i*.37)
			box(Vector3(x,y,0),Vector3(.62,.46,6.1),"thatch")
			box(Vector3(x,y-.16,3.06),Vector3(.49,.21,.21),"hewn_oak",false)
		for end in [-1,1]:
			box(Vector3(0,y,2.43*end),Vector3(5.32-i*.74,.32,.23),"planks")
	box(Vector3(0,6.05,0),Vector3(.44,.25,6.35),"hewn_oak")
	box(Vector3(-1.69,3.29,-1.65),Vector3(.82,4.58,.83),"cobblestone")
	box(Vector3(-1.69,5.65,-1.65),Vector3(1,.22,1),"stone_bricks")
	prop("brass_lantern",Vector3(0,3.64,2.84),Vector3(.31,.54,.31),false)
	prop("cauldron",Vector3(-1.58,1.49,-.42),Vector3(1.22,.98,1.18))
	prop("bookshelf",Vector3(-.38,2,-1.95),Vector3(1.58,2,.54))
	prop("wool_bed",Vector3(1.55,1.37,-1.05),Vector3(1.17,.74,2.1))
	prop("alchemy_stand",Vector3(1.65,1.73,1.44),Vector3(1.03,1.46,1.06))
	prop("oak_barrel",Vector3(-1.69,1.5,1.53),Vector3(.85,1,.85))
	prop("beeswax_candles",Vector3(-1.69,2.23,1.53),Vector3(.38,.46,.38),false)
	prop("woven_rug",Vector3(0,1.02,.24),Vector3(1.56,.04,3.16),false)
	for point in [Vector3(-1.5,2.54,1.4),Vector3(0,3.4,3.2)]:
		var lamp := OmniLight3D.new()
		lamp.position = point
		lamp.light_color = Color("ffb354")
		lamp.omni_range = 4
		lamp.light_energy = 1.3
		add_child(lamp)

func solid(p:Vector3,size:Vector3):
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = p
	add_child(collider)

func box(p:Vector3,size:Vector3,finish:String,physical:=true):
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	if not finishes.has(finish):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://assets/textures/pbr/"+finish+"_albedo.png")
		mat.uv1_triplanar = true
		mat.roughness = .92
		finishes[finish] = mat
	mesh.material = finishes[finish]
	part.mesh = mesh
	part.position = p
	add_child(part)
	if physical: solid(p,size)

func prop(model:String,p:Vector3,size:Vector3,physical:=true):
	var scene = load("res://assets/models/"+model+".glb").instantiate()
	var part:MeshInstance3D = scene if scene is MeshInstance3D else scene.find_children("*","MeshInstance3D",true,false)[0]
	var bounds := part.mesh.get_aabb()
	var obj := MeshInstance3D.new()
	obj.mesh = part.mesh
	obj.scale = size / bounds.size
	obj.position = p - obj.scale*bounds.get_center()
	add_child(obj)
	scene.free()
	if physical: solid(p,size)
