extends Node2D
## M6 gate (t_ee253a23): windowed proof of the main menu — boots the REAL
## res://scenes/menu.tscn (main_scene), renders it like the game will, and
## snaps artifacts/menu_capture.png after ~60 frames. Same session-0
## borderless procedure as tests/capture_view.gd (1024x768 virtual display:
## oversized windows get black pillarbox padding).
## Prints MENU_BOOT_MS (from the menu's own _process) + CAPTURE_OK with
## path/size/sha256. Run via the M6 matrix:
##   <editor> --path . res://tests/menu_capture.tscn

const FRAMES := 60
const OUT := "res://artifacts/menu_capture.png"

var _n := 0
var _captured := false
var menu  # GameMenu instance (node name "Menu")


func _ready() -> void:
	get_window().borderless = true
	get_window().size = DisplayServer.screen_get_size()
	get_window().position = Vector2i.ZERO
	menu = preload("res://scenes/menu.tscn").instantiate()
	add_child(menu)  # deferred _ready lands on the next frame (M4 lesson)


func _process(_dt: float) -> void:
	_n += 1
	if _n > 1500 and not _captured:  # ~25 s watchdog: never hang the pipeline
		print("CAPTURE_FAIL watchdog frames=%d" % _n)
		get_tree().quit(2)
		return
	if _n < FRAMES or _captured:
		return
	_captured = true
	if menu == null or not bool(menu.ready_built) or menu.find_child("TitleLabel", true, false) == null:
		print("CAPTURE_FAIL menu did not build")
		get_tree().quit(1)
		return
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
