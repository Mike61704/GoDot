extends Node3D

const Mechanism=preload('res://scripts/build_mechanisms.gd')
const Shapes=preload('res://scripts/builder_shapes.gd')
const Eaves=preload('res://scripts/eave_mount.gd')
const Gear = preload("res://scripts/frontier_assets.gd")
const Homes = preload("res://scripts/village_homes.gd")
const FLOATS = [1092,1093,1094,1099,1149,1170,1180,1181,1182,1188]
static var IDS:Array = range(800,1190) + range(1200,1280) + Shapes.IDS + [730,731,732,733,734,735,500, 501, 502, 503, 504, 505, 506, 507, 508, 509, 510, 511, 512, 513, 514, 515, 516, 517, 518, 519, 520, 521, 522, 523, 524, 525, 526, 527, 528, 529, 530, 531, 532, 533, 534, 535, 536, 538, 539, 540, 548, 549, 550, 551, 586, 587, 588, 589, 590, 591, 592, 593, 594, 595, 596, 597, 598, 599, 600, 601, 602, 603, 604, 605, 606, 607, 608, 609, 610, 611, 612, 613, 614, 615, 616, 617, 618, 619, 620, 621, 622, 623, 624, 625, 626, 627, 628, 629, 630, 637, 639]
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

func placement_mesh(data:Array) -> Mesh:
	if int(data[0])==525 and data.size()>5 and data[5]==Candles.WALL: return Candles.wall_model(Gear.model(525))
	if Eaves.is_side(data): return Eaves.model(int(data[0]))
	return Gear.model(int(data[0]))

func box_for(data:Array) -> AABB:
	var mesh := placement_mesh(data)
	var at := Vector3(data[1],data[2],data[3])
	return Transform3D(Basis(Vector3.UP,float(data[4])),at)*mesh.get_aabb()

func mount(key:String) -> void:
	var data:Array = records[key]
	var item := MeshInstance3D.new()
	item.mesh = placement_mesh(data)
	item.position = Vector3(data[1],data[2],data[3])
	item.rotation.y = data[4]
	add_child(item)
	var bounds := item.mesh.get_aabb()
	var id:=int(data[0])
	if id in Mechanism.IDS: Mechanism.mount(item,data)
	elif id >= 1200 and id < 1280: item.create_trimesh_collision()
	elif id in Shapes.IDS or (id>=812 and id<900) or (id>=1100 and id<1190): item.create_trimesh_collision()
	elif (id>=1000 and id<1020) or (id>=1055 and id<1075) or (id>=1090 and id<=1094): pass
	elif id>=1020 and id<1040 and id not in [1035,1036,1037,1038]:
		Homes.collider(item,Vector3(0,bounds.size.y*.5,0),Vector3(.34,bounds.size.y,.34))
	elif id in [508,509] or (id>=800 and id<=805):
		Homes.collider(item,Vector3(0,.25,0),Vector3(1,.5,1))
		Homes.collider(item,Vector3(0,.75,-.25),Vector3(1,.5,.5))
	elif id in [510,511] or (id>=806 and id<=811):
		Homes.collider(item,Vector3(0,.25,0),Vector3(1,.5,1))
	elif int(data[0]) in [592,598,599,600,601,602,604,605,610,611,621,623,730,731,734]:
		item.create_trimesh_collision()
	elif int(data[0]) not in [527,735]: Homes.collider(item,bounds.get_center(),bounds.size*.96)
	if int(data[0]) in [524,525,530,549,617,628,734,735]:
		var glow := OmniLight3D.new()
		glow.position.y = bounds.end.y*.75 if id==525 else bounds.size.y*.75
		glow.light_color = Color("ffb365")
		glow.light_energy = 1.55
		glow.omni_range = 4.5
		item.add_child(glow)
		if int(data[0])==734:
			glow.position=Vector3(0,.68,.51)
			glow.light_color=Color('ff9841')
			var flicker:=glow.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			var seed_offset:=posmod(key.hash(),9)
			for i in 9:
				var k:=(i+seed_offset)%9
				flicker.tween_property(glow,'light_energy',1.45+.18*sin(k*4.1)+.14*cos(k*2.5),.085+.02*(k%4))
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
	preload('res://scripts/open_flames.gd').mount(item,id)
	preload('res://scripts/candle_fx.gd').mount(item,id)
	pieces[key] = item

const Candles = preload("res://scripts/candle_mount.gd")
const RoofEdge = preload("res://scripts/roof_edge.gd")
const RoofGables = preload("res://scripts/roof_gables.gd")

func stream(p:Vector3) -> void:
	var mounted_slate := false
	for key in records:
		var data:Array = records[key]
		var dist := Vector3(data[1],data[2],data[3]).distance_to(p)
		if dist>88 and pieces.has(key):
			pieces[key].queue_free()
			pieces.erase(key)
		elif dist<76 and not pieces.has(key):
			mount(key)
			if RoofGables.applies(int(data[0])): mounted_slate = true
	if mounted_slate: RoofGables.sync(self)

func occupied(cell:Vector3i, floor_check:=false) -> bool:
	var bounds := AABB(Vector3(cell),Vector3.ONE).grow(-.01)
	for key in pieces:
		if floor_check and (Eaves.is_side(records[key]) or RoofEdge.extended(records[key])): continue
		if floor_check and key==str(cell) and supports_by_key.get(key)==str(cell+Vector3i.UP): continue
		if bounds.intersects(box_for(records[key]).grow(-.009)): return true
	return false

func supports(cell:Vector3i) -> bool:
	return str(cell) in supports_by_key.values() or occupied(cell+Vector3i.UP,true)

func accepts(id:int,face:Vector3i) -> bool:
	if face==Vector3i.UP: return true
	# Window frames can hang from a lintel, including above another pane.
	if face==Vector3i.DOWN: return id in [502,503,596,597,735] or (id>=866 and id<=875)
	if id in Eaves.IDS: return face.length_squared()==1
	return face.length_squared()==1 and id in [502,503,514,515,523,525,526,590,594,596,597,608,609,630,732,733]

func plan(id:int,cell:Vector3i,look:Vector3,face:=Vector3i.UP) -> Array:
	var yaw := snappedf(atan2(-look.x,-look.z),PI*.5)+turns*PI*.5
	if id in [598,599,600]: yaw+=PI*.5
	var pos:=Vector3(cell)+Vector3(.5,0,.5)
	if id==525:
		if face.y==0:
			pos+=Vector3.UP*.38-Vector3(face)*.26
			return [id,pos.x,pos.y,pos.z,atan2(face.x,face.z),Candles.WALL]
		if face==Vector3i.UP and Candles.has_table(self,cell-face):
			pos.y=box_for(records[str(cell-face)]).end.y
			return [id,pos.x,pos.y,pos.z,yaw,Candles.TOP]
	if id in Eaves.IDS and face.y==0:
		return [id,pos.x,pos.y,pos.z,atan2(face.x,face.z),Eaves.SIDE]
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

func eave_snapped() -> bool:
	return current_id in Eaves.IDS and last_face.y==0

func _placement(id:int, cell:Vector3i, look:Vector3, face:Vector3i) -> Array:
	if id not in IDS or not Gear.model(id): return []
	if accepts(id,face): return plan(id,cell,look,face)
	return RoofEdge.plan(self,id,cell,face)

func preview(id:int,cell:Vector3i,look:Vector3,p:Vector3,face:=Vector3i.UP) -> bool:
	var data := _placement(id,cell,look,face)
	if data.is_empty():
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
	if not RoofEdge.extended(data) and last_face==face and current_id==id and preview_cell==cell and preview_yaw==data[4] and Time.get_ticks_msec()<refresh_at: return valid
	last_face=face
	current_id=id
	preview_cell=cell
	preview_yaw=data[4]
	refresh_at=0 if id==525 or Eaves.is_side(data) else Time.get_ticks_msec()+80
	ghost.mesh=placement_mesh(data)
	ghost.position=Vector3(data[1],data[2],data[3])
	ghost.rotation.y=data[4]
	valid=can_place(data,cell,p,face)
	tint.albedo_color=Color(.25,.96,.68,.42) if valid else Color(1,.2,.12,.45)
	ghost.show()
	return valid

func can_place(data:Array,cell:Vector3i,p:Vector3,face:Vector3i) -> bool:
	var support:=cell-face
	var ground:int=world.get_block_world(support.x,support.y,support.z)
	var afloat:bool=int(data[0]) in FLOATS and ground==Blocks.Id.WATER and face==Vector3i.UP
	var tabletop:=Candles.on_table(data)
	if tabletop:
		if face!=Vector3i.UP or ground!=Blocks.Id.AIR or not Candles.has_table(self,support): return false
	elif RoofEdge.extended(data):
		if ground != Blocks.Id.AIR or not pieces.has(str(support)): return false
		if RoofEdge.extended(records[str(support)]): return false
	elif ground<0 or (not afloat and not Blocks.is_solid(ground)): return false
	if records.has(str(cell)): return false
	var required:=preload('res://scripts/kiln.gd').required_station(world._inventory,str(cell))
	if required!=0 and data[0]!=required: return false
	var box := box_for(data).grow(-.009)
	if box.intersects(AABB(p-Vector3(.36,0,.36),Vector3(.72,1.75,.72))): return false
	for x in range(floori(box.position.x),ceili(box.end.x)):
		for z in range(floori(box.position.z),ceili(box.end.z)):
			var floor_id:int = world.get_block_world(x,cell.y-1,z)
			if afloat and floor_id!=Blocks.Id.WATER: return false
			if face==Vector3i.UP and not tabletop and not afloat and (floor_id<0 or not Blocks.is_solid(floor_id)): return false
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
	var data := _placement(id,cell,look,face)
	if data.is_empty(): return false
	if not can_place(data,cell,p,face) or not world._inventory.consume_place(id): return false
	var key:=str(cell)
	hide_preview()
	if face!=Vector3i.UP or Candles.on_table(data): supports_by_key[key]=str(cell-face)
	records[key] = data
	mount(key)
	if RoofGables.applies(id): RoofGables.sync(self)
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
	if key in supports_by_key.values(): return false
	if pieces[key].has_meta('moving'): return false
	if preload('res://scripts/homestead.gd').contents_at(world._inventory,key,records[key]): return false
	if not world._inventory.is_creative() and world._inventory.add(int(records[key][0]))!=1: return false
	hide_preview()
	pieces[key].queue_free()
	pieces.erase(key)
	supports_by_key.erase(key)
	var was_slate := RoofGables.applies(int(records[key][0]))
	records.erase(key)
	if was_slate: RoofGables.sync(self)
	return true
