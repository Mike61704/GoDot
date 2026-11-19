extends Node3D
## M2 gate 4: windowed eye-level capture on REAL generated terrain.
## Run: <editor> --path . --scene res://tests/capture_view.tscn
## Stands the player at a plateau edge (spawn override, LOS-proven by
## tests/probe_view.gd scratch run: 4751 clear views, winner (190,36,80)
## yaw 169 deg pitch -14 deg, lake water cell (174,160) at 86 m) and snaps
## artifacts/terrain_capture.png after ~90 rendered frames. Prints
## CAPTURE_OK with path + sha256. Purely a render proof; physics gates live
## in tests/integration_test.gd.

const FRAMES := 90
# M3a2 retune (t_8fa5ff84): chosen by physics-ray probe tests/_stone_probe.gd
# (STONEPROBE_OK eye=(198.50, 48.85, 42.50) yaw=4.7124 dist=1.62 nrm=(-1,0,0)
# N.L=0.574): eye-level lit eroded stone bank 1.5 m ahead. Camera eye sits
# +0.7 above STAND (body-center -> cam local 0.75 - 0.85 feet offset); pitch
# -38 puts the ray-validated stone band (y ~47.2..49.6) mid-frame.
const STAND := Vector3(198.5, 48.85, 42.5)
const YAW_DEG := -90.0
const PITCH_DEG := -38.0
const OUT := "res://artifacts/terrain_capture.png"

var _n := 0
var _captured := false
var wr  # WorldRoot


func _ready() -> void:
	# Borderless, exactly the virtual screen: the session-0 display is 1024x768
	# and oversized windows got engine-padded with black pillarbox strips.
	# A frame watchdog below catches any windowing hang (exit 2, visible fail).
	get_window().borderless = true
	get_window().size = Vector2i(1024, 768)
	get_window().position = Vector2i.ZERO
	var WRG := preload("res://scripts/world_root.gd")
	wr = WRG.new()
	# Full-region mount: with the ~75 deg FOV the old 84-col window showed its
	# own edge as black void columns at frame sides. Build ~9 s, one-off OK;
	# collision exists but is irrelevant (scripted_drive => frozen).
	var wwin: Array[int] = [0, 16, 0, 16]
	wr.walk_window = wwin
	wr.scripted_drive = true
	wr.spawn_point = STAND
	wr.spawn_valid = true
	add_child(wr)  # child _ready fires now (tree active): wr.player exists
	assert(wr.player != null, "player missing after add_child")
	wr.player.rotation = Vector3.ZERO
	wr.player.rotation.y = deg_to_rad(YAW_DEG)
	var cam: Camera3D = wr.player.get_node("Camera3D")
	cam.rotation.x = deg_to_rad(PITCH_DEG)


func _process(_dt: float) -> void:
	_n += 1
	if _n > 1500 and not _captured:  # ~25 s watchdog: never hang the pipeline
		print("CAPTURE_FAIL watchdog frames=%d" % _n)
		get_tree().quit(2)
		return
	if _n < FRAMES or _captured:
		return
	_captured = true
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	var img := get_viewport().get_texture().get_image()
	if img.save_png(OUT) != OK:
		print("CAPTURE_FAIL save err path=", OUT)
		get_tree().quit(1)
		return
	var bytes := FileAccess.get_file_as_bytes(OUT)
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(bytes)
	print("CAPTURE_OK ", OUT, " size=%dx%d bytes=%d sha256=%s" % [
		img.get_width(), img.get_height(), bytes.size(), hc.finish().hex_encode()])
	# Decode the saved PNG, so the gate measures the committed evidence.
	var decoded := Image.new()
	if decoded.load_png_from_buffer(bytes) != OK:
		print("CAPTURE_GRAIN_FAIL PNG decode")
		get_tree().quit(1)
		return
	# Orchestrator ruling: measure the whole saved 1024x768 frame.
	if decoded.get_size() != Vector2i(1024, 768):
		print("CAPTURE_GRAIN_FAIL expected 1024x768 got=", decoded.get_size())
		get_tree().quit(1)
		return
	var rect := Rect2i(Vector2i.ZERO, decoded.get_size())
	var colors := {}
	var changed := 0
	var pairs := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var pixel := decoded.get_pixel(x, y).to_rgba32()
			colors[pixel] = true
			if x + 1 < rect.end.x:
				pairs += 1
				if pixel != decoded.get_pixel(x + 1, y).to_rgba32():
					changed += 1
			if y + 1 < rect.end.y:
				pairs += 1
				if pixel != decoded.get_pixel(x, y + 1).to_rgba32():
					changed += 1
	var rate := float(changed) / float(pairs)
	var passed := colors.size() > 750 and rate > 0.05
	print("CAPTURE_GRAIN_%s frame=%s uniq=%d adjacent_change=%.4f%% pairs=%d" % [
		"OK" if passed else "FAIL", rect, colors.size(), rate * 100.0, pairs])
	get_tree().quit(0 if passed else 1)
