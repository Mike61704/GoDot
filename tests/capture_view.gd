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
const STAND := Vector3(190.5, 37.85, 80.5)  # feet = top_solid(190,80)+1+0.85
const YAW_DEG := 169.0
const PITCH_DEG := -14.0
const OUT := "res://artifacts/terrain_capture.png"

var _n := 0
var _captured := false
var wr  # WorldRoot


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	var WRG := preload("res://scripts/world_root.gd")
	wr = WRG.new()
	# View window: 84 columns covering the plateau edge + lake + far shore;
	# collision is built too but irrelevant (scripted_drive => frozen).
	var wwin: Array[int] = [9, 16, 2, 14]
	wr.walk_window = wwin
	wr.scripted_drive = true
	wr.spawn_point = STAND
	wr.spawn_valid = true
	add_child(wr)  # child _ready fires now (tree active): wr.player exists
	assert(wr.player != null, "player missing after add_child")
	wr.player.rotation = Vector3.ZERO
	wr.player.rotation.y = deg_to_rad(YAW_DEG)
	wr.player.get_node("Camera3D").rotation.x = deg_to_rad(PITCH_DEG)


func _process(_dt: float) -> void:
	_n += 1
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
	get_tree().quit()
