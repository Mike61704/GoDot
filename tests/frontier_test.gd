extends SceneTree
const Models := preload("res://scripts/frontier_assets.gd")
var failed := false


func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failed = true


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var ids := range(250,266) + [302,303,309,310] + range(500,634)
	var arm := ArmView.new()
	arm.setup()
	root.add_child(arm)
	for id in ids:
		var model := Models.model(id)
		check(model != null, "No mesh for %d" % id)
		if id >= 586:
			var bounds := model.get_aabb()
			check(bounds.size.is_finite() and bounds.size[bounds.size.min_axis_index()] > 0, "Architecture bounds %d" % id)
			if id in [586,587,588,589,608]:
				check(is_equal_approx(bounds.size.x,1.0), "Wall spacing %d" % id)
		var icon := Items.icon(id)
		check(icon != null and icon.get_size() == Vector2(64,64), "Missing icon %d" % id)
		arm.set_held_item(id)
		var held := arm._held.get_child(0) as MeshInstance3D
		check(held != null and held.mesh == model, "Hand fallback %d" % id)
		var grip: Array = Items.prop(id,"grip_units",[])
		if grip.size() == 3:
			var socket := Vector3(grip[0],grip[1],grip[2])/32.0
			for frame in 18:
				check((held.transform * socket).length() < .0001, "Grip offset %d" % id)
				arm.tick_swing(1.0/60,0,true)
		var drop := ItemDrop.new()
		drop.setup(id,1,Vector3.ZERO)
		check(drop._mesh.get_child_count() == 1 and drop._mesh.get_child(0).mesh == model,
			"Drop fallback %d" % id)
		drop.free()
	for crop in ["wheat","flax","carrot"]:
		var prev := 0.0
		for stage in 4:
			var scene := load("res://assets/models/crop_%s_%d.glb" % [crop,stage]) as PackedScene
			var plant := scene.instantiate()
			var part: MeshInstance3D = plant.find_children("*","MeshInstance3D",true,false)[0]
			var box := part.get_aabb()
			check(box.size.y > prev and absf(box.position.y)<.05, "Crop scale "+crop+str(stage))
			prev = box.size.y
			plant.free()
	check(Blocks.NAMES.size() == Blocks.COUNT and Blocks.PALETTE.size() == Blocks.COUNT, "Block registry")
	check(TexturesPBR.atlas_size() == Vector2i(TexturesPBR.COUNT*TexturesPBR.PITCH, TexturesPBR.PITCH), "PBR extent")
	for id in range(Blocks.Id.LOG_WALL,Blocks.Id.ASHLAR+1):
		check(Items.is_block(id) and Blocks.is_solid(id) and Blocks.break_time(id)>0, "Missing block %d" % id)
		check(Blocks.particle_count(id)>0 and PlayerInventory.resolve_drop(id,Vector3i.ZERO)==[id,1], "Drop %d" % id)
		for face in 6:
			var tile := TexturesPBR.tile_for(id,face)
			check(tile>=0 and tile<TexturesPBR.COUNT, "Tile %d" % id)
	if not failed:
		print("FRONTIER_OK models=",ids.size()," blocks=7")
	quit(int(failed))
