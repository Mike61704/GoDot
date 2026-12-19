extends SceneTree
## Offline final pass after tools/bake_atlas.py. No work on game startup.
const BASE := "res://assets/textures/atlas_pbr/atlas_"
const MAPS := ["albedo","normal","orm"]
const ORES := ["coal","iron","gold","diamond"]
const MINERALS := ["24232b","bc7350","eba72c","20cabc"]
const SIZE := 256
const GUT := 8
const STRIDE := SIZE + GUT*2


func _initialize() -> void:
	var atlases := []
	for kind in MAPS:
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(BASE+kind+".png")) != OK:
			quit(1)
			return
		atlases.append(image)
	var tiles := []
	for i in int(atlases[0].get_width() / STRIDE):
		var maps := []
		for atlas: Image in atlases:
			maps.append(atlas.get_region(Rect2i(i*STRIDE+GUT,GUT,SIZE,SIZE)))
		tiles.append(maps)
		if i in [3,18,19,20,21]:
			continue
		if i == 0:
			# Soften the high-contrast scored line that repeated across every
			# rock face. Keep the aggregate grain, including in ore host rock.
			for y in SIZE:
				for x in SIZE:
					var stone: Color = maps[0].get_pixel(x,y)
					var detail: Color = maps[0].get_pixel((x+129)%SIZE,(y+83)%SIZE)
					var k := 1.0 - smoothstep(.14,.36,stone.r)
					maps[0].set_pixel(x,y,stone.lerp(detail,.57*k))
					var n: Color = maps[1].get_pixel(x,y)
					maps[1].set_pixel(x,y,n.lerp(Color(.5,.5,1),.22+.33*k))
		if i == 15:
			# Replace the old isometric cube photograph with a single brushed face.
			for y in SIZE:
				for x in SIZE:
					var grain := .012*sin(y*17.9 + .4*sin(x*.26)) + .025*sin(y*.22+x*.035)
					var v := .64 + grain + .034*cos((x+y)*TAU/SIZE)
					maps[0].set_pixel(x,y,Color(v*.91,v*.97,v))
					maps[1].set_pixel(x,y,Color(.5,.5+grain,1))
					maps[2].set_pixel(x,y,Color(1,.39+grain,0))
		if i == 12:
			# Continuous end grain instead of four offset quarters.
			for y in SIZE:
				for x in SIZE:
					var d := Vector2(x-127.5,y-127.5)
					var radius := d.length() + 1.8*sin(d.angle()*5) + .7*sin(.18*d.x+.14*d.y)
					var ring := pow(.5+.5*cos(radius*.78),6)
					var wood := Color("bf8551").lerp(Color("754024"), ring*.69)
					maps[0].set_pixel(x,y,wood * (.9+.1*sin(radius*3.13)))
					maps[1].set_pixel(x,y,Color(.5+.09*d.normalized().x*ring,.5-.09*d.normalized().y*ring,1))
					maps[2].set_pixel(x,y,Color(1,.78,0))
		for layer in 3:
			var tile: Image = maps[layer]
			for axis in 2:
				_wrap(tile,axis,layer==0 and i in [0,1,2,4,5,6,7,10,11,13,16,17,22])
	# Use dense young leaves on sapling cubes and a cutout canopy on trees.
	var leaf: Image = tiles[13][0].duplicate()
	leaf.convert(Image.FORMAT_RGBA8)
	var luminance := PackedFloat32Array()
	for y in SIZE:
		for x in SIZE:
			luminance.append(leaf.get_pixel(x,y).get_luminance())
	luminance.sort()
	var threshold := luminance[int(luminance.size()*.22)]
	for y in SIZE:
		for x in SIZE:
			var pixel := leaf.get_pixel(x,y)
			pixel.a = 0.0 if pixel.get_luminance() < threshold else 1.0
			pixel.r *= 1.22
			pixel.g *= 1.33
			pixel.b *= 1.15
			leaf.set_pixel(x,y,pixel.clamp())
	if leaf.save_png(BASE+"foliage.png") != OK:
		quit(1)
		return
	# Grass cap and dirt below it share actual source texels with their neighbors.
	for x in SIZE:
		var h := 49 + 8*sin(x*TAU/64) + 5*cos(x*TAU/16) + 3*cos(x*TAU/8)
		for y in SIZE:
			var t := smoothstep(h-3,h+3,y)
			for layer in 3:
				var a: Image = tiles[2][layer]
				var b: Image = tiles[1][layer]
				tiles[3][layer].set_pixel(x,y,a.get_pixel(x,y).lerp(b.get_pixel(x,y),t))
	for layer in 3:
		_wrap(tiles[3][layer],0,false)
		for x in SIZE:
			tiles[3][layer].set_pixel(x,0,tiles[2][layer].get_pixel(x,0))
			tiles[3][layer].set_pixel(x,255,tiles[1][layer].get_pixel(x,255))
	for ore in 4:
		var maps := []
		for stone: Image in tiles[0]:
			maps.append(stone.duplicate())
		_deposit(maps,ore)
		tiles[18+ore] = maps
		var icon: Image = maps[0].duplicate()
		icon.resize(16,16,Image.INTERPOLATE_LANCZOS)
		if icon.save_png("res://assets/textures/raw16/"+ORES[ore]+"_ore.png") != OK:
			quit(1)
			return
	for layer in 3:
		var atlas: Image = atlases[layer]
		for i in tiles.size():
			var tile: Image = tiles[i][layer]
			# Wrap all four gutters including corners for filtering and mip levels.
			for dx in [-SIZE,0,SIZE]:
				for dy in [-SIZE,0,SIZE]:
					var dst := Vector2i(GUT+dx,GUT+dy)
					var r := Rect2i(dst,Vector2i(SIZE,SIZE)).intersection(Rect2i(0,0,STRIDE,STRIDE))
					atlas.blit_rect(tile,Rect2i(r.position-dst,r.size),r.position+Vector2i(i*STRIDE,0))
		if atlas.save_png(BASE+MAPS[layer]+".png") != OK:
			quit(1)
			return
	print("BAKE_OK tiles=%d layers=3" % tiles.size())
	quit()


func _wrap(img: Image, axis: int, level: bool) -> void:
	# Remove only the broad end-to-end lighting ramp. Keep local texture.
	var along := Vector2i.RIGHT if axis == 0 else Vector2i.DOWN
	var across := Vector2i.DOWN if axis == 0 else Vector2i.RIGHT
	if level:
		var delta := Color(0,0,0,0)
		for i in SIZE:
			for j in 14:
				var p := across*i
				delta += img.get_pixelv(p+along*j) - img.get_pixelv(p+along*(255-j))
		delta /= SIZE*14.0
		for i in SIZE:
			var offset := delta * (float(i)/255.0 - .5)
			for j in SIZE:
				var xy := along*i + across*j
				img.set_pixelv(xy,(img.get_pixelv(xy)+offset).clamp())
	for i in SIZE:
		for j in 9:
			var a := across*i + along*j
			var b := across*i + along*(255-j)
			var left := img.get_pixelv(a)
			var right := img.get_pixelv(b)
			var mid := (left+right)*.5
			var k := smoothstep(0,9,j)
			img.set_pixelv(a,mid.lerp(left,k))
			img.set_pixelv(b,mid.lerp(right,k))


func _deposit(maps: Array, ore: int) -> void:
	# Faceted mineral inclusions. All other pixels, including the entire
	# perimeter, are byte-identical to the stone tile in all three maps.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7927 + ore*157
	var base := Color(MINERALS[ore])
	for anchor in [Vector2(55,56),Vector2(170,61),Vector2(119,139),Vector2(65,202),Vector2(199,186)]:
		var center: Vector2 = anchor + Vector2(rng.randf_range(-15,15),rng.randf_range(-12,12))
		for chip in 8:
			var c := center + Vector2(rng.randf_range(-22,22),rng.randf_range(-17,17))
			var angle := rng.randf_range(-1.4,1.4)
			var radius := Vector2(rng.randf_range(6,18),rng.randf_range(4,10))
			for y in range(maxi(8,int(c.y)-26),mini(248,int(c.y)+27)):
				for x in range(maxi(8,int(c.x)-26),mini(248,int(c.x)+27)):
					var v := (Vector2(x,y)-c).rotated(angle)/radius
					var rock: Color = maps[0].get_pixel(x,y)
					var d := maxf(maxf(absf(v.x),absf(v.y)),absf(v.x)+absf(v.y)-.49)
					d += .09*sin(1.1*x+y*.55) + .07*sin(.91*y-x*.31) + .18*(rock.r-.4)
					if d > 1.12:
						continue
					var tilt := Vector2(roundf(v.x*1.8),roundf(v.y*1.8)).rotated(-angle)
					var shade := clampf(.9-.15*tilt.x-.21*tilt.y,.44,1.32)
					var col := base * (shade + rng.randf_range(-.13,.13) + .48*(rock.r-.4))
					if d > 1.0:
						col = rock*.5
					elif shade > 1.12:
						col = col.lerp(Color.WHITE,.12 if ore == 0 else .30)
					maps[0].set_pixel(x,y,col.clamp().lerp(rock,.22*smoothstep(.66,1.1,d)))
					var n := Vector3(.23*tilt.x,-.23*tilt.y,1).normalized()
					maps[1].set_pixel(x,y,Color(.5+.5*n.x,.5+.5*n.y,.5+.5*n.z))
					maps[2].set_pixel(x,y,Color(1,[.7,.54,.32,.21][ore],0))
