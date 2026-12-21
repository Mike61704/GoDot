extends SceneTree

const Vault = preload("res://scripts/deep_vault.gd")
const DECAY := "res://scripts/vault_decay.gd"

func _initialize() -> void:
	var gen := WorldGen.new()
	gen._setup(1234)
	var plan := Vault.plan(gen,0,0)
	if plan.is_empty() or not ResourceLoader.exists(DECAY):
		print("Missing vault plan or decay mesh builder: ",plan.is_empty())
		quit(1)
		return
	var builder = load(DECAY)
	var snapshot := plan.duplicate(true)
	var first := Node3D.new()
	var second := Node3D.new()
	builder.dress(first,{})
	assert(first.get_child_count()==0)
	builder.dress(first,plan)
	builder.dress(second,snapshot)
	assert(plan==snapshot and first.get_child_count()==plan.rooms.size())
	var pieces := 0
	for i in plan.rooms.size():
		var batch := first.get_child(i) as MultiMeshInstance3D
		assert(batch and batch.get_child_count()==0)
		var mesh := batch.multimesh
		assert(mesh.mesh.get_surface_count()==1 and mesh.instance_count>10)
		assert(mesh.buffer==second.get_child(i).multimesh.buffer)
		# The dummy renderer discards MultiMesh data. Check source transforms too.
		var geometry = builder.new()
		geometry.rng.seed = hash([plan.rooms[i],i,plan.style])
		geometry._chamber(i,i%4==0 or plan.switches.has(plan.rooms[i]))
		assert(geometry.transforms.size()==mesh.instance_count)
		var center := Vector3(plan.rooms[i])+Vector3(.5,0,.5)
		for j in mesh.instance_count:
			var pose:Transform3D = geometry.transforms[j]
			if not mesh.buffer.is_empty(): assert(mesh.get_instance_transform(j).is_equal_approx(pose))
			var bounds:AABB = (batch.transform*pose)*mesh.mesh.get_aabb()
			for k in 8:
				var point := bounds.get_endpoint(k)-center
				assert(minf(absf(point.x),absf(point.z))>1.5 and point.y>=-.01 and point.y<4)
				assert(point.x<0 or point.z<0)
			pieces+=1
	assert(pieces<4000)
	# Not every room should tell the same story: some contain only a collapse.
	var short_batches := 0
	for node in first.get_children():
		if node.multimesh.instance_count<50: short_batches+=1
	assert(short_batches>0 and short_batches<plan.rooms.size())
	print("VAULT_DECAY_OK rooms=",first.get_child_count()," pieces=",pieces)
	first.free()
	second.free()
	quit()
