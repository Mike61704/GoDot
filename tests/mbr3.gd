extends SceneTree
## M6e-MENU-BOOT-REPRO v3: fully seed-relative. Boots through the menu chain
## (types 1336 into the seed box like Mike does), scans the column at
## x=12,z=-11 for its topmost solid, stands 3.5 blocks south of THAT height,
## looks at it, digs it, diffs pixels. All witnesses print.

const ROOT := "C:/Users/Mike6/AppData/Roaming/Godot/app_userdata/VoxelCraft/repro3/"
var wr = null
var pl = null
var si = null          # seed LineEdit
var _clicked := false
var _last_beat := -1
var _stage := 0
var _t0 := 0
var TY := -1           # topmost solid y at (12, ., -11)
var TX := 12
var TZ := -11

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	change_scene_to_file("res://scenes/menu.tscn")
	_t0 = Time.get_ticks_msec()

func _find_n(n: Node, nm: String) -> Node:
	if n.name == nm:
		return n
	for c in n.get_children():
		var r := _find_n(c, nm)
		if r != null:
			return r
	return null

func _census() -> void:
	var roots := 0
	var cams := 0
	var q: Array = [get_root()]
	while q:
		var c: Node = q.pop_front()
		if c.has_method("edit_block") and c.has_method("get_block_world"):
			roots += 1
		if c is Camera3D:
			cams += 1
		for ch in c.get_children():
			q.append(ch)
	print("MBR3 world-found roots=", roots, " cams=", cams, " t=", Time.get_ticks_msec())

func _wq(x: int, y: int, z: int) -> int:
	# read the LIVE mounted dict directly (bypasses worlds_ref, which only the
	# input gate refreshes) — identical semantics to WorldRoot._sample_world
	var mounted: Dictionary = wr.regions
	var cell := Vector2i(x >> 8, z >> 8)
	var rd = null
	for k in mounted.keys():
		if k == cell:
			rd = mounted[k]
			break
	if rd == null:
		return -1
	return WorldGen.block_at(rd, x & 255, y, z & 255)

func _process(_d: float) -> bool:
	var el := (Time.get_ticks_msec() - _t0) / 1000.0
	# phase A: menu -> click chain with seed typed like the human
	if wr == null or pl == null:
		if not _clicked:
			if el > 2.0:
				var sp := _find_n(get_root(), "SinglePlayerButton")
				if sp != null:
					(sp as Button).pressed.emit()
					si = _find_n(get_root(), "SeedInput") as LineEdit
					if si != null:
						si.text = "1336"
					var st := _find_n(get_root(), "StartButton")
					if st != null:
						(st as Button).pressed.emit()
						_clicked = true
						print("MBR3 chain clicked seed_typed=", si.text if si != null else "NO-SEED-BOX")
			elif el > 25.0:
				print("MBR3 FAIL menu-buttons"); quit(1); return false
		var found_wr: Node = null
		var found_pl: Node = null
		var q: Array = [get_root()]
		while q:
			var c: Node = q.pop_front()
			if found_wr == null and c.has_method("edit_block") and c.has_method("get_block_world"):
				found_wr = c
			if found_pl == null and c is CharacterBody3D:
				found_pl = c
			for ch in c.get_children():
				q.append(ch)
		if found_wr != null and wr == null:
			_census()
			wr = found_wr
			var _rd: Dictionary = wr.regions
			if _rd.size() > 0:
				var _k0 = _rd.keys()[0]
				print("MBR3 region-key type=", typeof(_k0), " val-type=", typeof(_rd[_k0]))
		if found_wr != null and pl == null:
			pl = found_pl
		if el > 120.0:
			print("MBR3 FAIL timeout"); quit(1)
		return false
	# phase B: find the column's top solid (region must be mounted to answer >0)
	if _stage == 0:
		var probe: int = _wq(TX, 50, TZ)  # REG_HEIGHT=64; y=64 was OOB -> -1 gate-trap
		if probe == -1:
			if int(el) != _last_beat and el > 5.0:
				_last_beat = int(el)
			var mounted: Dictionary = wr.regions
			var mcens: Array[String] = []
			for k in mounted.keys():
				mcens.append(str(k))
			mcens.sort()
			print("MBR3 beat t=%d UNMOUNTED cells=%s" % [int(el), str(mcens)])
			if el > 120.0:
				print("MBR3 FAIL region-never-mounted"); quit(1)
			return false
		for y in range(90, 1, -1):
			var v: int = _wq(TX, y, TZ)
			if v > 0:
				TY = y
				break
		if TY < 0:
			print("MBR3 FAIL column-all-air mid=", probe, " spawn77=", _wq(77, 62, 64)); quit(1)
		print("MBR3 column_top solid y=", TY, " mid64=", probe, " spawn77=", _wq(77, 62, 64))
		pl.global_position = Vector3(TX + 0.5, TY + 1.6 + 0.01, TZ + 4.5)
		if "view_yaw" in pl: pl.view_yaw = 0.0
		if "view_pitch" in pl: pl.view_pitch = deg_to_rad(-18.0)
		_stage = 1; _t0 = Time.get_ticks_msec()
		return false
	if el < 1.4:
		return false
	match _stage:
		1: _shot("a_solid"); _stage = 2; _t0 = Time.get_ticks_msec()
		2:
			var pre: int = _wq(TX, TY, TZ)
			wr.edit_block(TX, TY, TZ, 0)
			var post: int = _wq(TX, TY, TZ)
			print("MBR3 dig top y=", TY, " pre=", pre, " post=", post)
			_stage = 3; _t0 = Time.get_ticks_msec()
		3: _shot("b_break"); _stage = 4; _t0 = Time.get_ticks_msec()
		4:
			var pre2: int = _wq(TX, TY - 1, TZ)
			wr.edit_block(TX, TY - 1, TZ, 0)
			print("MBR3 dig2 y=", TY - 1, " pre=", pre2, " post=", _wq(TX, TY - 1, TZ))
			_stage = 5; _t0 = Time.get_ticks_msec()
		5: _shot("c_two"); _stage = 6; _t0 = Time.get_ticks_msec()
		6:
			var a := Image.load_from_file(ROOT + "a_solid.png")
			var b := Image.load_from_file(ROOT + "b_break.png")
			var c2 := Image.load_from_file(ROOT + "c_two.png")
			if a == null or b == null or c2 == null:
				print("MBR3 FAIL missing-shot"); quit(1); return true
			var ra: Image = a.get_region(Rect2i(a.get_width() / 2 - 120, a.get_height() / 2 - 90, 240, 180))
			var rb: Image = b.get_region(Rect2i(b.get_width() / 2 - 120, b.get_height() / 2 - 90, 240, 180))
			var rc: Image = c2.get_region(Rect2i(c2.get_width() / 2 - 120, c2.get_height() / 2 - 90, 240, 180))
			print("MBR3 verdict ab=%d bc=%d ac=%d (of %d)" % [_diff(ra, rb), _diff(rb, rc), _diff(ra, rc), 240 * 180])
			if _diff(ra, rb) < 50:
				print("MBR3 SMOKING_GUN FIRST_BREAK_INVISIBLE_ON_MENU_BOOT")
			else:
				print("MBR3 menu-boot pixels RESPOND -> disease is in the INPUT path (D1) or movement (D3)")
			quit(0)
	return false

func _diff(a: Image, b: Image) -> int:
	var n := 0
	for y in a.get_height():
		for x in a.get_width():
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				n += 1
	return n

func _shot(name: String) -> void:
	get_root().get_viewport().get_texture().get_image().save_png(ROOT + name + ".png")
	print("SHOT ", name)
