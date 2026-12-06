extends Node3D
## Isolation: GLB alone, camera at +Z looking at origin. Prints GLB_ISO_DONE.

func _ready() -> void:
	get_window().size = Vector2i(600, 600)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.5, 0.65, 0.8)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var cam := Camera3D.new()
	cam.current = true
	cam.position = Vector3(0, 0, 2.2)
	add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, -30, 0)
	light.light_energy = 1.2
	add_child(light)
	var model_path := "res://assets/models/iron_pickaxe.glb"
	if OS.has_environment("GLB_ISO_MODEL"):
		model_path = OS.get_environment("GLB_ISO_MODEL")
	var out_path := "res://artifacts/held/glb_iso.png"
	if OS.has_environment("GLB_ISO_OUT"):
		out_path = OS.get_environment("GLB_ISO_OUT")
	var sc: PackedScene = load(model_path)
	var inst: Node3D = sc.instantiate()
	# auto-fit: center + scale max AABB dim to 1.6 so any pack's scale normalizes
	var aabb := AABB()
	var first := true
	for g in inst.find_children("*", "GeometryInstance3D"):
		if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
			var gi: GeometryInstance3D = g
			var gb: AABB = gi.get_aabb()
			var xf: Transform3D = inst.global_transform.affine_inverse() * gi.global_transform
			gb = xf * gb
			if first:
				aabb = gb; first = false
			else:
				aabb = aabb.merge(gb)
	if not first and aabb.size.length() > 0.001:
		var s := 1.6 / maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		inst.scale *= s
		inst.position = -(aabb.position + aabb.size / 2.0) * s
	# TEST: apply the same cull-override the game does
	for g in inst.find_children("*", "GeometryInstance3D"):
		if g is MeshInstance3D:
			var msh: Mesh = (g as MeshInstance3D).mesh
			for s in msh.get_surface_count():
				var m: Material = msh.surface_get_material(s)
				print("TEST surf ", s, " mat=", m, " is_std=", m is StandardMaterial3D)
				if m is StandardMaterial3D:
					var dup: StandardMaterial3D = (m as StandardMaterial3D).duplicate()
					dup.cull_mode = BaseMaterial3D.CULL_DISABLED
					(g as MeshInstance3D).set_surface_override_material(s, dup)
	add_child(inst)
	print("INST_GLOBAL_AFTER_ADD=", inst.get_global_transform())
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_path)
	print("GLB_ISO_DONE")
	get_tree().quit(0)
