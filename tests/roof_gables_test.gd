extends SceneTree

const Furnishings = preload("res://scripts/furnishings.gd")
const Gear = preload("res://scripts/frontier_assets.gd")
const Block = preload("res://scripts/block_model.gd")
var builder := Furnishings.new()
var failed := false

class Site:
	var _inventory:
		get: return self
	var kilns := {}
	var storage := {}
	func get_block_world(x, y, _z): return 30 if y == 98 and x >= 58 and x <= 63 else 0
	func is_creative(): return true
	func consume_place(id): return id in [598,843]

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func _run() -> void:
	var records := {}
	for x in range(58,64):
		for z in range(94,100):
			if x == 63: continue
			var y := 99 + mini(x-58,63-x)
			records[str(Vector3i(x,y,z))] = [598,x+.5,y,z+.5,0.0 if x<61 else PI]
	root.add_child(builder)
	var saved := records.duplicate(true)
	builder.setup(Site.new(), {"furniture": records})
	builder.stream(Vector3(61,95,97))
	_check(records == saved, "Remount changed the legacy furniture records")
	_check(builder.pieces.size() == 30, "Missing row must not be built for free")
	var count := 0
	for item in builder.pieces.values():
		for child in item.get_children():
			if child is MeshInstance3D:
				count += 1
				var bounds: AABB = item.transform * child.transform * child.mesh.get_aabb()
				var front := 99.0 if item.position.x > 63 else 100.0
				_check(bounds.size.z < .1 and bounds.size.y >= .99, "Infill must be thin and full height")
				_check(absf(bounds.get_center().z - 94) < .1 or absf(bounds.get_center().z - front) < .1,
					"Interior gable at %s" % bounds)
	_check(count == 10, "Expected both ends of every pitch, got %s" % count)
	for z in range(94,99):
		_check(builder.place(598,Vector3i(63,99,z),Vector3.LEFT,Vector3.ZERO),"Missing slope")
	var corner := Vector3i(63,99,99)
	var inset: MeshInstance3D = builder.pieces[str(corner + Vector3i.FORWARD)]
	_check(builder.place(598, corner, Vector3.LEFT, Vector3.ZERO), "Could not finish roof")
	_check(_ends(inset) == 0, "Extending roof left a partition")
	for z in range(94,100):
		for side in [Vector3i.LEFT,Vector3i.RIGHT]:
			var cell := Vector3i(57 if side.x < 0 else 64,98,z)
			_check(builder.place(843,cell,Vector3.FORWARD,Vector3.ZERO,side),"Eave did not attach")
	if OS.get_cmdline_user_args().size(): await _render(OS.get_cmdline_user_args()[0])
	builder.position = Vector3.ZERO
	_check(builder.take(str(corner)), "Could not retrieve roof")
	_check(_ends(inset) == 1, "Removing roof left an opening")
	builder.stream(Vector3(500,95,97))
	await process_frame
	_check(builder.pieces.is_empty(), "Unloading left pieces behind")
	for x in range(-2,1):
		records[str(Vector3i(x,99,0))] = [598,x+.5,99,.5,PI*.5]
	builder.stream(Vector3(0,99,0))
	for x in range(-2,1):
		var panel = builder.pieces[str(Vector3i(x,99,0))]
		_check(_ends(panel) == int(x != -1), "Rotated run has wrong ends")
	if not failed: print("ROOF_GABLES_OK")
	quit(int(failed))

func _ends(panel: MeshInstance3D) -> int:
	return panel.find_children("Gable*", "MeshInstance3D", false, false).size()

func place(mesh,pos,yaw=0.):
	var obj=MeshInstance3D.new()
	obj.mesh=mesh
	root.add_child(obj)
	obj.position=pos
	obj.rotation.y=yaw

func _render(prefix: String) -> void:
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=13
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color('9bbad4')
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.58
	cam.environment=env
	var sun=DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees=Vector3(-45,35,0)
	sun.light_energy=1.15
	sun.shadow_enabled=true
	var origin=Vector3(61,95,97)
	for x in range(54,68):
		for z in range(90,104):
			place(Block.cube(15 if x in range(59,63) and z in range(95,99) or x==61 and z==99 else 1), Vector3(x+.5,94.5,z+.5)-origin)
	for x in range(58,64):
		for z in range(94,100):
			var top=98+mini(x-58,63-x)
			for y in range(95,top+1):
				if z not in [94,99] and x not in [58,63] and y!=top: continue
				if x==61 and z==99 and y<97: continue
				if y==96 and ((x in [58,63] and z in [96,97]) or (z==94 and x==60) or (z==99 and x==59)):continue
				place(Block.cube(30 if y>=98 else 16 if y==97 else 15),Vector3(x+.5,y+.5,z+.5)-origin)
	builder.position = -origin
	place(Gear.model(500),Vector3(0,0,2.484375))
	for v in [[58.5,97,PI/2],[58.5,98,PI/2],[60,99.5,PI],[60,94.5,0],[63.5,96,-PI/2],[63.5,97,-PI/2]]: place(Gear.model(502),Vector3(v[0],96,v[1])-origin,v[2])
	for i in 3:
		cam.position = [Vector3(0,3.8,17),Vector3(9,9,15),Vector3(0,3.8,-17)][i]
		cam.look_at(Vector3(0,3.5,0))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(prefix+str(i)+".png") == OK, "capture failed")