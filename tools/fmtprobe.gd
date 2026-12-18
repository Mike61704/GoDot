# One-shot probe: byte-per-pixel math on cached ctex = unambiguous format ID.
extends SceneTree


func _init() -> void:
	var files := {
		"atlas_albedo": "res://assets/textures/atlas_pbr/atlas_albedo.png",
		"atlas_normal": "res://assets/textures/atlas_pbr/atlas_normal.png",
		"atlas_orm": "res://assets/textures/atlas_pbr/atlas_orm.png",
		"grass_side": "res://assets/textures/pbr/grass_side.png",
	}
	for k in files:
		var tex: Texture2D = load(files[k])
		if tex == null:
			print("FMT ", k, " NULL")
			continue
		var img := tex.get_image()
		var px := img.get_width() * img.get_height()
		var f := img.get_format()
		var label := "raw%d" % f
		match f:
			Image.FORMAT_BPTC_RGBA:
				label = "BPTC_RGBA(BC7)"
			Image.FORMAT_ETC2_RGB8:
				label = "ETC2_RGB8"
			Image.FORMAT_ETC2_RGBA8:
				label = "ETC2_RGBA8"
			Image.FORMAT_RGBA8:
				label = "RGBA8(uncompressed)"
		print("FMT ", k, " ", img.get_size(), " fmt=", label, " bytes/px=%.3f" % (float(img.get_data().size()) / px))
	quit()
