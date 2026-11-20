extends SceneTree
## M6e-MENU-BOOT-REPRO v2: human chain end-to-end: menu.tscn -> emit
## SinglePlayer+Start pressed (seed box defaults to 1337) -> world arrives via
## the menu's OWN change_scene -> handshake -> edits -> center-diff.
## Leak census printed at first world sight (roots/cams).

const ROOT := "C:/Users/Mike6/AppData/Roaming/Godot/app_userdata/VoxelCraft/repro2/"
var wr = null
var pl = null
var _clicked := false
var _last_beat := -1
var _stage := 0
var _t0 := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	change_scene_to_file("res://scenes/menu.tscn")
	_t0 = Time.get_ticks_msec()

func _find_btn(n: Node, nm: String) -> Button:
	if n.name == nm and n is Button:
		return n as Button
	for c in n.get_children():
		var r := _find_btn(c, nm)
		if r != null:
			return r
	return null

func _click_menu_flow() -> bool:
	var sp := _find_btn(get_root(), "SinglePlayerButton")
	if sp == null:
		return false
	sp.pressed.emit()
	var st := _find_btn(get_root(), "StartButton")
	if st == null:
		return false
	st.pressed.emit()
	print("MENU_BOOT_REPRO menu chain clicked (single->start)")
	return true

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
	print("MENU_BOOT_REPRO world-found roots=", roots, " cams=", cams, " t=", Time.get_ticks_msec())

func _process(_d: float) -> bool:
	var el := (Time.get_ticks_msec() - _t0) / 1000.0
	if wr == null or pl == null:
		if not _clicked:
			if el > 2.0:
				_clicked = _click_menu_flow()
			elif el > 25.0:
				print("MENU_BOOT_REPRO FAIL menu-buttons-never-appeared"); quit(1); return false
		var q: Array = [get_root()]
		var found_wr: Node = null
		var found_pl: Node = null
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
		if found_wr != null and pl == null:
			pl = found_pl
		if el > 90.0:
			print("MENU_BOOT_REPRO FAIL timeout wr=", wr != null, " pl=", pl != null); quit(1)
		return false
	if _stage == 0:
		var near: int = wr.get_block_world(12, 30, -11)
		if near > 0:
			pl.global_position = Vector3(11.5, 34.6, -7.5)
			if "view_yaw" in pl: pl.view_yaw = 0.0
			if "view_pitch" in pl: pl.view_pitch = deg_to_rad(-25.0)
			_stage = 1; _t0 = Time.get_ticks_msec()
			print("MENU_BOOT_REPRO handshake OK")
		else:
			if int(el) != _last_beat and el > 5.0:
				_last_beat = int(el)
				print("MENU_BOOT_REPRO beat t=%d near=%d spawn=%d" % [int(el), near, wr.get_block_world(77, 62, 64)])
			if el > 90.0:
				print("MENU_BOOT_REPRO FAIL region-never-loaded"); quit(1)
		return false
	if el < 1.2:
		return false
	match _stage:
		1: _shot("a_solid"); _stage = 2; _t0 = Time.get_ticks_msec()
		2:
			wr.edit_block(12, 30, -11, 0)
			_stage = 3; _t0 = Time.get_ticks_msec()
		3: _shot("b_break"); _stage = 4; _t0 = Time.get_ticks_msec()
		4:
			wr.edit_block(11, 30, -11, 0)
			_stage = 5; _t0 = Time.get_ticks_msec()
		5: _shot("c_both"); _stage = 6; _t0 = Time.get_ticks_msec()
		6:
			var a := Image.load_from_file(ROOT + "a_solid.png")
			var c2 := Image.load_from_file(ROOT + "c_both.png")
			if a == null or c2 == null:
				print("MENU_BOOT_REPRO FAIL missing-shot"); quit(1); return true
			var ca := a.get_region(Rect2i(a.get_width() / 2 - 120, a.get_height() / 2 - 90, 240, 180))
			var cc := c2.get_region(Rect2i(c2.get_width() / 2 - 120, c2.get_height() / 2 - 90, 240, 180))
			var changed := 0
			for y in ca.get_height():
				for x in ca.get_width():
					if ca.get_pixel(x, y) != cc.get_pixel(x, y):
						changed += 1
			print("MENU_BOOT_REPRO verdict changed=", changed, " (direct-boot baseline was 4780)")
			if changed < 50:
				print("MENU_BOOT_REPRO SMOKING_GUN MENU_BOOT_KILLS_PIXELS")
			else:
				print("MENU_BOOT_REPRO menu-path pixels FINE -> suspects D1/D3/D4/D5 remain")
			quit(0)
	return false

func _shot(name: String) -> void:
	get_root().get_viewport().get_texture().get_image().save_png(ROOT + name + ".png")
	print("SHOT ", name)
