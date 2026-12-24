extends RefCounted
## Presentation only; no bodies, scripts, audio or lights on preview meshes.
const RoofEdge = preload("res://scripts/roof_edge.gd")
const Torch = preload("res://scripts/torch_model.gd")
const Gear = preload("res://scripts/frontier_assets.gd")
const GREEN := Color(.19, 1, .37, .56)
const RED := Color(1, .16, .09, .56)
var rotatable := false
var prompt := ""
var ghost: MeshInstance3D
var tint := StandardMaterial3D.new()
var cube := BoxMesh.new()

func clear(world) -> void:
	rotatable = false
	prompt = ""
	if ghost: ghost.hide()
	if world._living: world._living.decor.hide_preview()

func _show_mesh(world, mesh: Mesh, pose: Transform3D, valid: bool) -> void:
	if not ghost:
		ghost = MeshInstance3D.new()
		ghost.name = "BuildGhost"
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ghost.material_override = tint
		world.add_child(ghost)
	ghost.mesh = mesh
	ghost.transform = pose
	tint.albedo_color = GREEN if valid else RED
	ghost.show()

# Check reach before scanning the settlement for occluders. strike(false) only probes.
func actor_in_front(world, cam: Camera3D, reach: float) -> bool:
	var live = world._living
	if not live or live.actors.is_empty() or not live.strike(cam, reach, false, true): return false
	var hit: Dictionary = world._dismantle.aim(live.decor, cam, reach)
	return hit.is_empty() or live.strike(cam, hit.get("dist", reach), false, true)

func aim(world, cam: Camera3D, id: int, ray: Dictionary) -> Dictionary:
	if id == 525 and world._living:
		return preload("res://scripts/candle_mount.gd").aim(world, cam, ray)
	return RoofEdge.aim(world, cam, id, ray)

func update(world, cam: Camera3D, ray: Dictionary) -> void:
	var live = world._living
	if not world._inventory or not cam or not world.player.captured() or world.player.inventory_open or (live and live.guarding) or world._lmb_held:
		clear(world)
		return
	var id: int = world._inventory.selected_id()
	var look := -cam.global_basis.z
	var furnishing: bool = live != null and id in live.decor.IDS
	var torch := Items.place_entity(id) == "torch"
	if furnishing and id in live.decor.FLOATS:
		ray = world.raycast_voxel(cam.global_position, look, world.REACH, true, true, true)
	ray = aim(world, cam, id, ray)
	if ray.is_empty() or not (furnishing or torch or (id > 0 and id < Blocks.COUNT)):
		clear(world)
		return
	if actor_in_front(world, cam, ray.dist):
		clear(world)
		return
	var cell: Vector3i = world._build_cell(id, ray.block, ray.normal)
	var valid := false
	rotatable = false
	if furnishing:
		var decor = live.decor
		var feet: Vector3 = world.player.global_position - Vector3.UP * .85
		valid = decor.preview(id, cell, ray.get("roof_look", look), feet, ray.normal)
		if decor.current_id == id:
			if ghost: ghost.hide()
			decor.tint.albedo_color = GREEN if valid else RED
			# Side mounts face their support, including side eaves.
			rotatable = ray.normal.y != 0
		elif Gear.model(id):
			# Unsupported face: show the free-standing shape in red, never commit it.
			rotatable = true
			var plan: Array = decor.plan(id, cell, look)
			_show_mesh(world, Gear.model(id), Transform3D(Basis(Vector3.UP, plan[4]), Vector3(plan[1], plan[2], plan[3])), false)
		else:
			clear(world)
			return
	else:
		if live: live.decor.hide_preview()
		valid = world._can_build_cell(id, cell)
		if torch:
			if Torch._parts.is_empty(): Torch._build_parts()
			_show_mesh(world, Torch._parts.Handle, world._torch_pose(cell), valid)
		else:
			_show_mesh(world, cube, Transform3D(Basis.IDENTITY, Vector3(cell) + Vector3.ONE * .5), valid)
	prompt = "RMB Place" if valid else "Blocked"
	if ray.has("tabletop"):
		prompt += "   Tabletop"
	elif id == 525 and ray.normal.y == 0:
		prompt += "   Wall sconce"
	elif ray.has("roof_edge"):
		prompt += "   Roof overhang"
	elif furnishing and live.decor.eave_snapped():
		prompt += "   Wall snap"
	if rotatable:
		prompt += "   LMB/%s Rotate   Shift+LMB Mine" % OS.get_keycode_string(Bindings.key("rotate"))
