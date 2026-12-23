extends SceneTree
const PALETTE := ["21527a","e5cf99","52b2cb","a9bd6d","387548","326463","719c85","d9ad64","ba6745","828c59","a5a2a0"]


func _initialize() -> void:
	run.call_deferred()


func caption(words: String,x: int,y: int,size: int,ink := "f4e8ca") -> void:
	var label := Label.new()
	label.text = words
	label.position = Vector2(x,y)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color(ink))
	root.add_child(label)


func run() -> void:
	root.size = Vector2i(1420,896)
	var field := WorldGen.new()
	field._setup(1337)
	var map := Image.create(1420,896,false,Image.FORMAT_RGB8)
	map.fill(Color("152532"))
	var last := PackedInt32Array()
	last.resize(1120)
	for y in 864:
		var west := 0
		for x in 1120:
			var sample := field.landscape((x-560)*4+128,(y-432)*4+128)
			var c := Color(PALETTE[sample.y])
			if sample.y == WorldGen.Biome.SEA:
				c = c.lerp(Color("4396b4"),smoothstep(56,89,sample.x))
			elif sample.y != WorldGen.Biome.RIVER:
				if sample.x>166:
					c = c.lerp(Color("f4f3eb"),smoothstep(166,216,sample.x))
				var shade := clampf((west+last[x]-2*sample.x)*.023,-.42,.42) if x*y>0 else 0.0
				c = c.lightened(shade) if shade>=0 else c.darkened(-shade)
			last[x] = sample.x
			west = sample.x
			map.set_pixel(16+x,16+y,c)
	for i in 11:
		map.fill_rect(Rect2i(1166,180+48*i,25,25),Color(PALETTE[i]))
		caption(WorldGen.BIOME_NAMES[i],1208,177+48*i,20)
	map.fill_rect(Rect2i(1166,773,200,4),Color.WHITE)
	caption("800 blocks",1166,785,18)
	caption("THE FRONTIER",1166,42,23,"ecc583")
	caption("Seed 1337",1166,82,23)
	caption("4,480 × 3,456 blocks",1166,119,18,"a8cbd0")
	var spawn := WorldRoot.find_spawn(WorldGen.generate_region(1337,0,0))
	var mark := Vector2i(576+(spawn.x-128)/4,448+(spawn.z-128)/4)
	for r in [7,5,2]:
		map.fill_rect(Rect2i(mark-Vector2i(r,r),Vector2i(r*2+1,r*2+1)),Color.WHITE if r==5 else Color("231d29"))
	var panel := TextureRect.new()
	panel.texture = ImageTexture.create_from_image(map)
	root.add_child(panel)
	root.move_child(panel,0)
	caption("■  Starting point",1166,708,17)
	for frame in 4:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/landscape_map.png"
	var err := root.get_texture().get_image().save_png(path)
	if err == OK:
		print("CAPTURE_OK ",path)
	quit(err)
