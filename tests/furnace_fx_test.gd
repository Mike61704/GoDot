extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var decor := preload("res://scripts/furnishings.gd").new()
	root.add_child(decor)
	decor.records["kiln"] = [505, 0, 0, 0, 0.0]
	decor.mount("kiln")
	var item: MeshInstance3D = decor.pieces["kiln"]
	const FX = preload("res://scripts/furnace_fx.gd")
	var original := item.get_children()
	FX.set_burning(item, false)
	assert(item.get_children() == original)
	FX.set_burning(item, true)
	var fire := item.get_node("FurnaceFX") as MultiMeshInstance3D
	var smoke := fire.get_node("Smoke") as CPUParticles3D
	assert(smoke.emitting and smoke.direction == Vector3.UP)
	assert(is_equal_approx(smoke.position.y, item.mesh.get_aabb().end.y))
	var start := fire.multimesh.get_instance_transform(0)
	# The headless dummy renderer returns identity for all instance transforms.
	var rendered := DisplayServer.get_name() != "headless"
	if rendered:
		assert(start.origin.z > 0.2 and start.origin.z < 0.44)
	FX.set_burning(item, true)
	assert(item.get_child_count() == original.size() + 1 and fire == item.get_node("FurnaceFX"))
	var glow := fire.get_node("Glow") as OmniLight3D
	var energy := glow.light_energy
	await create_timer(0.18).timeout
	assert(glow.light_energy != energy)
	if rendered:
		assert(start != fire.multimesh.get_instance_transform(0))
	FX.set_burning(item, false)
	FX.set_burning(item, false)
	assert(item.get_children() == original)
	FX.set_burning(item, true)
	assert(item.get_child_count() == original.size() + 1)
	print("FURNACE_FX_OK")
	quit()
