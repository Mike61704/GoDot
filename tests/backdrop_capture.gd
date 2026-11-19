extends Node3D
## M6c gate (t_0949d991): the pre-rendered title BACKDROP source. Renders
## the real seed-1337 world at Pretty settings (fog+sky+textures consumers
## lit by a temporary user://settings.cfg — displaced and restored at exit
## so pin sweeps keep running no-file) and picks the best of a 6-pose
## scenic battery (lakeshore eye-levels, east bluff, west long shot, north
## ridge, low aerial) with IN-ENGINE pixel metrics, saving
## assets/menu_bg.png. Physics-ray ground probes place every vantage (no
## guessed y's): the M3a2 STONEPROBE pattern.
##
##   <editor> --path . res://tests/backdrop_capture.tscn
##
## Aesthetic contract (what "scenic" means in measurable pixels — two
## burned lessons: v1's raw-uniq pick became "a random hillside
## screenshot" on the vision pass; v3's sky-band classifier was void BY
## DESIGN, because the M6 sky shader fades to the fog color, so sky and
## fogged far terrain are the SAME pixels and no band metric can separate
## them): WATER present (whole-frame blue share 8-60% — the hero
## composition is the east-bluff panorama ~55% lake), terrain not
## dominant (green share <= 70%), exposure in band (mean luma 90-215 —
## kills the dusk-dark shore shots), full-bleed (zero all-black rows/
## cols), rich (uniq > 800 as a floor, NOT as the score — v3's uniq term
## ~1e4 swamped every composition bonus). Scoring = pass gate +
## composition bonus only; the final aesthetic call stays with the
## vision pass and Mike (standing hard rule: the human is the judge of
## generations; every pose renders to artifacts/menu_bg_p<N>.png so all
## candidates — winner or not — are deliverable).
##
## Among passing candidates the bonus ranks: water share toward 0.45
## (capped 1200), luma toward 130 (capped 400), green dominance penalized
## at 3000 — deliberately heavy so grass-ramp shots cannot out-rank the
## lake panorama (v3's exact mis-pick).
##
## Prints BACKDROP_METRICS per pose, then BACKDROP_OK <path> preset=..
## pose=.. size=.. uniq=.. black_rows=0 meanlum=.. water=.. green=..
## score=.. sha256=.. exit 0; any failure BACKDROP_FAIL + exit 1/2. The
## whole region mount build (~9 s) is the M2 capture_view idiom:
## scripted_drive (frozen physics), no HUD (show_hud default false),
## legacy serial full-window; water shimmer is FRAME-counted, so each
## (preset, pose) pair re-renders byte-identically (reproducible asset).

const OUT := "res://assets/menu_bg.png"
const POSE_PNG_FMT := "res://artifacts/menu_bg_p%d.png"
# Vision-pass verdict (blunt, all candidates): the menu CenterBox + panel
# column dead-center the LEFT 60% of every frame, yet every lake/shore/
# focal silhouette in the winning shots sat left-of-center — "the
# composition is backwards for the layout". Reshoot cost vs salvage: a
# horizontal mirror puts the scenery payload in the RIGHT third and the
# monotonous grass behind the panel for TWO lines. Yawed reshoots of the
# same stand would have needed new pose math AND fresh LOS proofs; a
# mirrored voxel render stays a faithful render of the same world
# (parity flip of a light-omnidirectional overcast frame — shadows are
# ambient-only here, nothing to un-mirror). Winner-only; the flip is
# recorded in BACKDROP_OK and the pre-flip pose pngs remain as evidence.
const FLIP_WINNER_H := true
const CANON_CFG := "user://settings.cfg"
const FRAMES_PER_POSE := 60
const UNIQ_MIN := 800
const MEANLUM_MIN := 90.0
const MEANLUM_MAX := 215.0
# WATER_MIN raised 0.08 -> 0.25 after the vision pass: 17%-water shots
# (p1) rendered "sand/ice", not a legible lake — a title backdrop whose
# hero element is ambiguous fails the word "scenic" outright.
const WATER_MIN := 0.25
const WATER_MAX := 0.60
const GREEN_MAX := 0.70

# Candidate vantage (x, z, eye-above-probed-ground) + shared look target.
# Lake (174,160) is LOS-proven scenery per the capture_view.gd header.
# South/east shore stands put WATER (not a grass ramp) in the foreground;
# the east-bluff stand (214,120 up 8) is the panorama hero candidate;
# ridge/aerial shots survey the whole map (v1-era rejects: too green or
# too much map-screenshot, kept for evidence only).
const STANDS := [
	{"x": 186.0, "z": 142.0, "up": 1.2},
	{"x": 196.0, "z": 116.0, "up": 1.2},
	{"x": 214.0, "z": 120.0, "up": 8.0},
	{"x": 118.0, "z": 96.0, "up": 1.6},
	{"x": 150.0, "z": 26.0, "up": 3.0},
]
const TARGET := Vector3(174.0, 0.0, 160.0)  # lake center column
const AERIAL_UP := 16.0                     # low aerial over the highest ground

const WRG := preload("res://scripts/world_root.gd")

var wr
var _tick := 0
var _frames := 0
var _stage := 0               # preset_idx * poses_per + pose_idx
var _done := false
var _presets: Array = []      # gfx-capable presets (today: ["Pretty"])
var _poses: Array = []        # resolved {spawn,yaw_deg,pitch_deg}
var _probed := false
var _cfg_saved := ""          # canonical cfg bytes we displaced (if any)
var _best_score := -1e18
var _best_img = null
var _best_pose := -1
var _best_preset := ""


func _ready() -> void:
	get_window().borderless = true
	get_window().size = DisplayServer.screen_get_size()
	get_window().position = Vector2i.ZERO
	# Every PRESETS entry with textures+sky+fog lit renders (Balanced/Fast
	# lack fog and/or sky -> scenery-flat -> skipped). Today only Pretty
	# qualifies; the loop stays so a future gfx preset is swept for free.
	# The shader is NOT a settings key (WorldConfig's BEAUTIFUL default
	# rides in every cluster), so presets differ only in fog + view.
	for pname in SettingsStore.PRESETS.keys():
		var cluster: Dictionary = SettingsStore.PRESETS[pname]
		if bool(cluster.get("graphics/textures", false)) \
				and bool(cluster.get("graphics/sky", false)) \
				and bool(cluster.get("graphics/fog", false)):
			_presets.append(pname)
	if _presets.is_empty():
		_fail("no gfx-capable presets in SettingsStore.PRESETS", 1)
		return
	# Displace any pre-existing canonical cfg (host state!) and restore at
	# exit: pin sweeps run no-file, and Mike's machine must not inherit a
	# settings.cfg from a capture harness.
	if FileAccess.file_exists(CANON_CFG):
		var rf := FileAccess.open(CANON_CFG, FileAccess.READ)
		if rf != null:
			_cfg_saved = rf.get_buffer(rf.get_length()).get_string_from_ascii()
	_apply_preset(0)
	wr = WRG.new()
	var wwin: Array[int] = [0, 16, 0, 16]
	wr.walk_window = wwin
	wr.scripted_drive = true
	wr.make_player = true
	wr.world_seed = WorldConfig.DEFAULT_SEED
	wr.save_root = "res://cache/m6c_bg_seed"
	add_child(wr)
	assert(wr.player != null, "player missing after add_child")
	wr.player.rotation = Vector3.ZERO


func _apply_preset(i: int) -> void:
	SettingsStore.apply_preset(String(_presets[i]))


func _probe_ground(x: float, z: float) -> float:
	# 4.7 GDScript: wr is untyped (WorldRoot instance), so every call on it
	# yields Variant — `:=` refuses inference ("value doesn't have a set
	# type"). Annotate the two space-query locals explicitly.
	var space: PhysicsDirectSpaceState3D = wr.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 63.9, z), Vector3(x, 1.0, z))
	q.exclude = [wr.player.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return 32.0
	return float(hit.position.y)


func _make_pose(x: float, eye_y: float, z: float, aim_y: float) -> Dictionary:
	var d := Vector3(TARGET.x, aim_y, TARGET.z) - Vector3(x, eye_y, z)
	var hd := sqrt(d.x * d.x + d.z * d.z)
	return {
		"spawn": Vector3(x, eye_y - 0.7, z),
		"yaw_deg": rad_to_deg(atan2(-d.x, -d.z)),
		"pitch_deg": rad_to_deg(atan2(aim_y - eye_y, hd)),
	}


func _resolve_poses() -> void:
	_probed = true
	# 4.7: const Dictionaries are DEEPLY read-only ("Dictionary is in
	# read-only state" abort at s[...]=) — probe results go to a local
	# array; STANDS is only ever read from here on.
	var gmax := 32.0
	var grounds: Array[float] = []
	for s in STANDS:
		var g := _probe_ground(float(s["x"]), float(s["z"]))
		grounds.append(g)
		if g > gmax:
			gmax = g
	var aim := _probe_ground(TARGET.x, TARGET.z) + 1.0
	for i in STANDS.size():
		_poses.append(_make_pose(float(STANDS[i]["x"]), grounds[i] + float(STANDS[i]["up"]),
			float(STANDS[i]["z"]), aim))
	_poses.append(_make_pose(128.5, gmax + AERIAL_UP, 150.5, aim))
	print("BACKDROP_PROBED presets=%s poses=%d gmax=%.2f lake_aim=%.2f" % [
		str(_presets), _poses.size(), gmax, aim])
	_set_pose(0)  # v1 ending kept: stage-0's 60-frame warm must render pose 0,
	# not the default camera (measuring an unset pose shifts the whole battery)


func _cur_preset(stage: int) -> String:
	return String(_presets[int(stage / _poses.size())])


func _set_pose(stage: int) -> void:
	var p: Dictionary = _poses[stage % _poses.size()]
	var sp: Vector3 = p["spawn"]
	wr.spawn_point = sp
	wr.spawn_valid = true
	wr.player.position = sp
	wr.player.rotation = Vector3.ZERO
	wr.player.rotation.y = deg_to_rad(float(p["yaw_deg"]))
	var cam: Camera3D = wr.player.get_node("Camera3D")
	cam.rotation.x = deg_to_rad(float(p["pitch_deg"]))
	_frames = 0
	print("BACKDROP_POSE preset=%s %d yaw=%.1f pitch=%.1f eye=(%.1f,%.1f,%.1f)" % [
		_cur_preset(stage), stage % _poses.size(), float(p["yaw_deg"]),
		float(p["pitch_deg"]), sp.x, sp.y + 0.7, sp.z])


func _physics_process(_dt: float) -> void:
	_tick += 1
	if _tick == 4 and not _probed:
		_resolve_poses()


func _process(_dt: float) -> void:
	if _done:
		return
	_frames += 1
	# watchdog BEFORE the poses gate: if pose resolution aborted (script
	# error) the process would otherwise render nothing forever.
	if _frames > 3600:
		_fail("watchdog frames (stage %d)" % _stage, 2)
		return
	if _poses.is_empty():
		return
	if _frames < FRAMES_PER_POSE:
		return
	_measure_and_score(_stage)
	_stage += 1
	if _stage >= _presets.size() * _poses.size():
		_finalize()
		return
	if _stage % _poses.size() == 0:
		_apply_preset(int(_stage / _poses.size()))
	_set_pose(_stage)


func _fail(msg: String, code: int) -> void:
	_cleanup_cfg()
	print("BACKDROP_FAIL ", msg)
	get_tree().quit(code)


func _cleanup_cfg() -> void:
	# leave the host exactly as we found it: restore displaced content, else
	# remove the file we created (no-file contract for pin sweeps).
	if _cfg_saved != "":
		var wf := FileAccess.open(CANON_CFG, FileAccess.WRITE)
		if wf != null:
			wf.store_string(_cfg_saved)
	else:
		DirAccess.remove_absolute(CANON_CFG)


func _measure_and_score(stage: int) -> void:
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	var uniq := {}
	var lum_sum := 0.0
	var n := 0
	var black_rows := 0
	var black_cols := 0
	var water_hit := 0
	var green_hit := 0
	var y := 0
	var x := 0
	var idx := 0
	var all_black := false
	# one stride-2 pass: uniq + luma + water/green shares (whole frame —
	# NO sky band, see header: sky == fog color in this engine by design).
	while y < h:
		all_black = true
		x = 0
		while x < w:
			idx = (y * w + x) * 4
			var r: int = data[idx]
			var g: int = data[idx + 1]
			var b: int = data[idx + 2]
			if r != 0 or g != 0 or b != 0:
				all_black = false
			uniq[(r << 16) | (g << 8) | b] = true
			lum_sum += 0.299 * float(r) + 0.587 * float(g) + 0.114 * float(b)
			n += 1
			# grass/leaf = green-dominant; water = distinctly blue over
			# green and red (the lake's teal-blue; far-shore trees never
			# classify as water — they are green-dominant)
			var is_green := g > r and g > b
			if b > g + 8 and b > r:
				water_hit += 1
			if is_green:
				green_hit += 1
			x += 2
		if all_black:
			black_rows += 1
		y += 2
	# full-bleed proof: zero entirely-black columns (row stride 4)
	x = 0
	while x < w:
		all_black = true
		y = 0
		while y < h:
			idx = (y * w + x) * 4
			if data[idx] != 0 or data[idx + 1] != 0 or data[idx + 2] != 0:
				all_black = false
				break
			y += 4
		if all_black:
			black_cols += 1
		x += 1
	# 4.7: min()/max() builtins return Variant EVEN for two-float args —
	# unwrapped they poison every downstream `:=` ("value doesn't have a
	# set type"). float()-wrap every one.
	var meanlum := lum_sum / float(max(1, n))
	var water_frac := float(water_hit) / float(max(1, n))
	var green_frac := float(green_hit) / float(max(1, n))
	var pass_legs: bool = uniq.size() > UNIQ_MIN and black_rows == 0 and black_cols == 0 \
		and meanlum >= MEANLUM_MIN and meanlum <= MEANLUM_MAX \
		and water_frac >= WATER_MIN and water_frac <= WATER_MAX \
		and green_frac <= GREEN_MAX
	# composition bonus ONLY (v3 lesson: adding uniq ~1e4 swamped these and
	# let a 66%-grass hillshot out-rank the east-bluff lake panorama; uniq
	# is a floor now, not a score term). Water toward 0.45 = the hero
	# panorama share; luma toward 130; green dominance punished at 3000.
	var wb := (1.0 - float(min(1.0, abs(water_frac - 0.45) / 0.30))) * 1200.0
	var lb := (1.0 - float(min(1.0, abs(meanlum - 130.0) / 85.0))) * 400.0
	var score := 100000.0 + wb + lb - green_frac * 3000.0
	if not pass_legs:
		score = -1e12
	print("BACKDROP_METRICS preset=%s pose=%d size=%dx%d uniq=%d black_rows=%d black_cols=%d meanlum=%.1f water=%.4f green=%.3f pass=%s score=%.0f" % [
		_cur_preset(stage), stage % _poses.size(), w, h, uniq.size(), black_rows,
		black_cols, meanlum, water_frac, green_frac, str(pass_legs), score])
	# every pose persists for the vision pass + card evidence (ignored
	# artifacts/ dir; the WINNER additionally lands in assets/ as the pin)
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	img.save_png(POSE_PNG_FMT % (stage % _poses.size()))
	if score > _best_score:
		_best_score = score
		_best_img = img
		_best_pose = stage % _poses.size()
		_best_preset = _cur_preset(stage)


func _finalize() -> void:
	if _best_img == null or _best_score < -1e11:
		_fail("no candidate passed the scenic contract (battery metrics above)", 1)
		return
	DirAccess.make_dir_recursive_absolute("res://assets")
	var _flip_done = ""
	if FLIP_WINNER_H:
		const FLIP_METHODS := ["flip_x", "transpose_yflip"]  # 4.4 kept
		# flip_x; a 4.5+ hard-removal is covered by the transpose_yflip
		# alias (Godot merged the Image flip/rotate set into the transpose
		# family in 4.5). "flip_h" was NEVER a 4.x Image method (that's
		# Node2D's property) — the 20:25 battery died in _finalize on
		# exactly this and the abort cascade polluted the pose pngs (OOB
		# re-measure loop). Probe, call, record.
		for m: String in FLIP_METHODS:
			if _best_img.has_method(m):
				_best_img.call(m)
				_flip_done = m
				break
		if _flip_done == "":
			_fail("no Image horizontal-flip method (tried %s)" % str(FLIP_METHODS), 1)
			return
	if _best_img.save_png(OUT) != OK:
		_fail("save err path=" + OUT, 1)
		return
	var bytes := FileAccess.get_file_as_bytes(OUT)
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(bytes)
	print("BACKDROP_OK ", OUT, " preset=", _best_preset, " pose=", _best_pose,
		" flip=", _flip_done if _flip_done != "" else "none",
		" size=", _best_img.get_width(), "x", _best_img.get_height(),
		" bytes=", bytes.size(), " score=", _best_score,
		" sha256=", hc.finish().hex_encode())
	_cleanup_cfg()
	_done = true
	get_tree().quit(0)
