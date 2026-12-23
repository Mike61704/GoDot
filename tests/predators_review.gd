extends SceneTree
const Animals = preload('res://scripts/fauna.gd')

func _initialize(): run.call_deferred()

func run():
	root.size=Vector2i(1200,660)
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(0,2.2,6)
	camera.look_at(Vector3(0,.65,0))
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=5.45
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-54,32,0)
	sun.shadow_enabled=true
	root.add_child(sun)
	var floor_mesh:=MeshInstance3D.new()
	floor_mesh.mesh=PlaneMesh.new()
	floor_mesh.scale=Vector3.ONE*12
	floor_mesh.material_override=StandardMaterial3D.new()
	floor_mesh.material_override.albedo_color=Color('78835a')
	root.add_child(floor_mesh)
	var kinds:=OS.get_cmdline_user_args()
	if kinds.is_empty(): kinds=PackedStringArray(['wolf','coyote','bear','alligator'])
	var ok:=true
	for i in kinds.size():
		if kinds[i] not in Animals.Predators.KINDS:
			ok=false
			continue
		for row in 2:
			var animal:=Animals.create(kinds[i])
			root.add_child(animal)
			animal.position=Vector3((i-1.5)*2.22,0,3.9 if row else -3.9)
			animal.rotation.y=-1.35 if row else -.48
			var jaw:=animal.get_node_or_null('Body/Neck/Head/Jaw')
			if jaw:
				animal.set_meta('snarl',float(row))
				Animals.pose(animal,.8,0)
				ok=ok and (jaw.rotation.z<-.25 if row else is_zero_approx(jaw.rotation.z))
			else: ok=false
	await RenderingServer.frame_post_draw
	var path:=ProjectSettings.globalize_path('user://predators.png')
	ok=root.get_texture().get_image().save_png(path)==OK and ok
	print(path,' PREDATORS_POSE_OK' if ok else ' FAIL missing articulated jaws')
	quit(0 if ok else 1)
