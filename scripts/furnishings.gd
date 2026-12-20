extends Node3D

const Mechanism=preload('res://scripts/build_mechanisms.gd')
const Shapes=preload('res://scripts/builder_shapes.gd')
const Gear = preload("res://scripts/frontier_assets.gd")
const Homes = preload("res://scripts/village_homes.gd")
const IDS = Shapes.IDS + [730,731,732,733,734,735,500, 501, 502, 503, 504, 505, 506, 507, 508, 509, 510, 511, 512, 513, 514, 515, 516, 517, 518, 519, 520, 521, 522, 523, 524, 525, 526, 527, 528, 529, 530, 531, 532, 533, 534, 535, 536, 538, 539, 540, 548, 549, 550, 551, 586, 587, 588, 589, 590, 591, 592, 593, 594, 595, 596, 597, 598, 599, 600, 601, 602, 603, 604, 605, 606, 607, 608, 609, 610, 611, 612, 613, 614, 615, 616, 617, 618, 619, 620, 621, 622, 623, 624, 625, 626, 627, 628, 629, 630]
var turns:=0
var ghost:MeshInstance3D
var tint:StandardMaterial3D
var valid:=false
var current_id:=-1
var preview_cell:=Vector3i.ZERO
var preview_yaw:=0.0
var refresh_at:=0

var supports_by_key:={}
var last_face:=Vector3i.UP
var pieces := {}
var records := {}
var world

func setup(host, state:Dictionary) -> void:
	world = host
	if not state.has("furniture"): state.furniture = {}
	records = state.furniture
	if not state.has('mounts'): state.mounts={}
	supports_by_key=state.mounts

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
	if int(data[0]) in Mechanism.IDS: Mechanism.mount(item,data)
	elif int(data[0]) in Shapes.IDS: item.create_trimesh_collision()
	elif int(data[0]) in [508,509]:
		Homes.collider(item,Vector3(0,.25,0),Vector3(1,.5,1))
		Homes.collider(item,Vector3(0,.75,-.25),Vector3(1,.5,.5))
	elif int(data[0]) in [510,511]:
		Homes.collider(item,Vector3(0,.25,0),Vector3(1,.5,1))
	elif int(data[0]) in [592,598,599,600,601,602,604,605,610,611,621,623,730,731,734]:
		item.create_trimesh_collision()
	elif int(data[0]) not in [527,735]: Homes.collider(item,bounds.get_center(),bounds.size*.96)
	if int(data[0]) in [524,525,530,549,617,628,734,735]:
		var glow := OmniLight3D.new()
		glow.position.y = bounds.size.y*.75
		glow.light_color = Color("ffb365")
		glow.light_energy = 1.55
		glow.omni_range = 4.5
		item.add_child(glow)
	if int(data[0])==603:
		var smoke:=CPUParticles3D.new()
		smoke.name='Smoke'
		smoke.amount=10
		smoke.lifetime=2.8
		smoke.position.y=bounds.end.y
		smoke.direction=Vector3.UP
		smoke.spread=12
		smoke.gravity=Vector3(.15,.25,0)
		smoke.initial_velocity_min=.55
		smoke.initial_velocity_max=.85
		var puff:=BoxMesh.new()
		puff.size=Vector3(.19,.16,.19)
		var haze:=StandardMaterial3D.new()
		haze.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		haze.vertex_color_use_as_albedo=true
		puff.material=haze
		smoke.mesh=puff
		smoke.color_ramp=Gradient.new()
		smoke.color_ramp.colors=PackedColorArray([Color(.42,.4,.39,.56),Color(.8,.8,.8,0)])
		item.add_child(smoke)
	for body in item.find_children('*','StaticBody3D',true,false): body.set_collision_layer_value(19,true)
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

func supports(cell:Vector3i) -> bool:
	return str(cell) in supports_by_key.values() or occupied(cell+Vector3i.UP)

func accepts(id:int,face:Vector3i) -> bool:
	if face==Vector3i.UP: return true
	if face==Vector3i.DOWN: return id==735
	return face.length_squared()==1 and id in [502,503,514,515,523,526,590,594,596,597,608,609,630,732,733]

func plan(id:int,cell:Vector3i,look:Vector3,face:=Vector3i.UP) -> Array:
	var yaw := snappedf(atan2(-look.x,-look.z),PI*.5)+turns*PI*.5
	if id in [598,599,600]: yaw+=PI*.5
	var pos:=Vector3(cell)+Vector3(.5,0,.5)
	var bounds:=Gear.model(id).get_aabb()
	var center:=bounds.get_center()
	if id not in [507,516,517,518,519,520,521,524,525,527,528]:
		pos-=Basis(Vector3.UP,yaw)*Vector3(center.x,minf(0,bounds.position.y),center.z)
	if face==Vector3i.DOWN:
		pos.y=cell.y+1.0-bounds.end.y
	elif face!=Vector3i.UP:
		yaw=atan2(face.x,face.z)
		pos=Vector3(cell)+Vector3(.5,-bounds.position.y,.5)-Vector3(face)*(.499+bounds.position.z)-Basis(Vector3.UP,yaw)*Vector3(center.x,0,0)
	return [id,pos.x,pos.y,pos.z,yaw]

func hide_preview() -> void:
	if ghost: ghost.hide()
	current_id=-1

func preview(id:int,cell:Vector3i,look:Vector3,p:Vector3,face:=Vector3i.UP) -> bool:
	if id not in IDS or not accepts(id,face) or not Gear.model(id):
		hide_preview()
		return false
	if not ghost:
		ghost=MeshInstance3D.new()
		ghost.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tint=StandardMaterial3D.new()
		tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		tint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		ghost.material_override=tint
		add_child(ghost)
	var data:=plan(id,cell,look,face)
	if last_face==face and current_id==id and preview_cell==cell and preview_yaw==data[4] and Time.get_ticks_msec()<refresh_at: return valid
	last_face=face
	current_id=id
	preview_cell=cell
	preview_yaw=data[4]
	refresh_at=Time.get_ticks_msec()+80
	ghost.mesh=Gear.model(id)
	ghost.position=Vector3(data[1],data[2],data[3])
	ghost.rotation.y=data[4]
	valid=can_place(data,cell,p,face)
	tint.albedo_color=Color(.25,.96,.68,.42) if valid else Color(1,.2,.12,.45)
	ghost.show()
	return valid

func can_place(data:Array,cell:Vector3i,p:Vector3,face:Vector3i) -> bool:
	var support:=cell-face
	if not Blocks.is_solid(world.get_block_world(support.x,support.y,support.z)): return false
	if records.has(str(cell)): return false
	var box := box_for(data).grow(-.009)
	if box.intersects(AABB(p-Vector3(.36,0,.36),Vector3(.72,1.75,.72))): return false
	for x in range(floori(box.position.x),ceili(box.end.x)):
		for z in range(floori(box.position.z),ceili(box.end.z)):
			var floor_id:int = world.get_block_world(x,cell.y-1,z)
			if face==Vector3i.UP and (floor_id<0 or not Blocks.is_solid(floor_id)): return false
			for y in range(floori(box.position.y),ceili(box.end.y)):
				if world.get_block_world(x,y,z)!=Blocks.Id.AIR: return false
				if world.get("_torch_cells")!=null and world._torch_cells.has(Vector3i(x,y,z)): return false
	for key in pieces:
		if box.intersects(box_for(records[key])): return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = BoxShape3D.new()
	query.shape.size = box.size
	query.transform = Transform3D(Basis.IDENTITY,box.get_center())
	if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return false
	return true

func place(id:int,cell:Vector3i,look:Vector3,p:Vector3,face:=Vector3i.UP) -> bool:
	if id not in IDS or not accepts(id,face) or not Gear.model(id): return false
	var data:=plan(id,cell,look,face)
	if not can_place(data,cell,p,face) or not world._inventory.consume_place(id): return false
	var key:=str(cell)
	hide_preview()
	if face!=Vector3i.UP: supports_by_key[key]=str(cell-face)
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
		var obj:MeshInstance3D=pieces[key]
		var hit = (obj.transform*obj.mesh.get_aabb()).intersects_ray(eye,dir)
		if hit!=null and eye.distance_to(hit)<nearest:
			found = key
			nearest = eye.distance_to(hit)
	return found

func take(key:String) -> bool:
	if not pieces.has(key): return false
	if pieces[key].has_meta('moving') or not world._inventory.storage.get(key,[]).is_empty(): return false
	if not world._inventory.is_creative() and world._inventory.add(int(records[key][0]))!=1: return false
	hide_preview()
	pieces[key].queue_free()
	pieces.erase(key)
	supports_by_key.erase(key)
	records.erase(key)
	return true
