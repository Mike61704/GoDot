extends SceneTree

const Vault = preload("res://scripts/deep_vault.gd")
const DECAY := "res://scripts/vault_decay.gd"

func _initialize() -> void:
	var gen := WorldGen.new()
	gen._setup(1234)
	var layouts := {}
	for world_seed in [1234,1337,5531,9021,2301,888,72,144,145,147,158]:
		gen._setup(world_seed)
		var plan := Vault.plan(gen,0,0)
		if plan.is_empty(): continue
		var count := check(plan)
		if count==0:
			quit(1)
			return
		layouts[count] = true
		if world_seed==1234 and check(Vault.plan(gen,0,0,1))==0:
			quit(1)
			return
	assert(layouts.size()>=3)
	print("VAULT_DECAY_SEEDS_OK layouts=",layouts.size())
	quit()

func check(plan:Dictionary) -> int:
	if plan.is_empty() or not ResourceLoader.exists(DECAY):
		print("Missing vault plan or decay mesh builder: ",plan.is_empty())
		quit(1)
		return 0
	var builder = load(DECAY)
	var snapshot := plan.duplicate(true)
	var first := Node3D.new()
	var second := Node3D.new()
	builder.dress(first,{})
	assert(first.get_child_count()==0)
	builder.dress(first,plan)
	builder.dress(second,snapshot)
	assert(plan==snapshot)
	assert(first.has_node("VaultCrown"),"Missing guardian backdrop")
	assert(first.get_child_count()==plan.rooms.size()+plan.links.size()+1)
	# Storage must have a waist-high silhouette, not only floor scatter and silk.
	var entry = builder.new()
	entry._chamber(0,true)
	var stock := false
	for pose:Transform3D in entry.transforms:
		if absf(pose.origin.y-.75)<pose.basis.get_scale().y*.5 and pose.basis.get_scale().y>.2: stock = true
	assert(stock,"Missing storeroom stock")
	var pieces := 0
	var minimum_corners := 3
	for i in plan.rooms.size():
		var batch := first.get_child(i) as MultiMeshInstance3D
		assert(batch and batch.get_child_count()==0)
		var mesh := batch.multimesh
		assert(mesh.mesh.get_surface_count()==1 and mesh.instance_count>10)
		assert(mesh.buffer==second.get_child(i).multimesh.buffer)
		# The dummy renderer discards MultiMesh data. Check source transforms too.
		var geometry = builder.new()
		geometry._room(plan,i)
		assert(geometry.transforms.size()==mesh.instance_count)
		var corners := {}
		var center := Vector3(plan.rooms[i])+Vector3(.5,0,.5)
		for j in mesh.instance_count:
			var pose:Transform3D = geometry.transforms[j]
			if not mesh.buffer.is_empty(): assert(mesh.get_instance_transform(j).is_equal_approx(pose))
			var bounds:AABB = (batch.transform*pose)*mesh.mesh.get_aabb()
			for k in 8:
				var point := bounds.get_endpoint(k)-center
				assert(minf(absf(point.x),absf(point.z))>1.5 and point.y>=-.01 and point.y<4,str([i,j,point,pose]))
				assert(point.x<0 or point.z<0)
				if i==0 and absf(point.x)<2.5: assert(point.z> -2.5,"Entry stair wall")
			if pose.origin.y>.24:
				corners[Vector2(signf(pose.origin.x),signf(pose.origin.z))] = true
			pieces+=1
		minimum_corners = mini(minimum_corners,corners.size())
		assert(corners.size()>=2,"Single focal point in room %d"%i)
	assert(pieces<4000,str(pieces))
	var themes := {}
	for i in plan.rooms.size():
		var room = builder.new()
		room._room(plan,i)
		themes[room.theme] = true
	assert(themes.size()>=5)
	var halls := 0
	for i in plan.links.size():
		var hall = builder.new()
		hall._passage(plan,i)
		var node := first.get_node("VaultPassage%d"%i) as MultiMeshInstance3D
		assert(node.get_child_count()==0 and hall.transforms.size()==node.multimesh.instance_count)
		var kind:int = plan.passages[i] if plan.has("passages") else 0
		var edge:Array = plan.links[i]
		var mid:Vector3i = (edge[0]+edge[1])/2
		var axis := Vector3(edge[1]-edge[0]).normalized()
		var offset := Vector3(axis.z,0,axis.x)*kind*2.5 if absi(kind)==1 else Vector3.ZERO
		var clear := .55 if absi(kind)==1 else .66
		for pose:Transform3D in hall.transforms:
			var box:AABB = pose*node.multimesh.mesh.get_aabb()
			var local := node.basis.inverse()*offset
			assert(box.position.y>=-.01 and box.end.y<=4)
			if box.position.y<2.1:
				assert(box.end.x<=local.x-clear or box.position.x>=local.x+clear,str([i,kind,box,local]))
				if plan.traps.has(mid): assert(box.position.y<.05 or box.end.z<-.5 or box.position.z>.5,str([i,kind,box]))
		halls+=hall.transforms.size()
	assert(halls>500 and halls<2200)
	var boss = builder.new()
	boss._crown(plan)
	var crown := first.get_node("VaultCrown") as MultiMeshInstance3D
	assert(crown.get_child_count()==0 and crown.multimesh.instance_count==boss.transforms.size())
	for pose:Transform3D in boss.transforms:
		var bounds:AABB = pose*crown.multimesh.mesh.get_aabb()
		assert(bounds.position.z>6 and bounds.end.z<=9.51 and bounds.end.y<4)
		assert(not bounds.intersects(AABB(Vector3(-1.5,0,4),Vector3(3,4,3.5))))
	print("VAULT_DECAY_OK rooms=",plan.rooms.size()," min_focal_corners=",minimum_corners," pieces=",pieces," themes=",themes.size()," corridors=",halls," crown=",boss.transforms.size())
	first.free()
	second.free()
	return pieces