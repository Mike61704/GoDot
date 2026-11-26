extends Node3D
## M13l visual capture: render the held-item ICON SPRITE to PNGs so the
## orchestrator can eyeball orientation, size, and the swing arc (Mike 11-26:
## "oriented better and maybe slightly bigger, also the way the tool swing is
## wrong"). Run windowed (real GL, NOT --headless):
##   <editor> --path . --scene res://tests/held_capture.tscn
## Saves res://artifacts/held/<name>.png for each job, prints HELD_CAPTURE_DONE.

const FRAMES_PER := 45
const OUT_DIR := "res://artifacts/held"
const SWING_DUR := 0.35

# (name, item_id, swing_phase)  swing_phase < 0 => rest (upright)
const JOBS := [
	["iron_pickaxe", 103, -1.0],
	["iron_axe",     108, -1.0],
	["iron_shovel",  113, -1.0],
	["iron_sword",   202, -1.0],
	["swing_00",     103,  0.0],
	["swing_25",     103,  0.25],
	["swing_50",     103,  0.5],
	["swing_75",     103,  0.75],
]

var _av: Node3D = null
var _idx := 0
var _n := 0


func _ready() -> void:
	get_window().size = Vector2i(800, 450)
	get_window().position = Vector2i(0, 0)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.50, 0.65, 0.80)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var cam := Camera3D.new()
	cam.current = true
	cam.fov = 75.0
	cam.near = 0.01
	add_child(cam)
	var AVR := preload("res://scripts/arm_view.gd")
	_av = AVR.new()
	_av.setup()
	cam.add_child(_av)
	_apply_job_state()


func _apply_job_state() -> void:
	var job: Array = JOBS[_idx]
	var id: int = job[1]
	var phase: float = job[2]
	_av.set_held_item(id)
	if phase < 0.0:
		# rest: drive one idle step so _apply_transform sets the upright basis
		_av.tick_swing(0.016, 0.0, false)
	else:
		# mid-swing: pin the swing clock to this phase and recompute the basis
		_av._swinging = true
		_av._swing_t = SWING_DUR * phase
		_av._apply_transform()


func _process(_dt: float) -> void:
	_n += 1
	if _n < FRAMES_PER:
		return
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var img := get_viewport().get_texture().get_image()
	var out := "%s/%s.png" % [OUT_DIR, JOBS[_idx][0]]
	if img.save_png(out) != OK:
		print("HELD_CAPTURE_FAIL save path=", out)
		get_tree().quit(1)
		return
	print("HELD_CAP saved=%s id=%d phase=%.2f children=%d" % [JOBS[_idx][0], JOBS[_idx][1], JOBS[_idx][2], _av._held.get_child_count()])
	_idx += 1
	if _idx >= JOBS.size():
		print("HELD_CAPTURE_DONE n=%d" % JOBS.size())
		get_tree().quit(0)
		return
	_apply_job_state()
	_n = 0
