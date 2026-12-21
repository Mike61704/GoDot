extends SceneTree
## Optional HELD_CAPTURE writes the actual camera view with the source icons.
const TIERS := ["c97b3e", "79717a", "829fbb", "ec9f2e", "10babb"]

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.size = Vector2i(640,360)
	var camera := Camera3D.new()
	root.add_child(camera)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("829baa")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .72
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-38,0)
	root.add_child(sun)
	var arm := ArmView.new()
	arm.setup()
	camera.add_child(arm)
	var path := OS.get_environment("HELD_CAPTURE")
	var sheet := Image.create(1600,1500,false,Image.FORMAT_RGB8) if path else null
	var failed := []
	for row in 4:
		for tier in 5:
			var id: int = [101,106,111,200][row] + tier
			arm.set_held_item(id)
			var clock := ArmSwing.new()
			clock.configure(id)
			arm.tick_swing(0,0,false,clock)
			var mount := arm._held.get_node("ToolMount") as Node3D
			var grip := mount.find_child("Grip",true,false) as Node3D
			var part := mount.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
			var palette := {}
			var colors = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			if colors != null:
				for color: Color in colors: palette[color.to_html(false)] = true
			var expected := Color(TIERS[tier]).srgb_to_linear()
			var matched := false
			for hex in palette:
				var diff := Color(hex) - expected
				if maxf(absf(diff.r),maxf(absf(diff.g),absf(diff.b))) < .005: matched = true
			if not matched or palette.size() < 9 or not grip:
				failed.append(id)
			var pos := Vector2i(tier*320,row*300)
			if sheet:
				await capture(sheet,pos)
				var icon := Image.new()
				icon.load_png_from_buffer(FileAccess.get_file_as_bytes(Items.icon(id).resource_path))
				icon.convert(Image.FORMAT_RGB8)
				sheet.blend_rect(icon,Rect2i(Vector2i.ZERO,icon.get_size()),pos+Vector2i(6,6))
			clock.begin_swing()
			clock.tick(clock.contact)
			arm.tick_swing(clock.contact,0,true,clock)
			if grip and not grip.global_position.is_equal_approx(arm._hand.global_position): failed.append(id)
			if sheet and tier == 2: await capture(sheet,Vector2i(row*320,1200))
	if sheet and sheet.save_png(path) != OK: failed.append("capture")
	if failed:
		print("HELD_TOOLS56_FAIL tier palette or grip ",failed)
		quit(1)
		return
	print("HELD_TOOLS56_OK models=20")
	quit()


func capture(sheet: Image, pos: Vector2i) -> void:
	for frame in 3: await RenderingServer.frame_post_draw
	var view := root.get_texture().get_image()
	view.convert(Image.FORMAT_RGB8)
	sheet.blit_rect(view,Rect2i(297,60,320,300),pos)
