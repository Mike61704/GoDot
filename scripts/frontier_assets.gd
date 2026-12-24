extends RefCounted
## Shared model for preview, hand and pickup. Imported meshes are shared resources.
## Door and window GLBs keep the left jamb as their local origin for future hinges.
static var _models := {}


const PACKS = [preload('res://scripts/architecture46.gd'), preload('res://scripts/interiors47.gd'),
	preload('res://scripts/nature48.gd'), preload('res://scripts/adventure49.gd')]
static func model(id: int) -> Mesh:
	if Items.royal(id):
		if not _models.has(id): _models[id] = preload('res://scripts/royal_gear.gd').build(id)
		return _models[id]
	if id >= 640 and id <= 644: return preload("res://scripts/travel_gear.gd").mesh(id)
	if id == 639: return preload("res://scripts/minecart.gd").mesh()
	if id == 637:
		if not _models.has(id): _models[id] = preload("res://scripts/bloomery.gd").new().build()
		return _models[id]
	if id>=1200 and id<1280: return preload('res://scripts/masonry522.gd').model(id)
	if id>=800 and id<1190: return PACKS[(id-800)/100].model(id)
	if id in preload('res://scripts/builder_shapes.gd').IDS: return preload('res://scripts/builder_shapes.gd').model(id)
	if id in range(730,736): return preload('res://scripts/bastion.gd').model(id)
	if not Items.is_item(id):
		return null
	var name := Items.item_name(id).to_snake_case().replace("golden_", "gold_")
	if not Items.prop(id, "display_mesh", false) and Items.category(id) not in ["armor", "building", "fitting"] and not name.ends_with("_ingot"):
		return null
	if not _models.has(id):
		var path := "res://assets/models/" + name + ".glb"
		if not ResourceLoader.exists(path, "PackedScene"):
			return null
		var source := (load(path) as PackedScene).instantiate()
		var part := source as MeshInstance3D
		if not part:
			var parts := source.find_children("*", "MeshInstance3D", true, false)
			if parts.size() == 1:
				part = parts[0]
		if part:
			_models[id] = part.mesh
		source.free()
	return _models.get(id)


static func fit(part: MeshInstance3D, size: float, center := Vector3.ZERO) -> void:
	var box := part.mesh.get_aabb()
	part.scale = Vector3.ONE * size / box.size[box.size.max_axis_index()]
	part.position = center - part.basis * box.get_center()
