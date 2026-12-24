extends RefCounted
## Only the lawns reserved between the original streets. These can also
## serve old regions. The timber shell streams with the district, never
## changes a column, and uses the original solid grade under the bed.
const B = Blocks.Id
const House = preload('res://scripts/crown_house.gd')
const Kit = preload('res://scripts/house_kit.gd')
const Builder = preload('res://scripts/bastion.gd')

static func yards(site:Dictionary) -> Array:
	if site.get('prototype',false): return [[-24,7,'Hazel Lodge']]
	if site.get('city',false): return [[-47,-30,'Bell Yard'],[47,18,'Violet Yard']]
	# Other keeps have a rotating stall or charter shop at this junction.
	return []

static func vacant(live,c:Vector3,f:int) -> bool:
	var p:=Vector3i(c.floor())
	for dx in range(-3,4):
		for dz in range(-3,4):
			var x:=p.x+dx
			var z:=p.z+dz
			if live.world.get_block_world(x,p.y-1,z)!=B.GRASS: return false
			for y in 8:
				if live.world.get_block_world(x,p.y+y,z)!=B.AIR: return false
	for d in range(4,7):
		var z:=p.z+d*f
		if live.world.get_block_world(p.x,p.y-1,z) not in [B.GRASS,B.GRAVEL]: return false
		for y in 2:
			if live.world.get_block_world(p.x,p.y+y,z)!=B.AIR: return false
	return true

# Read the actual wall, closed door and furniture shapes before they enter
# physics. Only the sloping roof needs a conservative axis-aligned bound.
static var _bounds:={}
static func player_clear(live,c:Vector3,f:int) -> bool:
	var delta:Vector3=live.world.player.position-c
	if absf(delta.x)>4 or absf(delta.z)>4: return true
	if not _bounds.has(f):
		var sample:=preload('res://scripts/village_homes.gd').new()
		dress(sample,Vector3.ZERO,f,'')
		var boxes:=[]
		for shape:CollisionShape3D in sample.find_children('*','CollisionShape3D',true,false):
			var t:=shape.transform
			var node:=shape.get_parent()
			while node!=sample:
				t=node.transform*t
				node=node.get_parent()
			var size:Vector3=shape.shape.size
			boxes.append(t*AABB(-size*.5,size))
		sample.free()
		_bounds[f]=boxes
	var capsule:CapsuleShape3D=live.world.player.get_node('CollisionShape3D').shape
	var half_axis:=Vector3.UP*(capsule.height*.5-capsule.radius)
	for box:AABB in _bounds[f]:
		var nearest:=delta.clamp(box.position-half_axis,box.end+half_axis)
		if delta.distance_squared_to(nearest)<capsule.radius*capsule.radius: return false
	return true

static func dress(v,c:Vector3,f:int,title:String,tenant:='') -> MeshInstance3D:
	var door:=c+Vector3.BACK*2*f
	var yaw:=0.0 if f>0 else PI
	var b:=Builder.new()
	b.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood:='693524'
	var fill:='d2b18b' if c.x>0 else 'ac7047'
	for n in range(-2,3):
		b.box(Vector3(n,.01,0),Vector3(.99,.02,5),'ac794f' if n%2 else '996441')
	for side in [-1,1]:
		b.box(Vector3(2.37*side,1.99,0),Vector3(.24,4,4.98),fill)
		v.collider(v,c+Vector3(2.37*side,2,0),Vector3(.24,4,4.98))
		for end in [-1,1]: b.box(Vector3(2.36*side,2,2.36*end),Vector3(.33,4,.33),wood)
		var panel:=Vector3(side*1.38,2,f*2.36)
		b.box(panel,Vector3(1.76,4,.26),fill)
		v.collider(v,c+panel,Vector3(1.76,4,.26))
		b.box(Vector3(.59*side,2,2.36*f),Vector3(.18,4,.3),wood)
		v.prop(872,c+Vector3(side*1.42,1,2.48*f),yaw)
		b.box(Vector3(0,3.8,2.36*side),Vector3(4.89,.4,.3),wood)
	b.box(Vector3(0,2,-2.36*f),Vector3(4.52,4,.26),fill)
	v.collider(v,c+Vector3(0,2,-2.36*f),Vector3(4.52,4,.26))
	b.box(Vector3(0,3,2.36*f),Vector3(1,2,.26),wood)
	v.collider(v,c+Vector3(0,3,2.36*f),Vector3(1,2,.26))
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	b.surface.set_material(mat)
	b.surface.index()
	var shell:=MeshInstance3D.new()
	shell.mesh=b.surface.commit()
	shell.position=c
	v.add_child(shell)
	Kit.roof(v,c,3,4,834 if c.x>0 else 824,876)
	House._door(v,door,f,yaw)
	House._sign(v,door+Vector3(0,2.62,.65*f),yaw,{title=title,size=0,tenant=tenant,front=f},c.x>0)
	var bed:MeshInstance3D=v.prop(516,c+Vector3(-1.28,0,-.87*f),yaw,true)
	v.prop(518,c+Vector3(1.45,0,-1.35*f),yaw,true)
	v.prop(524,c+Vector3(.82,1.62,-2.12*f),yaw)
	v.lamp(c+Vector3(0,2,-f),2.6,5)
	return bed
