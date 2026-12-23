extends RefCounted

const Gear = preload("res://scripts/frontier_assets.gd")
const Builder = preload("res://scripts/bastion.gd")
const Street = preload("res://scripts/guild_street.gd")
const COVERS = [824,829,834,839] # Reed, cedar, barrel tiles, fishscale slate.
static var ends := {}

# A batch per roof profile, rather than a node and draw call per tile.
static func batch(host, id:int, origin:Vector3, parts:Array) -> void:
	var node := MultiMeshInstance3D.new()
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = Gear.model(id)
	m.instance_count = parts.size()
	for i in parts.size(): m.set_instance_transform(i,parts[i])
	node.multimesh = m
	node.position = origin
	host.add_child(node)

# Stepped lime infill follows the six courses of each authored roof module.
static func gable(radius:int) -> Mesh:
	if ends.has(radius): return ends[radius]
	var b := Builder.new()
	b.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in (radius-1)*6+1:
		var width := 2*radius-1.36-i/3.0
		b.box(Vector3(0,(i+.5)/6,0),Vector3(width,1.0/6,.32),"d8bd91" if i%6 else "bfa47b")
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	b.surface.set_material(mat)
	b.surface.index()
	ends[radius] = b.surface.commit()
	return ends[radius]

static func roof(host,c:Vector3,r:int,h:int,cover:int,truss:int) -> void:
	var slopes := []
	var eaves := []
	var ridge := []
	var plate := c+Vector3.UP*h
	for z in range(-r,r+1):
		ridge.append(Transform3D(Basis(Vector3.UP,PI/2),Vector3(0,r-1,z)))
		for side in [-1,1]:
			var yaw := Basis(Vector3.UP,side*PI/2)
			eaves.append(Transform3D(yaw,Vector3(side*r,-.5,z)))
			for x in range(1,r):
				slopes.append(Transform3D(yaw,Vector3(side*x,r-x-1,z)))
	batch(host,cover,plate,slopes)
	batch(host,cover+3,plate,ridge)
	batch(host,cover+4,plate,eaves)
	for side in [-1,1]:
		var end := MeshInstance3D.new()
		end.mesh = gable(r)
		end.position = plate+Vector3(0,0,side*(r-.68))
		host.add_child(end)
		host.prop(truss,plate+Vector3(0,0,side*(r-.46)),0 if side>0 else PI).scale = Vector3(2*r-1.9,r-1.08,1)
		var slope := Node3D.new()
		host.add_child(slope)
		slope.position = plate+Vector3(side*(r-.5)*.5,(r-.5)*.5,0)
		slope.rotation.z = -side*PI/4
		host.collider(slope,Vector3.ZERO,Vector3((r-.5)*sqrt(2),.16,2*r+1))

# Street and floor share a datum. A low, broad sill gives four visible
# courses outside the door without raising the floor under the lintel.
static func threshold(host,p:Vector3,front:int,width:int,id:int,height:float) -> void:
	var lanes := width if id==802 else 1
	for lane in lanes:
		var at := p+Vector3(lane-(lanes-1)*.5,0,0)
		var step:MeshInstance3D = host.prop(id,at,0.0 if front>0 else PI)
		step.scale = Vector3(width/float(lanes),height,1)
	for j in 4:
		var rise := height*(j+1)*.25
		host.collider(host,p+Vector3(0,rise*.5,front*(.375-j*.25)),Vector3(width,rise,.25))

static func cottage(host,c:Vector3,variant:int) -> void:
	var front := 1 if c.z<=0 else -1
	threshold(host,c+Vector3(0,0,4*front),front,2,801,.2)
	roof(host,c,4,4,COVERS[posmod(variant,4)],876+posmod(variant,4))
	host.prop(894,c+Vector3(2,5.32,1)).scale = Vector3(1,2,1)

# The authored hip rises towards local +X, -Z.
static func hip_corner(turn:Basis,r:int,d:int) -> Transform3D:
	return Transform3D(turn*Basis(Vector3.UP,PI/2),turn*Vector3(d,r-d,d))

# Four identical faces meet at hip modules. The existing apothecary spire
# sits at y=19; its base spans the last three cells of the pyramid.
static func hip(host,c:Vector3,r:int,cover:int) -> void:
	var slopes := []
	var corners := []
	for quarter in 4:
		var turn := Basis(Vector3.UP,quarter*PI/2)
		for d in range(1,r+1):
			corners.append(hip_corner(turn,r,d))
			for x in range(1-d,d):
				slopes.append(Transform3D(turn,turn*Vector3(x,r-d,d)))
	batch(host,cover,c,slopes)
	batch(host,cover+1,c,corners)

static func guild(host) -> void:
	# Keep the open market level for carts.
	for i in [0,1,3,4,5,6,7]:
		var front := 1 if i<4 else -1
		var entry := Street.center(i)+Vector3(0,0,5*front)
		threshold(host,entry,front,3,801 if i in [1,3,5] else 802,.32)
	for i in [0,1,3,4,5]:
		var c := Street.center(i)
		var h := 6 if i in [1,4] else 4
		roof(host,c,5,h,[839,834,0,824,839,829][i],876+i%5)
		if i in [0,1,3]: host.prop(894,c+Vector3(-2,h+4,-3 if i==0 else -4))
	var bell := Street.center(4)+Vector3(0,14,-3)
	hip(host,bell,2,839)
	host.prop(892,bell+Vector3.UP*1.9)
	hip(host,Street.center(7)+Vector3.UP*14,5,839)

# Both roof styles have the same guild towers and oak stair supports.
static func guild_stairs(host) -> void:
	# Move the loft bookcase and its attached body off the open stairwell.
	for item in host.get_children():
		if item is MeshInstance3D and item.mesh == Gear.model(520) and item.position.y==12:
			item.position = Street.center(7)+Vector3(2.9,12,-1)
			item.rotation.y = -PI/2
	for i in [6,7]: flight(host,Street.center(i),9 if i==6 else 12)

# Existing oak stringers sit a full unit below the walking surface. Start
# one cell before them and step off onto the last block at deck level.
static func flight(host,c:Vector3,height:int) -> void:
	for n in height:
		var pos := Vector3(3-clampi(n-1,0,6),n,2 if n==0 else 3-maxi(0,n-7))
		# Finish the incoming run before turning, so the capsule never
		# has to mount the exposed side of the upper half.
		var yaw := PI if n<=1 else (PI/2 if n<=7 else 0.0)
		half_step(host,c+pos,yaw,height==9)

# Bake matching lower and upper slabs once. Keep collision in unscaled cell
# space: the upper course is half as deep, rising towards local -Z.
static var stair_meshes := {}
static func stair_mesh(timber:bool) -> Mesh:
	if not stair_meshes.has(timber):
		var slab:Mesh = Gear.model(807 if timber else 808)
		var tool := SurfaceTool.new()
		tool.append_from(slab,0,Transform3D.IDENTITY)
		var top := Transform3D(Basis.from_scale(Vector3(1,1,.5)),Vector3(0,.5,-.25))
		tool.append_from(slab,0,top)
		tool.set_material(slab.surface_get_material(0))
		stair_meshes[timber] = tool.commit()
	return stair_meshes[timber]

static func half_step(host,p:Vector3,yaw:float,timber:=false) -> void:
	var stair := MeshInstance3D.new()
	stair.mesh = stair_mesh(timber)
	stair.position = p
	stair.rotation.y = yaw
	host.add_child(stair)
	host.collider(stair,Vector3(0,.25,0),Vector3(1,.5,1))
	host.collider(stair,Vector3(0,.75,-.25),Vector3(1,.5,.5))
