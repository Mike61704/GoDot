extends SceneTree
## Source-art audit. Run from the editor binary after the offline bake.
func _initialize() -> void:
	var ok := true
	var comparisons := 0
	for kind in ["albedo","normal","orm"]:
		var img := Image.new()
		var path: String = "res://assets/textures/atlas_pbr/atlas_"+kind+".png"
		if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
			quit(1)
			return
		for tile in TexturesPBR.COUNT:
			var x0 := tile*272+8
			var mismatch := 0
			for j in 256:
				if img.get_pixel(x0,j+8) != img.get_pixel(x0+255,j+8):
					mismatch += 1
				var top := x0
				var bottom := x0
				if tile == 3: # grass side joins grass above and dirt below
					top = 2*272+8
					bottom = 272+8
				if img.get_pixel(x0+j,8) != img.get_pixel(top+j,263) or img.get_pixel(x0+j,263) != img.get_pixel(bottom+j,8):
					mismatch += 1
				if tile in [18,19,20,21]:
					for axis in [0,1]:
						for edge in [0,1,2,3,4,5,6,7,248,249,250,251,252,253,254,255]:
							var q := Vector2i(j,edge) if axis == 0 else Vector2i(edge,j)
							if img.get_pixelv(q+Vector2i(x0,8)) != img.get_pixelv(q+Vector2i(8,8)):
								mismatch += 1
				comparisons += 1
			if mismatch:
				print("Mismatch ",kind," ",TexturesPBR.TILES[tile]," ",mismatch)
				ok = false
	print("TILES_OK checks=",comparisons) if ok else print("TILES_FAIL")
	quit(0 if ok else 1)
