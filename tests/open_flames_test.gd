extends SceneTree

const Gear = preload("res://scripts/frontier_assets.gd")
const Flames = preload("res://scripts/open_flames.gd")

func _initialize() -> void:
	var ok := true
	for id in [530, 549, 628, 734, 897, 1151, 1153, 1161, 1189]:
		if not _check_fire(id):
			push_error("Invalid placed fire: %d" % id)
			ok = false
	for id in [525, 548, 735, 905, 1155]:
		var item := MeshInstance3D.new()
		item.mesh = Gear.model(id)
		Flames.mount(item, id)
		ok = ok and item.mesh == Gear.model(id) and not item.get_child_count()
		item.free()
	if ok: print("OPEN_FLAMES_OK")
	quit(0 if ok else 1)

func _check_fire(id: int) -> bool:
	var preview := Gear.model(id)
	var faces := preview.get_faces().size()
	var item := MeshInstance3D.new()
	item.mesh = preview
	Flames.mount(item, id)
	Flames.mount(item, id)
	var fire := item.get_node_or_null("OpenFlames") as MeshInstance3D
	var source := item.get_node_or_null("FireSource") as Marker3D
	var ok := item.get_child_count() == 2 and fire != null and source != null
	ok = ok and source.position == fire.position and source.is_in_group("open_fire_source")
	ok = ok and fire.mesh.surface_get_material(0) is ShaderMaterial
	ok = ok and Gear.model(id) == preview and preview.get_faces().size() == faces
	if id == 549: # The oven mouth and loaves have no baked fire.
		ok = ok and item.mesh == preview
	else:
		ok = ok and item.mesh.get_faces().size() < faces
	if id in [530, 628]:
		# A stale imported depth mesh can erase the hood and supports in Forward+.
		var shadow := (item.mesh as ArrayMesh).shadow_mesh
		ok = ok and (not shadow or shadow.get_surface_count() == item.mesh.get_surface_count())
	if id == 1153:
		ok = ok and fire.position.distance_to(Vector3(0,.2,.173)) < .03
	var other := MeshInstance3D.new()
	other.mesh = preview
	Flames.mount(other, id)
	ok = ok and other.mesh == item.mesh and other.get_node("OpenFlames").mesh == fire.mesh
	item.free()
	other.free()
	return ok
