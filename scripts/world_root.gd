class_name WorldRoot
extends Node3D
## M3b integration core (task t_5d4a7116): WorldGen + Mesher + Player +
## RegionIO wired into an INFINITE STREAMED world with real persistence
## around the player. Builds directly on the M2 contract; the legacy
## single-region path (streaming=false) remains byte-identical for every
## M2 gate (integration / persist / capture / movie).
##
## ## Streaming model (card scope 2-4):
## - regions: Dictionary Vector2i(rx, rz) -> RegionData, centered on the
##   player's region; load_radius=1 => 3x3 regions = 768x768 blocks of data.
## - Column meshes (16x16x64 merged, region-local coords, M2 shape) mount
##   under per-region Node3D origins (rx*256, 0, rz*256), lazily via a
##   distance-sorted task queue so ground under/near the player exists first.
## - Time-sliced: each physics frame does AT MOST one region load/generate
##   (>= ~300 ms, allowed by card) OR a batch of column meshes up to
##   frame_budget_ms; worst per-tick streamer work is measured + printed.
## - Regions beyond load_radius+unload_margin flush (dirty) then unload;
##   on unload + every flush_interval (20 s) dirty regions go through
##   RegionIO.save_region into seed-scoped dirs (WorldConfig).
## - Reload beats regenerate: a region file on disk is loaded IN PRIORITY of
##   WorldGen.generate_region — that is what makes persistence real.
## - Seam correctness: border columns are meshed with the neighbor-aware
##   Mesher (5th arg nbrs); when a region arrives or departs, the touching
##   edge columns of the surviving neighbors are requeued for rebuild, so
##   faces at shared planes are culled exactly once (no doubled walls).
##
## ## M5a perf revision (card t_8991da01, "kill the 1 fps boot"):
## - Two-phase boot: _ready synchronously materializes ONLY region (0,0) +
##   the one 16x16 column under the spawn player (boot-hold releases on real
##   ground within ~10 physics ticks, measured on the column's assembly —
##   the rest of the 3x3 ring streams AFTER the first rendered frame, with
##   the HUD "Generating world" overlay covering the fill-in).
## - WorkerThreadPool offload (streaming mode only; Mikes-PC profile in
##   docs/M5a_HANDOFF.md + tests/perf_bench.gd): region GEN is pure data
##   (splitmix + FastNoiseLite, zero scene access) and column geometry
##   (Mesher merge + trimesh, ~30 ms x ~2300 columns = the real bottleneck)
##   both run on pool workers; each worker writes its result into its own
##   refcounted slot dict and touches nothing else. Completion is polled
##   from main with WorkerThreadPool.is_task_completed; the main thread
##   ONLY assembles nodes (MeshInstance/StaticBody add_child, ~3 ms/col),
##   time-sliced by assembly_budget_ms. Byte-identical outputs verified
##   (bench det=true; perf_test re-checks at runtime).
## - Disk beats gen even harder: load_region 6.7 ms runs inline on main,
##   generate_region 180 ms only goes to the pool.
## - threaded_streaming=false restores the exact M3b serial time-slicing
##   below (debug/A-B fallback, and the path every M3b number came from).
##
## ## Legacy path (streaming=false, unchanged M2 behavior):
## - rd pre-seeded or generated for (0,0); walk_window columns mounted
##   synchronously in _ready; no queue, no flushes, no nbrs (empty dict ->
##   AIR-wall convention == M2 geometry hashes, verified by persist master
##   6936b538...). The legacy region is registered in the same column/region
##   bookkeeping (one code path, not duplicated logic).
##
## ## Coordinate contracts (unchanged where M2 gates touch them):
##   blocks idx = y + (x << 8) + (z << 16), REGION-LOCAL (never translated).
##   edit_block(x, y, z, id) takes WORLD block coords; region 0 maps local
##   == world, so M2 call sites behave identically.
##   raycast_voxel(from, dir) takes WORLD coords and samples every LOADED
##   region (M2 single-region semantics preserved via rd_static rx/rz offset).

const SEED := 1337               # legacy default world seed (referenced by L.SEED)
const CHUNKS_SIDE := 16          # cx, cz per region
const CHUNKS_Y := WorldGen.REGION_HEIGHT >> 4

const REACH := 7.0               # gate 3: 7-block break/place reach (M6e1: 5.0 blind over rolling terrain at shallow pitch — digfar_test evidence)
const PLACE_BLOCK := Blocks.Id.STONE
const PHYS_FLIP_WINDING := false  # see M2 note; validated by REACH_OK settle

## Spawn predicate tuning: dry flat ground above sea level with a straight
## 24-block corridor along +X (walk direction, yaw -PI/2, as in walk_test).
const SPAWN_MIN_TOP := WorldGen.SEA_LEVEL + 2
const CORRIDOR_LEN := 24
const CORRIDOR_ROWS := 3
const GROUND_IDS := [Blocks.Id.GRASS, Blocks.Id.DIRT, Blocks.Id.STONE, Blocks.Id.SAND]

const PLAYER_SCENE := preload("res://scenes/player.tscn")

## Save & Return to Title in the pause menu flushes before changing scenes.
const MENU_SCENE := "res://scenes/menu.tscn"

# ---- scene configuration (tests set these BEFORE add_child) --------------

@export var scripted_drive := false     # true = Player external_drive (tests/movie)
@export var make_player := true
@export var walk_window: Array[int] = [0, CHUNKS_SIDE, 0, CHUNKS_SIDE]  # cx0,cx1,cz0,cz1 (legacy mode)
@export var spawn_point := Vector3.ZERO # ignored unless spawn_valid
@export var spawn_valid := false
@export var auto_edit_demo := false     # movie mode: dig under path mid-walk

# ---- M3b streaming configuration ------------------------------------------

@export var streaming := false          # true = infinite streamed world
@export var world_seed := 0             # 0 => WorldConfig.seed (else explicit)
@export var save_root := ""             # "" => WorldConfig.save_root
@export var load_radius := 1            # region Chebyshev radius kept loaded+meshed
@export var unload_margin := 1          # unload beyond load_radius+unload_margin
@export var flush_interval := 20.0      # seconds of gameplay time between dirty flushes
@export var frame_budget_ms := 300.0    # max streamer work to START within one tick
@export var mesh_radius_blocks := 0.0   # 0 = unlimited; >0: only mesh columns nearer
                                        # to the player (far columns wait, requeued
                                        # when the anchor moves)

# ---- M4 playable configuration ---------------------------------------------

@export var show_hud := false           # true = spawn GameHUD (crosshair + F3
                                        # debug + reach highlight). The game
                                        # scene enables it; every pinned gate
                                        # driver leaves it false, so old capture
                                        # and movie pixels never move.
var hud = null                          # GameHUD instance once spawned

## M4 (real bug found by play_test): a freshly instantiated internal-drive
## player free-falls at gravity while boot regions generate; the chunk
## materializes around them and they end up entombed inside solid stone
## (probe: fell 6 m to y=27.4, move_and_slide never resolves the overlap).
## External-drive test drivers never hit it (move_and_turn pins velocity
## every tick). The shipped game holds its player's physics until the world
## under the spawn has collision — 1-2 s of floating at boot, then normal.
var player_held_by_stream := false
var _hold_pinned := false                 # first freeze tick already done
var _resume_boat := false               # only a saved player transform can match a seat
var _boat_ground_wait := 0
var _home_target := Vector3i.ZERO         # Death only; never override a quit position.
var _spawn_point_cached := Vector3.ZERO   # pin anchor (feet ref at spawn)

# ---- M5a streaming performance configuration -------------------------------

@export var threaded_streaming := true    # streaming only: pool-offload gen +
                                          # column geometry; false = exact M3b
                                          # serial time-slicing (A/B fallback)
@export var assembly_budget_ms := 5.0     # max main-thread node assembly per
                                          # tick (keeps walk frames <= ~33 ms)
@export var col_worker_cap := 16         # max in-flight column tasks
@export var gen_worker_cap := 8           # max in-flight region gen tasks
@export var boot_patch_spawn_col := true  # sync-mount the spawn column in
                                          # _ready (real game only: holds are
                                          # internal-drive; scripted drivers
                                          # never touch this path)
var boot_fill_done := false               # latched once the boot ring has
                                          # fully streamed (HUD overlay hides;
                                          # never re-shows while walking)
var work_dbg := 30   # M5a diag: N phase-log ticks (TEMP)
var stuck_log_left := 8  # M5a diag: TASK_STUCK prints remaining (TEMP)
var _st_n := 0       # M5a diag: streaming tick counter for log correlation
var _quit_seen := false  # M5a: gate/quit paths set; freezes tick

# ---- live state -----------------------------------------------------------

var rd: Dictionary = {}                 # primary region (0,0) — M2 API kept
var player: CharacterBody3D = null
var build_ms := 0.0                     # legacy: sync window build time
var _cols := {}                         # Vector2i world-chunk-col -> {mi, cs, node, cell}
var _torch_root: Node3D = null          # M13l: container for placed-torch entities
var _torch_entities := {}               # M13l: Vector3i cell -> Node3D (model + light)
var _torch_cells := {}                  # M13l-G: Vector3i -> true WORLD-level torch
                                        # list (the persisted truth; entities are its
                                        # live subset inside registered regions)
const TorchModel := preload("res://scripts/torch_model.gd")
var _torch_flicker_t := 0.0             # M13l: placed-torch flicker clock
# M9 (t_b6f138cb): first-person arm + hold-to-mine + crack + particles.
# Spawned ONLY on the interactive path (show_hud == true) so every
# scripted/capture/movie harness keeps its exact pre-M9 pixels.
var _arm_view: Node3D = null            # ArmView (camera child)
var _crack: Node3D = null               # CrackOverlay (world-root child)
const BreakChips := preload("res://scripts/break_chips.gd")
var _particles: BreakChips
var _mine_progress := 0.0
var _dismantle := preload("res://scripts/dismantle.gd").new()
var _swing := ArmSwing.new()            # swing state machine (headless-testable)
var _mine_t := 0.0                      # seconds held on current target block
var _mine_cell := Vector3i(-999999, -999999, -999999)  # block being mined
var _mine_n := Vector3i.ZERO
var _mine_block_id := 0                 # block id being mined
var _crack_stage := 0                   # current crack overlay stage (0..9)
var _lmb_prev := false                 # prev-frame LMB state (swing edge detect)
# M10 (t_3fe67ef6): inventory + world item drops. INTERACTIVE-ONLY like
# the M9 arm (created inside show_hud branch) — every scripted/pin
# harness runs show_hud=false, so _inventory stays null, no drops spawn,
# no entities exist: pre-M10 pixels and matrices are structurally
# untouched (M9 gating law, zero re-pinning).
var _inventory: PlayerInventory = null
var _drops: Array[ItemDrop] = []
var _inv_autosave_t := 0.0
var _inv_loaded := false  # one-shot deferred disk read (first _m9_tick)
var _build_preview := preload("res://scripts/build_preview.gd").new()
var _press_item := -1
var _cancel_contact := false
var _lmb_held := false                 # real LMB state, fed by _unhandled_input (no "break_block" action exists)
var _rmb_held := false                 # real RMB state, same source (place = instant on press; swing on either edge)

# streaming bookkeeping (only meaningful when streaming == true)
var regions: Dictionary = {}            # Vector2i(rx, rz) -> RegionData
var _rmeta := {}                        # Vector2i -> {dirty, src, node, cols:Array}
var _gen_q: Array = []                  # cells needing RegionData
var _inq := {}                          # cell -> true (in _gen_q)
var _col_q: Array = []                  # [{k: Vector2i, d2: float}]
var _colq_set := {}                     # world col key -> true (dedupe)
var _mesh_center := Vector2i(999999,999999)
var _anchor := Vector2i(99999, 99999)   # player's current region
var _flush_t := 0.0
var _cfg_seed := SEED
var _living
var _drink := preload("res://scripts/sustenance.gd").new()
var _archery := preload("res://scripts/archery.gd").new()
var _magic := preload("res://scripts/player_magic.gd").new()
var _save_base := ""
var _last_src := ""                       # provenance of the last _load_or_gen_cell
# M5a pool pipeline (only meaningful when streaming && threaded_streaming)
var _edit_counter: int = 0  # M6e-GLOBAL-EDIT-LAW: every player edit bumps; async apply must match
var _canary_fp: String = ""  # M6e-CANARY state
var _hot_pages: Dictionary = {}  # M6e-CANARY: region-0 4KB pages touched by edits

var _thr_resolved := false                # threaded_streaming resolved at _ready
var _gen_inflight := {}                   # cell -> {"id": task_id, "slot": Dictionary}
var _col_inflight: Array = []             # [{"id", "slot", "wk", "cell", "stamp"}]
var _col_ready: Array = []                # finished tasks awaiting main-thread assembly
var _col_stamp := {}                      # world col key -> int (edit version counter)
## M6e live-forensics ring (X-probe): wk -> [[t_s, tag], ...], last 40.
var _evt := {}
func _ev(wk: Vector2i, tag: String) -> void:
	var a: Array = _evt.get(wk, [])
	a.append([Time.get_ticks_msec() / 1000.0, tag])
	if a.size() > 40:
		a.pop_front()
	_evt[wk] = a
func ev_dump(wk: Vector2i) -> String:
	var o := ""
	for r in _evt.get(wk, []):
		o += "  t=%.2f %s" % [float(r[0]), str(r[1])] + "\n"
	return o

# stats (printed by gates / HUD)
var _gen_n := 0                         # regions generated this process
var _disk_n := 0                        # regions loaded from .gdr this process
var _flush_n := 0                       # dirty region saves
var _worst_frame := 0.0                 # worst per-tick streamer work, ms
var _worst_task := 0.0                  # worst single task (1 column mesh), ms
var _worst_gen := 0.0                   # worst single region load/generate, ms
var _work_us_total := 0                 # cumulative streamer work
# Scripted captures use fixed time, gameplay ripples use elapsed seconds.
var _flow := preload("res://scripts/water_flow.gd").new()
var _water_time := 0.0
var _has_water := false

# ---- M12: day/night cycle (sun + moon + sky tint + tracking shadows) ------
# A single time value (0..1: 0=midnight, 0.25=sunrise, 0.5=noon, 0.75=sunset)
# drives a DirectionalLight3D sun (rises east, sets west, casts shadows that
# track it) and an opposite cool moon (dim fill so night is never pitch black),
# plus the ProceduralSkyMaterial gradient + fog tint. Captures/headless FREEZE
# the cycle (_cycle_on=false) at _time=0.40, which reproduces the pre-M12 sun
# angle (rot ~ -57/-36 vs the old -55/-35) so only shadows + sky tint move.
var _sun: DirectionalLight3D = null
var _moon: DirectionalLight3D = null
var _env: Environment = null
var _sky_mat: ProceduralSkyMaterial = null
const Weather := preload("res://scripts/weather.gd")
var _weather: Weather
var _time: float = 0.40
var _day: int = 1          # M13h (Mike: "save game state, like time and date"):
                           # full day/night cycles elapsed; Day 1 on a fresh world,
                           # +1 each time _time wraps past midnight. Saved/restored
                           # with the position so a resumed world keeps its calendar.
var _day_len: float = 300.0
var _cycle_on: bool = true


func _tick_daylight(dt: float) -> void:
	if _cycle_on and not scripted_drive:
		var _nt := _time + dt / maxf(_day_len, 1.0)
		if _nt >= 1.0:
			_day += 1  # M13h: wrapped midnight => advance the day counter
		_time = fmod(_nt, 1.0)
	_apply_daylight()


func _apply_daylight() -> void:
	if _sun == null:
		return
	var theta := (_time - 0.25) * TAU          # 0 sunrise, pi/2 noon, pi sunset
	var elev := sin(theta)                    # -1 midnight .. +1 noon
	var day := clampf(elev * 2.0 + 0.35, 0.0, 1.0)   # 0 night .. 1 day
	var sun_elev_deg := elev * 70.0
	var overcast := _weather.cover if _weather else 0.0
	# --- sun: elevation arc + east->west azimuth, energy 0 at/below horizon ---
	_sun.rotation_degrees = Vector3(-sun_elev_deg, (_time - 0.5) * 360.0, 0.0)
	_sun.light_energy = clampf(elev, 0.0, 1.0) * 1.2 * (1.0-.78*overcast)
	# warm (orange) when the sun is low, white at zenith; only while above horizon
	var warmth := clampf(1.0 - abs(elev) * 1.6, 0.0, 1.0) * clampf(elev + 0.15, 0.0, 1.0)
	_sun.light_color = Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.55, 0.28), warmth)
	# --- moon: opposite the sun, cool dim fill so night is not black ---
	if _moon != null:
		_moon.rotation_degrees = Vector3(sun_elev_deg, (_time - 0.5) * 360.0 + 180.0, 0.0)
		_moon.light_energy = clampf(-elev, 0.0, 1.0) * 0.35
	if _wat != null:
		_wat.set_shader_parameter("daylight", 0.30 + 0.70 * day)
	# --- sky gradient + fog tint by daylight fraction ---
	if _sky_mat != null and _env != null:
		var top := Color(0.02, 0.03, 0.09).lerp(Color(0.28, 0.48, 0.82), day)
		var hor := Color(0.05, 0.06, 0.13).lerp(Color(0.72, 0.80, 0.90), day)
		hor = hor.lerp(Color(0.95, 0.5, 0.25), warmth * 0.6)   # dawn/dusk band
		top = top.lerp(Color("566479").darkened(.87*(1-day)),overcast)
		hor = hor.lerp(Color("a2afbb").darkened(.87*(1-day)),overcast)
		_sky_mat.sky_top_color = top
		_sky_mat.sky_horizon_color = hor
		_sky_mat.ground_horizon_color = hor.darkened(0.3)
		_sky_mat.ground_bottom_color = top.darkened(0.4)
	if _env and _env.fog_enabled:
		_update_fog(day,elev,overcast)
	if _lighting571 != null:
		_lighting571.update(self,day,overcast)


var _lighting571: Script
var _fog_strength := .004

func _update_fog(day: float, elevation: float, cover: float) -> void:
	# Keep the nearby mining area clear. The density slider sets fair-weather
	# visibility and the weather front and low sun bring mist closer.
	var wet := _weather.wet if _weather else 0.0
	var twilight := 1.0 - smoothstep(0.0,.38,absf(elevation))
	var mist := .48*cover + 1.05*wet + .72*twilight + .16*(1.0-day)
	var distance := 120.0 * pow(.004 / _fog_strength,.65)
	_env.fog_depth_end = clampf(distance/(1.0+mist),28.0,400.0)
	_env.fog_depth_begin = lerpf(7.0,3.5,minf(mist,1.0))
	var horizon := Color("b9d3ed").lerp(Color("ecba93"),twilight*.65)
	horizon = horizon.lerp(Color("98acbc"),cover*.85)
	_env.fog_light_color = Color("172236").lerp(horizon,day)


func _process(_dt: float) -> void:
	# The living HUD composes its interaction line in physics. Keep timed messages first.
	if _living and _inventory and _living.until <= _living.clock:
		var gold := "    %d gold    " % _inventory.gold
		# Replace the generic ghost hint, but not F or a remapped interaction.
		var ghost = _living.decor.ghost
		if _living.label.text in ["", gold] or (ghost and ghost.visible):
			var prompt := _build_preview.prompt
			if prompt.is_empty(): prompt = _archery.prompt
			if prompt.is_empty() and not _magic.prompt.is_empty(): prompt = "LMB   " + _magic.prompt
			if prompt.is_empty() and _mine_progress > 0.0 and _mine_block_id in [Blocks.Id.COAL_ORE, Blocks.Id.IRON_ORE, Blocks.Id.GOLD_ORE, Blocks.Id.DIAMOND_ORE]:
				prompt = Blocks.NAMES[_mine_block_id].capitalize()
			if not prompt.is_empty(): _living.label.text = gold + prompt
	if _weather:
		_weather.forecast(_day+_time)
	_tick_daylight(_dt)
	if _weather and player != null:
		var light := clampf(sin((_time-.25)*TAU)*2+.35,0,1)
		_weather.update(_dt,_eye_pos(),light,regions)
	if menu_return_pending:
		_do_menu_return()  # M6: deferred flush-save + menu scene switch (first idle tick)
	# M13l: flicker placed-torch flames + lights (deterministic per-cell phase).
	_torch_flicker_t += _dt
	for pos in _torch_entities:
		var torch: TorchModel = _torch_entities[pos]
		torch.animate(_torch_flicker_t, torch.basis)
	if not _has_water or _wat == null:
		return
	_water_time += (1.0 / 60.0 if scripted_drive else _dt)
	_wat.set_shader_parameter("phase", _water_time)


var stream_debug_prints := false  # M5a: routes TEMP perf diagnostics (silent off)


func _dbg(m: String) -> void:
	if stream_debug_prints:
		print(m)


func _sync_render_scale() -> void:
	preload('res://scripts/graphics_boot.gd').apply_scale(get_viewport())

func _ready() -> void:
	if get_viewport() == get_tree().root:
		var view := get_viewport()
		var original := view.scaling_3d_scale
		_sync_render_scale()
		view.size_changed.connect(_sync_render_scale)
		tree_exiting.connect(func():
			view.size_changed.disconnect(_sync_render_scale)
			view.scaling_3d_scale = original, CONNECT_ONE_SHOT)
	# M5a: WorkerThreadPool geometry building is enabled ONLY when a real
	# rendering server backs ArrayMesh RIDs. The headless DUMMY server refuses
	# mesh resource construction off the main thread (measured: 'Parameter m
	# is null' on surface_add; Vulkan windowed: zero errors). All headless
	# legacy gates therefore take the untouched M3b serial path automatically,
	# pinned numbers and all; windowed play/perf runs get the threaded path.
	if threaded_streaming:
		for ua in OS.get_cmdline_user_args():
			if String(ua) == "--force-serial":
				threaded_streaming = false  # M5a: legacy-pixel capture discipline
	_thr_resolved = threaded_streaming and DisplayServer.get_name() != "headless"
	# M13c diag: --perf-diag routes the TEMP perf _dbg lines (SPIKE/ASM/REG/
	# TASK_SLOW) to stdout so a live windowed walk can be profiled. Off by
	# default; the launcher does NOT pass it, so normal play stays silent.
	if OS.get_cmdline_user_args().has("--perf-diag"):
		stream_debug_prints = true
	var t0 := Time.get_ticks_usec()
	_cfg_seed = world_seed if world_seed > 0 else WorldConfig.seed
	_save_base = save_root if save_root != "" else WorldConfig.save_root
	_apply_m6_settings()  # M6: settings.cfg consumer; NO file => skips (pin discipline)
	if streaming:
		if not rd.is_empty():
			_register_region(Vector2i(int(rd["rx"]), int(rd["rz"])), rd, "given")
		var c00 := Vector2i(0, 0)
		if not regions.has(c00):
			var r00 := _load_or_gen_cell(0, 0)
			_register_region(c00, r00, _last_src)
		rd = regions[c00]
		worlds_ref = regions          # static ray sampling sees all loaded regions
		torch_cells_ref = _torch_cells  # M13l-G: static DDA sees torch cells too
		_build_environment()
	else:
		# ---- legacy M2 path, semantics frozen ----
		if rd.is_empty():
			rd = WorldGen.generate_region(SEED, 0, 0)
		_register_region(Vector2i(0, 0), rd, "given")
		_build_environment()
		for cz in range(walk_window[2], walk_window[3]):
			for cx in range(walk_window[0], walk_window[1]):
				_mount_col(Vector2i(0, 0), cx, cz)
		build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	if make_player:
		var sp := spawn_point if spawn_valid else find_spawn(rd)
		# M13f (Mike: "the game should remember my last position"): on a
		# RESUME (not a pinned test/capture spawn, not a scripted drive),
		# restore the last position + facing from the seed's player_save.json.
		# _save_base is already resolved (line 349), so this read follows the
		# SAME root as the GDR1 regions. Making sp the saved position means the
		# boot-hold pins there, _mount_col mounts ground under it, and the
		# streamer anchors on it — the whole existing boot pipeline just works,
		# no separate teleport path. Fresh world / legacy file -> {} -> the
		# find_spawn fallback below runs unchanged.
		var _m13f_yaw := 0.0
		var _m13f_pitch := 0.0
		var _m13f_resumed := false
		if streaming and not spawn_valid and not scripted_drive:
			var _st := PlayerInventory.read_saved_transform(_seed_save_dir().path_join("player_save.json"))
			if not _st.is_empty():
				sp = _st["pos"]
				_m13f_yaw = _st["yaw"]
				_m13f_pitch = _st["pitch"]
				_m13f_resumed = true
				# M13h (Mike: "save game state, like time and date"): restore the
				# clock phase + day counter alongside the position. Sentinel -1
				# (pre-M13h save) => keep the settings start_time / Day 1.
				var _stf: float = _st.get("time", -1.0)
				if _stf >= 0.0:
					_time = _stf
				var _sdi: int = _st.get("day", -1)
				if _sdi >= 0:
					_day = _sdi
				# M13l-G: restore the WORLD-level torch list (item 116 entities,
				# never region bytes). Cells whose region is already registered
				# spawn now; the rest spawn as their regions mount.
				var _tl: Variant = _st.get("torches", null)
				if _tl is Array:
					for e in _tl:
						if e is Array and e.size() == 3:
							_torch_cells[Vector3i(int(e[0]), int(e[1]), int(e[2]))] = true
					for _tp in _torch_cells:
						if regions.has(Vector2i(_tp.x >> 8, _tp.z >> 8)):
							_make_torch_entity(_tp)
					print("M13LG_TORCH loaded=%d" % _torch_cells.size())
				print("M13F_RESUME pos=%s yaw=%.2f pitch=%.2f time=%.3f day=%d" % [str(sp), _m13f_yaw, _m13f_pitch, _time, _day])
		if streaming and not spawn_valid and not _m13f_resumed and sp.x < 0.0:
			# non-1337 seeds may lack the corridor predicate's perfect flat
			# run in region (0,0): fall back to standing on its center column.
			var tt := WorldGen.top_solid(rd, 128, 128)
			sp = Vector3(128.5, float(tt) + 2.45, 128.5)
		player = PLAYER_SCENE.instantiate()
		player.external_drive = scripted_drive
		player.touch_mode = show_hud and not scripted_drive and (OS.has_feature("android") or "--touch" in OS.get_cmdline_user_args())
		player.block_at = get_block_world
		player.position = sp
		player.view_yaw = _m13f_yaw
		player.view_pitch = _m13f_pitch
		if streaming and not scripted_drive:
			# M4 boot-hold: see player_held_by_stream doc. Arm one tick
			# AFTER tree entry inside _physics_process — set_physics_process
			# on a node that is not in the tree yet gets overridden by the
			# enter-tree processing check (measured: player kept free-
			# falling with the call in place). Legacy single-region mode
			# builds its world synchronously: no hold needed.
			player_held_by_stream = true
			_resume_boat = _m13f_resumed
		add_child(player)
		if streaming and _thr_resolved and not scripted_drive and boot_patch_spawn_col:
			# M5a phase-1 boot: the ONE 16x16 column under the player's feet
			# is materialized synchronously, so the boot-hold ray finds real
			# ground 2 physics ticks later and the first rendered frame is
			# already "playable" (standing on solid rock, sky, and whatever
			# region (0,0) gen put there — the remaining ~2300 columns stream
			# in over the next seconds, nearest-first, under the HUD overlay).
			# Scripted drivers never reach this branch (spawn_valid worlds
			# pin their own positions; captures wait on full drain anyway),
			# so no pinned pixels move from this line.
			var _sc := Vector2i(floori(sp.x) >> 8, floori(sp.z) >> 8)
			# M13f: a resumed position may sit in a region the boot hasn't
			# loaded (boot only mounts the spawn region). _mount_col needs
			# regions[cell] present; for a far region skip the synchronous
			# mount — the boot-hold keeps the player pinned while the streamer
			# loads it and _ensure_feet_mounted builds the ground, then the
			# hold releases. No fall-through, no KeyError.
			if regions.has(_sc):
				_mount_col(_sc, floori(sp.x) >> 4, floori(sp.z) >> 4)
	if show_hud:
		# M4: crosshair + F3 debug + reach highlight over the streamed world.
		# setup() before add_child so _ready builds against live references.
		hud = GameHUD.new()
		hud.setup(self, player)
		add_child(hud)
		# M10: inventory (interactive path ONLY — same gating law as the
		# M9 arm: gates run show_hud=false, _inventory stays null, drops
		# never spawn, pins are structurally untouched). Load BEFORE the
		# first frame so the hotbar fills from player_save.json at boot.
		_inventory = PlayerInventory.new()
		add_child(_inventory)  # _ready fires here (tree) = slots init
		# LOAD IS DEFERRED to the first _m9_tick: the menu sets save_root
		# AFTER boot_frame (house pattern for seed-scoped saves), so a boot
		# -time read would follow the WRONG root on menu re-joins and wipe
		# the hotbar. _inv_loaded gate below does the one-shot read once the
		# base is authoritative. Boot prints pending for the log ledger.
		print("M10_INV_BOOT loaded=pending creative=%s" % str(_inventory.is_creative()))
		if hud.has_method("attach_inventory"):
			hud.attach_inventory(_inventory)
		# M9: first-person arm + hold-to-mine + crack overlay + break
		# particles. Interactive path ONLY (show_hud), so every scripted
		# capture/movie harness keeps its pre-M9 pixels exactly.
		_spawn_arm_view()
		_spawn_crack()
		_spawn_break_particles()
	if streaming:
		if _thr_resolved:
			# Warm every lazily-created material + the texture atlas on the MAIN
			# thread before the first pool dispatch: workers must only read these
			# statics (ImageTexture/StandardMaterial3D construction is main-only;
			# a worker-side first-touch would race and could touch the renderer).
			_mat_opaque()
			_mat_water()
			_mat_plants()
			Mesher._materials()
		_stream_tick(0.0)             # queue immediately + start first frame's work

	if streaming and show_hud and make_player and not scripted_drive:
		_living = preload("res://scripts/living_world.gd").new()
		add_child(_living)
		preload('res://scripts/mini_map.gd').attach(self)

	if player and player.touch_mode:
		var controls := preload("res://scripts/touch_controls.gd").new()
		controls.name = "TouchControls"
		add_child(controls)

	var _win: Window = get_window()  # M6e-WIN-SENSOR: correlate resets with resize churn
	print("M6E_WIN boot size=%s" % str(_win.size))
	_win.size_changed.connect(func():
		print("M6E_WIN size_changed t=%d size=%s" % [Time.get_ticks_msec(), str(_win.size)])
	)

# ---- M9 (t_b6f138cb): first-person arm + hold-to-mine + crack + particles ----
#
# All of this is spawned ONLY on the interactive path (show_hud == true) so
# every scripted/capture/movie harness keeps its exact pre-M9 pixels. The
# arm is a camera child (purely visual — no collision, no shadow); the crack
# overlay and break-particles are world-root children so they live in world
# space (they track the aimed block, not the camera).

func _spawn_arm_view() -> void:
	var cam := player.get_node("Camera3D") as Camera3D
	_arm_view = ArmView.new()
	_arm_view.name = "ArmView"
	# setup() BEFORE add_child (WorldRoot._ready pattern) so the mesh is
	# built against live references before the node enters the tree.
	_arm_view.setup()
	cam.add_child(_arm_view)


func _spawn_crack() -> void:
	_crack = CrackOverlay.new()
	_crack.name = "CrackOverlay"
	add_child(_crack)


# ---- M10: world item drops --------------------------------------------------
## Break -> drop entity (edit_block hook is the single trigger). Table lives
## in PlayerInventory.resolve_drop (pinned by inventory_test). Water/leaf-roll
## yield [0,0] = nothing spawns. Entities are interactive-path only: _ticks
## run inside _m9_tick so pin harnesses never see them.
func _spawn_block_drop(cell: Vector3i, broken_id: int) -> void:
	if _inventory == null:
		return
	var d := PlayerInventory.resolve_drop(broken_id, cell)
	var item_id := int(d[0])
	if item_id <= 0:
		return
	# Loose ore cannot be placed again to farm the copper byproduct.
	if broken_id == Blocks.Id.IRON_ORE and (cell.x + cell.y - cell.z) % 3 == 0 and not _inventory.is_creative():
		_spawn_mined_stack(cell, 307, 1, -.16)
		_spawn_mined_stack(cell, 638, 1, .16)
		return
	_spawn_mined_stack(cell, item_id, int(d[1]), 0.0)

func _spawn_mined_stack(cell: Vector3i, item_id: int, amount: int, offset_x: float) -> void:
	var drop := ItemDrop.new()
	add_child(drop)
	# y+0.55: spawns just above the (now empty) cell center so the bob
	# floor sits inside the former block's space, never buried in stone.
	drop.setup(item_id, amount, Vector3(float(cell.x) + 0.5 + offset_x, float(cell.y) + 0.55, float(cell.z) + 0.5))
	_drops.append(drop)
	print("M10_DROP item=%d n=%d at (%d,%d,%d)" % [item_id, amount, cell.x, cell.y, cell.z])


# Sparse timers in the seed save. Only loaded regions advance.
var _garden_elapsed := 0.0

func _soil(p: Vector3i) -> bool:
	return get_block_world(p.x,p.y-1,p.z) in [Blocks.Id.GRASS, Blocks.Id.DIRT]

func _schedule(p: Vector3i, id: int, seconds: float) -> void:
	var key := "%d,%d,%d" % [p.x,p.y,p.z]
	_inventory.garden[key] = [p.x,p.y,p.z,id,seconds]
	_inventory.mark_dirty()

func _cut_tree(p: Vector3i) -> void:
	# Only a trunk with a crown supplies a sapling. Placed building logs
	# cannot be repeatedly recycled into saplings.
	var top := p.y
	while top < WorldGen.REGION_HEIGHT - 2 and top-p.y < 9 and get_block_world(p.x,top+1,p.z) == Blocks.Id.LOG:
		top += 1
	if get_block_world(p.x,top+1,p.z) != Blocks.Id.LEAF: return
	var base := p
	while base.y > 1 and get_block_world(base.x,base.y-1,base.z) == Blocks.Id.LOG:
		base.y -= 1
	if _soil(base):
		_spawn_block_drop(p,Blocks.Id.SAPLING)
	for x in range(p.x-3,p.x+4):
		for z in range(p.z-3,p.z+4):
			for y in range(maxi(1,top-5),top+2):
				if get_block_world(x,y,z) != Blocks.Id.LEAF: continue
				var leaf := Vector3i(x,y,z)
				var key := "%d,%d,%d" % [x,y,z]
				if not _inventory.garden.has(key):
					_schedule(leaf,Blocks.Id.LEAF,3.0+float(WorldGen._hash2(_cfg_seed+y,x,z)%130)*.1)

func _supported_leaf(p: Vector3i) -> bool:
	# Preserve overlapping crowns attached to another soil-rooted trunk.
	for x in range(p.x-3,p.x+4):
		for z in range(p.z-3,p.z+4):
			if (p.x-x)**2 + (p.z-z)**2 > 10: continue
			for y in range(p.y-1,mini(p.y+2,WorldGen.REGION_HEIGHT)):
				var bottom := y
				while bottom > 0 and get_block_world(x,bottom,z) == Blocks.Id.LOG:
					bottom -= 1
				if bottom < y and _soil(Vector3i(x,bottom+1,z)) and get_block_world(x,bottom+2,z) == Blocks.Id.LOG:
					return true
	return false

func _grow(p: Vector3i, edits: Dictionary) -> bool:
	if not _soil(p): return false
	var shape := WorldGen.tree_shape(WorldGen._hash2(_cfg_seed,p.x,p.z))
	for off: Vector3i in shape:
		var at := p+off
		if at.y >= WorldGen.REGION_HEIGHT or _torch_cells.has(at) or _intersects_player(at) or edits.has(at):
			return false
		if off != Vector3i.ZERO and get_block_world(at.x,at.y,at.z) != Blocks.Id.AIR:
			return false
	for off: Vector3i in shape:
		edits[p+off] = shape[off]
	return true

func _tick_garden(dt: float) -> void:
	if not _inventory or _inventory.garden.is_empty(): return
	_garden_elapsed += dt
	if _garden_elapsed < .75: return
	var edits := {}
	var jobs := _inventory.garden
	for key in jobs.keys():
		var task: Array = jobs[key]
		var p := Vector3i(int(task[0]),int(task[1]),int(task[2]))
		var id := int(task[3])
		var actual := get_block_world(p.x,p.y,p.z)
		if actual < 0: continue
		if actual == id:
			if id == Blocks.Id.SAPLING: _inventory.mark_dirty()
			task[4] -= _garden_elapsed
			if task[4] > 0: continue
			if id == Blocks.Id.SAPLING and not _grow(p,edits):
				task[4] = 10.0
				continue
			if id == Blocks.Id.LEAF and not _supported_leaf(p):
				edits[p] = Blocks.Id.AIR
		jobs.erase(key)
		_inventory.mark_dirty()
	_garden_elapsed = 0
	# One mesh rebuild per affected column, even for an entire crown.
	var dirty := {}
	for p: Vector3i in edits:
		var region := Vector2i(p.x>>8,p.z>>8)
		var data: Dictionary = regions[region] if streaming else rd
		apply_edit_static(data,p.x&255,p.y,p.z&255,edits[p])
		if streaming: _rmeta[region]["dirty"] = true
		_edit_counter += 1
		for dir in [Vector3i.ZERO,Vector3i.LEFT,Vector3i.RIGHT,Vector3i.FORWARD,Vector3i.BACK]:
			var near: Vector3i = p+dir
			dirty[Vector2i(near.x>>4,near.z>>4)] = true
	for col in dirty:
		_col_stamp[col] = int(_col_stamp.get(col,0))+1
		_build_or_rebuild(col)


func drop_surface(start: Vector3, direction: Vector3, reach: float) -> float:
	var hit := raycast_voxel(start, direction, reach)
	var distance: float = hit.get("dist", INF)
	var ray := PhysicsRayQueryParameters3D.create(start, start + direction * reach)
	ray.exclude = [player.get_rid()]
	ray.hit_from_inside = true
	var surface := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not surface.is_empty(): distance = minf(distance, start.distance_to(surface.position))
	return distance

func _tick_drops(delta: float) -> void:
	if _drops.is_empty() or _inventory == null or player == null:
		return
	var pp: Vector3 = player.global_position
	var i := _drops.size() - 1
	while i >= 0:
		var d := _drops[i]
		if not is_instance_valid(d):
			_drops.remove_at(i)
			i -= 1
			continue
		# M13e: sample the solid surface directly below the drop so gravity
		# has a floor. raycast_voxel sees every loaded region (worlds_ref).
		# No hit within 64 => open void => pass the no-sample sentinel (drop
		# keeps falling via its own velocity but finds no rest plane; rare).
		var ground_distance := drop_surface(d.position, Vector3.DOWN, WorldGen.REGION_HEIGHT) if not d.record.is_empty() else INF
		var hit := raycast_voxel(d.position, Vector3.DOWN, WorldGen.REGION_HEIGHT) if d.record.is_empty() else {}
		# M13g (Mike 11-23: "not all broken blocks fall to the ground"): a ray
		# miss used to pass the -1e9 no-sample sentinel, which item_drop reads
		# as "headless probe => no gravity", so the drop HOVERED over any void
		# deeper than the 64 m ray (or the world bottom). A real drop must fall,
		# so on a miss pass a floor far below the world: gravity applies and the
		# drop falls clean through (recycled below). The -1e9 default stays
		# reserved for the pinned 2-arg headless contract (inventory_test sec 8).
		var gt: float = -1000.0
		if is_finite(ground_distance): gt = d.position.y - ground_distance
		if not hit.is_empty():
			gt = float(int(hit["block"].y) + 1)
		d.tick(delta, pp, gt)
		if d.collected:
			if _inventory.add(d.item_id, d.count) > 0:
				preload("res://scripts/play_audio.gd").pickup(self)
			_inventory.mark_dirty()
			print("M10_PICKUP item=%d n=%d total=%d" % [d.item_id, d.count, _inventory.count_of(d.item_id)])
			_drops.remove_at(i)
			d.queue_free()
		elif d.position.y < -32.0:  # M13g: fell clean through the world => recycle
			_drops.remove_at(i)
			d.queue_free()
		i -= 1


## Inventory JSON autosave (piggybacks the proven 20 s region-flush
## cadence; only writes when dirty — zero disk churn otherwise).
## M13g (Mike 11-23: "the save is not working"): the inventory/position file
## must live in the SAME seed_<seed>/ subdir as the GDR1 regions, so two
## worlds never share one player_save.json. _save_base is the ROOT (the seed
## subdir is appended by RegionIO.region_path via _cfg_seed), so the inventory
## path must append it too. The old code gated on _save_base != DEFAULT and
## omitted the subdir, so the live game (whose _save_base IS the default root)
## never set the override at all and dropped every seed's save into one shared
## user://player_save.json. Single source of truth for the per-world dir.
func _seed_save_dir() -> String:
	return _save_base.path_join("seed_%d" % _cfg_seed)


## Autosave, menu return and quit must all resume from the same checkpoint.
func _save_player() -> bool:
	var pos: Variant = player.position if player != null else null
	if player != null and is_instance_valid(_living):
		pos = _living.horse_ride.resume_position(_living, player)
	var rot: Variant = Vector2(player.view_yaw, player.view_pitch) if player != null else null
	if not _inventory.save_to_disk("", pos, rot, _time, _day, _torch_save_list()):
		return false
	# A player save may land between timed horse saves. LivingWorld clears
	# its dirty flag before calling back to _inventory_save_if_dirty().
	if is_instance_valid(_living) and _living.horse_ride.mounted and _living.mana_dirty:
		_inventory.take_dirty()
		_living.save()
	return true


func _inventory_save_if_dirty() -> void:
	if _inventory != null and _inventory.take_dirty():
		if not _save_player():
			_inventory.mark_dirty()
			return
		print("M10_INV_SAVE slots=%d" % _inventory.save_data()["slots"].size())


func _spawn_break_particles() -> void:
	_particles = BreakChips.new()
	_particles.name = "BreakParticles"
	add_child(_particles)

# Advance the swing visual + hold-to-mine each physics step. Called from
# _physics_process on the interactive path. `delta` is the physics step.
func _m9_tick(delta: float) -> void:
	if player == null:
		return
	# M10 one-shot deferred load (see boot comment): by the first tick the
	# menu redirect (if any) has landed and _save_base is final, so the
	# inventory file follows the SAME root as the GDR1 regions — gates stay
	# hermetic in res://cache/mike_<stage>/, production stays on
	# user://player_save.json.
	if _inventory != null and not _inv_loaded:
		_inv_loaded = true
		# M13g: ALWAYS scope to the seed subdir (matches RegionIO.region_path).
		# The old gate skipped this for the live game (whose _save_base IS the
		# default root), leaving every seed sharing one root player_save.json.
		_inventory.save_path_override = _seed_save_dir().path_join("player_save.json")
		var inv_loaded := _inventory.load_from_disk()
		print("M10_INV_LOAD loaded=%s creative=%s dirt=%d path=%s" % [str(inv_loaded), str(_inventory.is_creative()), _inventory.count_of(Blocks.Id.DIRT), _inventory._path()])
		if hud != null and hud.has_method("set_creative_state"):
			hud.set_creative_state(_inventory.is_creative(), false)  # M13j: show loaded mode, no toast
		# Only seed a new inventory. Missing items may be in storage or on the ground.
		if not scripted_drive and not inv_loaded:
			var _tid := Items.find_entity("torch")  # M13l-G: torch is item 116 now
			if _tid > 0 and _inventory.count_of(_tid) <= 0:
				_inventory.add(_tid, 1)
			# M13l: showcase starter kit exercising the item framework on launch
			# (interactive-only, never in scripted/battery runs). One representative
			# tool/weapon/armor/material per hotbar slot so the new items are visible
			# without opening a menu. Iron tier reads best against the world.
			for _sid in [103, 108, 113, 202, 254, 302, 304, 100]:
				if _inventory.count_of(_sid) <= 0:
					_inventory.add(_sid, 1)
			_inventory.select_item(103)
			_inventory.mark_dirty()
			print("WR M13L_GRANT slot=%d held=%d" % [_inventory.selected_index(), _inventory.selected_id()])
	# M10: world drops bob/attract/pickup (interactive-only; _drops empty
	# for gates). Kept in the same guarded tick as the arm = zero physics
	# cadence disturbance for scripted paths.
	_tick_garden(delta)
	_tick_drops(delta)
	# 1) Swing visual: host owns the clock; ArmSwing owns the state machine.
	#    M9-FIX (orchestrator 11-20): begin_swing fires from _unhandled_input
	#    (the handler is the only place that sees the true press edge vs the
	#    capture flip). Here we only ADVANCE the machine every physics step.
	# M9-polish 4: resync held EVERY tick (single source: _lmb_held AND
	# captured()) so an ESC-lost-capture or focus loss can never leave the
	# fist punching on its own in an uncaptured menu.
	var defending:bool=_living!=null and _living.guarding
	var ranged := _archery.equipped(_inventory)
	var active := _inventory.active_item() if _inventory else -1
	var casting := _magic.handles(active)
	if not player.captured() or player.inventory_open or defending or (ranged and _lmb_held):
		_cancel_world_input()
	elif _living and _press_item >= 0 and _press_item != active:
		# A tap still owns its pending contact after button release.
		if casting or _magic.handles(_press_item) or _press_item in _living.decor.IDS or active in _living.decor.IDS:
			_cancel_world_input()
	if not _swing.is_swinging():
		_cancel_contact = false
		if not _lmb_held: _press_item = -1
	if _inventory: _swing.configure(active)
	if _living and _inventory:
		_archery.tick(self, delta)
		_magic.tick(_living, delta)
	if _arm_view: _arm_view.set_guarding(defending)
	_swing.set_held(_lmb_held and player.captured() and not defending)
	_swing.tick(delta)
	var hspeed := Vector2(player.velocity.x, player.velocity.z).length()
	if _arm_view != null:
		if _drink.bottle: _drink.advance(_living, delta)
		if _drink.bottle and not _arm_view.drink_time: _arm_view.set_held_item(_drink.bottle)
		_arm_view.drink_time = _drink.elapsed
		_arm_view.tick_swing(delta, hspeed, _swing.is_swinging(), _swing)
		# M13l: show the held torch (+ warm light) iff the selected item is a torch.
		if _inventory != null and _arm_view.has_method("set_held_item"):
			_arm_view.set_held_item(_inventory.active_item())
			_arm_view.set_draw(_archery.loaded, _archery.charge)
	# 2) Hold-to-mine: accumulate while LMB is held and a block is aimed.
	var held: bool = _lmb_held and player.captured() and not player.inventory_open and not defending
	# M10: creative = NO hold-timer; every physics frame with LMB held
	# instantly breaks the aimed block (Minecraft creative feel, spec's
	# G-toggle rule). Held-gate still requires captured() (M4 first-click
	# law stays intact).
	var creative := _inventory != null and _inventory.is_creative()
	var cam9 := player.get_node("Camera3D") as Camera3D
	var ray: Dictionary = {}
	if cam9 != null:
		ray = raycast_voxel(cam9.global_position, -cam9.global_transform.basis.z, REACH, true, true)
	_build_preview.update(self, cam9, ray)
	if casting:
		if _living and _swing.struck and not _cancel_contact and _press_item == active:
			_magic.cast(_living, active)
		return  # Refused casts are never melee strikes, dismantles or mining.
	if held and _dismantle.finished:
		return
	if _living and not ranged and not defending and cam9 and player.captured() and not player.inventory_open and (held or _swing.struck):
		var reach: float = ray.get("dist", REACH)
		var piece_hit := _dismantle.aim(_living.decor, cam9, reach)
		if _living.strike(cam9, piece_hit.get("dist", reach), _swing.struck and not _cancel_contact):
			ray.clear()
		elif held and piece_hit.has("key"):
			if _mine_block_id != 0: _mine_cancel()
			_dismantle.mine(_living, piece_hit, delta)
			return
		elif not piece_hit.is_empty():
			ray.clear()  # Scene wall in front of the piece.
	if _dismantle.progress > 0: _mine_cancel()
	_dismantle.reset()
	if creative and held and not ray.is_empty():
		var cc: Vector3i = ray["block"]
		var cid := get_block_world(cc.x, cc.y, cc.z)
		_mine_n = ray["normal"]
		# y=0 floor-shell law + no self-clobber: only edit real targets.
		if cid > 0 and cc.y > 0:
			# Re-target cancel first: the block vanished under the crosshair
			# but the hold continues onto the NEXT block (mole behaviour).
			_mine_t = 0.0
			_mine_cell = cc
			_mine_block_id = cid
			_break_mine(cc, cid)
			_mine_cell = Vector3i(-999999, -999999, -999999)
		elif cc.y > 0 and _torch_cells.has(cc):
			# M13l-G: creative one-click break of a torch ENTITY (AIR voxel).
			_mine_t = 0.0
			_mine_cell = cc
			_mine_block_id = -1
			_break_mine(cc, -1)
			_mine_cell = Vector3i(-999999, -999999, -999999)
		return
	if held and not ray.is_empty():
		var cell: Vector3i = ray["block"]
		var block_id := get_block_world(cell.x, cell.y, cell.z)
		# M13l-G: a torch entity occupies an AIR cell — breakable like any
		# target (TORCH_BREAK_TIME), but no region byte ever changes. The -1
		# sentinel in _mine_block_id keeps the "== 0 means fresh mine"
		# re-target law intact (block_id 0 would re-arm the timer every tick).
		var torch_cell := _torch_cells.has(cell)
		if cell.y > 0 and (torch_cell or (block_id > 0 and block_id != Blocks.Id.WATER)):
			# MIKE DESIGN LAW (M9 sheet): everything breakable EXCEPT the
			# y=0 floor shell — the world floor is one layer thick, so
			# punching it opens a hole into unloaded void (fall forever).
			if cell != _mine_cell or _mine_block_id != (-1 if torch_cell else block_id):
				# M9-FIX (orchestrator): also re-target when _break_mine just
				# cleared state but the hold now aims at a NEW face (mining a
				# wall inward). Without the id check, re-target only worked
				# when the crosshair cell changed, not when the same cell
				# became a fresh block face after collapse.
				_mine_cell = cell
				_mine_block_id = -1 if torch_cell else block_id
				_mine_t = 0.0
				_mine_n = ray["normal"]
				_crack_stage = 0
				_mine_retarget()
			_mine_t += delta
			var tool_id := _inventory.selected_id() if _inventory != null else 0
			var bt := TORCH_BREAK_TIME if torch_cell else Items.mining_seconds(block_id,tool_id)
			if bt > 0 and _living and not torch_cell:
				bt /= preload('res://scripts/skill_paths.gd').mining_rate(_living,tool_id,block_id)
				# Pressure hardens the deep stone seams, not furniture or surface masonry.
				if block_id in [Blocks.Id.STONE, Blocks.Id.COAL_ORE, Blocks.Id.IRON_ORE, Blocks.Id.GOLD_ORE, Blocks.Id.DIAMOND_ORE]:
					bt *= 1.0 + .45 * clampf((56.0 - cell.y) / 52.0, 0.0, 1.0)
			if bt > 0.0:
				_mine_n = ray["normal"]
				_mine_progress = minf(1.0, _mine_progress + delta / bt)
				var new_stage := Blocks.crack_stage(_mine_progress, 1.0)
				new_stage = clampi(new_stage, 0, 9)
				if _swing.struck and not torch_cell and _mine_progress < .96:
					preload("res://scripts/play_audio.gd").emit(self, _mine_sound(block_id, false))
					if _particles: _particles.burst(cell,_mine_n,block_id,4,true)
				_crack_stage = new_stage
				if _crack != null:
					_crack.set_progress(_mine_progress)

			# Completion: break the block when the timer crosses break_time.
			if _mine_progress >= .999999 and bt > 0.0:
				_break_mine(cell, block_id)
		else:
			# Aim at a non-breakable block: no mining, clear overlay.
			_mine_cancel()
	else:
		# LMB released OR no breakable block aimed: stop mining + clear.
		if _mine_t > 0.0 or _crack_stage > 0:
			_mine_cancel()


## Called when the aimed breakable block changes mid-hold: reset timer +
## move the crack overlay to the new face.
func _mine_retarget() -> void:
	_mine_progress = 0.0
	if _crack != null and _mine_cell != Vector3i(-999999, -999999, -999999):
		_crack.set_crack_stage(0)
		if _torch_entities.has(_mine_cell):
			_crack.cover(_torch_entities[_mine_cell].get_node("Handle"))
		else:
			_crack.place_at(_mine_cell, _mine_n, _mine_block_id)


## LMB released / no breakable block: clear timer + overlay (no break).
func _mine_cancel() -> void:
	_mine_progress = 0.0
	_mine_t = 0.0
	_mine_cell = Vector3i(-999999, -999999, -999999)
	_mine_block_id = 0
	_crack_stage = 0
	if _crack != null:
		_crack.set_crack_stage(0)
		_crack.visible = false


func _mine_sound(id: int, broken: bool) -> String:
	if id == Blocks.Id.GLASS: return "mining.glass" if broken else "mine.stone.contact"
	if id in [Blocks.Id.LEAF,Blocks.Id.THATCH] or Blocks.is_plant(id): return "mining.rustle"
	match Blocks.required_tool(id):
		"pickaxe": return "mining.stone_break" if broken else "mine.stone.contact"
		"axe": return "mining.log_break" if broken else "mining.log_hit"
		"shovel": return "mining.sand"
	# A swing through air is not a material impact.
	return "mining.placement"


## A block's break_time was reached: break it + fire break particles.
func _break_mine(cell: Vector3i, block_id: int) -> void:
	if _living and _living.decor.supports(cell):
		_mine_cancel()
		_dismantle.finished = true
		_living.say("Pick up the furniture first")
		return
	var n := _mine_n
	# M13l-G: a torch is an ENTITY in an AIR cell (block_id 0, or the -1
	# creative sentinel). Breaking it despawns the entity + drops the torch
	# ITEM — no region byte is ever touched, so the persist/stream masters
	# stay byte-identical with torches in the world.
	var torch := block_id < 0 or _torch_cells.has(cell)
	if torch:
		_break_torch_cell(cell)
	else:
		# Actually break the block via the existing edit path.
		# M9-FIX (orchestrator): edit_block's real signature is (x, y, z, id).
		var previous := get_block_world(cell.x, cell.y, cell.z)
		edit_block(cell.x, cell.y, cell.z, Blocks.Id.AIR)
		if _living and previous == block_id: _living.writs.field.mined(_living, cell, previous)
		preload("res://scripts/play_audio.gd").emit(self, _mine_sound(block_id, true))
		# M11b UPROOT LAW (Mike 11-22: plants must not float): when a SOLID
		# support breaks, a plant rooted directly above it breaks too —
		# world-gen never stacks plants (scatter writes one per column top),
		# so one look-up is complete, no recursion. Re-entrancy guard: the
		# recursive _break_mine skips this block (block_id is a plant).
		if not Blocks.is_plant(block_id):
			var up := get_block_world(cell.x, cell.y + 1, cell.z)
			if Blocks.is_plant(up):
				var nsv := _mine_n
				_mine_n = Vector3i(0, 0, 0)
				_break_mine(cell + Vector3i.UP, up)
				_mine_n = nsv
	if _particles != null:
		var material_id := Blocks.Id.LOG if torch else block_id
		_particles.burst(cell,n,material_id,8 if torch else Blocks.particle_count(block_id))
	_mine_cancel()


func _set_flow(pos: Vector3i, id: int) -> void:
	var cell := Vector2i(pos.x >> 8, pos.z >> 8)
	WorldGen.set_block(regions[cell], pos.x & 255, pos.y, pos.z & 255, id)
	_rmeta[cell].dirty = true
	_has_water = true
	var wk := Vector2i(pos.x >> 4, pos.z >> 4)
	_refresh_flow_column(wk)
	for side: Vector2i in NBR_OFFS:
		var other := Vector2i((pos.x + side.x) >> 4, (pos.z + side.y) >> 4)
		if other != wk:
			_refresh_flow_column(other)


func _refresh_flow_column(wk: Vector2i) -> void:
	if not regions.has(Vector2i(wk.x >> 4, wk.y >> 4)):
		return
	_col_stamp[wk] = int(_col_stamp.get(wk, 0)) + 1
	if _cols.has(wk) and not _colq_set.has(wk):
		_colq_set[wk] = true
		_col_q.append({"k": wk, "d2": 0.0})


func _physics_process(delta: float) -> void:
	if streaming and not _quit_seen:
		_flow.advance(self, delta)
	# M9: first-person arm + hold-to-mine tick (interactive path only).
	# Guarded: scripted/capture paths never spawn these, so this is a no-op
	# there and their physics cadence is unchanged.
	if show_hud and player != null:
		_m9_tick(delta)
	# M6e-CANARY: fingerprint region-0 block bytes; scream if ANY writer
	# mutates them outside edit_block (which self-logs). Catches the
	# between-click clobberer that the tell caught red-handed on Mike's
	# 15:25 session (post=0 confirmed, next click finds pre=2 again).
	if streaming and not regions.is_empty() and OS.get_cmdline_user_args().has("--m6e-diag"):
		var _c0: Dictionary = regions.get(Vector2i(0, 0), {})
		if not _c0.is_empty():
			var _bl: PackedByteArray = _c0["blocks"]
			var _fp := ""
			for _pg in _hot_pages:
				for _o in range(0, 4096, 64):
					_fp += "%02x" % _bl[(_pg << 12) + _o]
			if _canary_fp == "":
				_canary_fp = _fp
			elif _fp != _canary_fp:
				print("M6E_CANARY FLIPPED t=%d (region bytes mutated outside edit; if no M6E_EDIT printed at this tick, an unknown writer struck)" % Time.get_ticks_msec())
				_canary_fp = _fp
	if menu_return_pending:
		_do_menu_return()  # M6: physics-tick driver too (headless gates tick physics first)
	if streaming:
		if player_held_by_stream:
			_hold_tick()
		else:
			# M6e WALK-HOLD (windowed-lab fell-through-tick-61 11-19): the pool
			# backlog can leave solid DATA with NO collision mesh under a moving
			# player (headless serial fallback builds on demand and never showed
			# it; boot-hold only guards spawn). One-column-per-tick bound: while
			# the feet stand on a loaded-but-unregistered column, mount it NOW,
			# same tick, before the player's own physics step.
			_ensure_feet_mounted()
		_stream_tick(delta)



## WALK-HOLD helper: mount the column under the player's feet immediately if
## the region is loaded but the column was still queued (see _physics_process).
func _ensure_feet_mounted() -> void:
	if player == null:
		return
	var fp: Vector3 = player.global_position - Vector3(0, 0.85, 0)
	var fx := int(floor(fp.x))
	var fz := int(floor(fp.z))
	var cell := Vector2i(fx >> 8, fz >> 8)
	if not regions.has(cell):
		return  # unloaded region: boot-hold/queue owns it
	var wk := Vector2i(fx >> 4, fz >> 4)
	if not _cols.has(wk):
		_build_or_rebuild(wk)
		_ev(wk, "FEETMNT")

## M4 boot-hold worker (runs from _physics_process every tick until ground
## under the player exists; called one tick after tree entry so
## set_physics_process(false) actually sticks).
func _hold_tick() -> void:
	if player == null:
		return
	if _home_target != Vector3i.ZERO:
		if not preload("res://scripts/home_spawn.gd").finish_stream(_living): return
		_ensure_feet_mounted()
		return
	if _hold_pinned:
		var p: Vector3 = player.global_position
		if p != _spawn_point_cached:
			player.global_position = _spawn_point_cached
			player.velocity = Vector3.ZERO
	else:
		# first held tick: freeze physics, cache the pin anchor
		player.set_physics_process(false)
		_spawn_point_cached = player.global_position
		_hold_pinned = true
		return
	# ground probe: 0.5 m up through 3.5 m down from the FEET (eye is +0.75)
	var feet: Vector3 = _spawn_point_cached - Vector3(0, 0.85, 0)
	var q := PhysicsRayQueryParameters3D.create(feet + Vector3(0, 0.5, 0), feet - Vector3(0, 3.5, 0))
	q.collision_mask = 1
	q.exclude = [player.get_rid()]  # the capsule itself shares layer 1
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	# LivingWorld cannot tick while held. A restored seat on clear, loaded
	# water can support the player even when the bottom is out of range.
	var seated := false
	if _resume_boat:
		var column := Vector2i(floori(feet.x) >> 4, floori(feet.z) >> 4)
		if not regions.has(Vector2i(column.x >> 4, column.y >> 4)) or not _cols.has(column):
			return
		if _living:
			seated = _living.rowboat.resume_seat(_living)
			if not seated and _boat_ground_wait<300 and _living.ports.resume_pending(_living,feet):
				_boat_ground_wait+=1
				return
			# Give a saved hull priority over swimming. A missing neighbor may
			# still stream in; a blocked or malformed seat must not pin us forever.
			var boat = _living.state.get("rowboat")
			var retry := 300 if _living.rowboat.resume_pending else 0
			if retry == 0 and not seated and hit.is_empty() and boat is Dictionary and not is_same(boat.get("aboard"), false):
				retry = 60
			if _boat_ground_wait < retry:
				_boat_ground_wait += 1
				return
		if not seated and hit.is_empty():
			# For a saved swimmer or fall the 3.5 m ray can't see the bottom.
			# Verify loaded collision below, then resume at the saved height:
			# normal buoyancy/gravity, not a teleport to the ray hit.
			q.to = Vector3(feet.x, -1.0, feet.z)
			hit = get_world_3d().direct_space_state.intersect_ray(q)
	if seated or not hit.is_empty():
		_resume_boat = false
		player.velocity = Vector3.ZERO
		player.set_physics_process(true)
		player_held_by_stream = false


# ---- static pure geometry helpers (callable headless, no scene needed) ----

static func _col_key(cx: int, cz: int) -> int:
	return cx * CHUNKS_SIDE + cz


## Merge the 4 y-chunks of one (cx, cz) column into ONE ArrayMesh (region-
## local vertex coords, positioned in the world by the owning region node)
## + one collision trimesh built from the OPAQUE surface only (water is
## never solid for gameplay per Blocks.gd).
## nbrs: optional {west,north,east,south -> loaded neighbor RegionData} —
## see mesher.gd contract; EMPTY = exact M2 geometry (hash-compatible).
## Returns {"mesh", "shape", "verts", "normals", "colors", "indices"}.
static func build_column_arrays(rdata: Dictionary, cx: int, cz: int,
		nbrs: Dictionary = {}) -> Dictionary:
	# M5a PURE worker entry: merged surface arrays and nothing else — no
	# ArrayMesh, no materials, no server/RID calls (those on pool threads
	# were the 100-200 ms apply spikes and the teardown-hang source). The
	# merge is byte-identical to the pre-M5a build: same order, same offsets.
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	var ou := PackedVector2Array()
	var oi := PackedInt32Array()
	var wv := PackedVector3Array()
	var wn := PackedVector3Array()
	var wc := PackedColorArray()
	var wu := PackedVector2Array()
	var wi := PackedInt32Array()
	# M11 MEADOW: crossed-quad decor bucket (render-only; see merge loop).
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pc := PackedColorArray()
	var pu := PackedVector2Array()
	var pi := PackedInt32Array()
	var pvid := {}  # M11b: id -> merged vertex count (per-id surface slices)
	# M11f LEAF CUTOUT: world_root's own leaf bucket (merged from Mesher pa[3]).
	# Rendered on a dedicated scissored surface; ALSO unioned into the collision
	# trimesh so leaves stay solid blocks (Mike's ruling), just see-through.
	var lv := PackedVector3Array()
	var ln := PackedVector3Array()
	var lc := PackedColorArray()
	var lu := PackedVector2Array()
	var li := PackedInt32Array()
	# Plants sit one voxel above the stored heightmap. Skip empty sky chunks.
	var layers := CHUNKS_Y
	var heights: PackedByteArray = rdata.get("heightmap",PackedByteArray())
	if heights.size() == 65536:
		var highest := 0
		for z in range(cz*16,cz*16+16):
			for x in range(cx*16,cx*16+16):
				highest = maxi(highest,heights[x+z*256])
		layers = mini(layers,((highest+1)>>4)+1)
	var column_flags := {}
	for cy in layers:
		var pa: Array = Mesher.build_chunk_arrays(rdata, cx, cy, cz, nbrs, column_flags)
		var off := Vector3(cx * 16.0, cy * 16.0, cz * 16.0)
		# Clean bucket split (t_5325e276): surface 0 -> opaque bucket,
		# surface 1 -> water bucket, ALWAYS. Pre-fix (pre-M5a rule,
		# replicated verbatim through 3a46eb0) a chunk with zero opaque
		# faces merged its water faces INTO the opaque slot, so water-only
		# chunks (sea level 20 above lake beds h<=15) rode the opaque
		# mesh/material, polluted the hashed sidecar, and became collidable.
		# Pin-safety proven by tests/_bucket_probe.gd: it replays BOTH rules
		# (legacy side reproduces persist 6936b538 / stream 6ca94490 exactly)
		# and every persist/stream window column hashes identical under the
		# new rule too — the mis-slung lakes sit outside both hash windows.
		for sf in 2:  # surface 0 = opaque, surface 1 = water (mesher contract)
			var a: Array = pa[sf]
			if a.is_empty():
				continue
			var v: PackedVector3Array = a[ArrayMesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[ArrayMesh.ARRAY_NORMAL]
			var c: PackedColorArray = a[ArrayMesh.ARRAY_COLOR]
			var u: PackedVector2Array = a[ArrayMesh.ARRAY_TEX_UV]
			var x: PackedInt32Array = a[ArrayMesh.ARRAY_INDEX]
			var vv: PackedVector3Array
			var nn: PackedVector3Array
			var cc: PackedColorArray
			var uu: PackedVector2Array
			var ii: PackedInt32Array
			match sf:
				0:
					vv = ov; nn = on; cc = oc; uu = ou; ii = oi
				1:
					vv = wv; nn = wn; cc = wc; uu = wu; ii = wi
				_:
					vv = pv; nn = pn; cc = pc; uu = pu; ii = pi
			var base: int = vv.size()
			for k in v.size():
				vv.append(v[k] + off)
			nn.append_array(n)
			cc.append_array(c)
			uu.append_array(u)
			for k in x.size():
				ii.append(x[k] + base)
		# M11: the crossed-quad plant surface (only non-empty in columns
		# that actually hold decor). NEVER enters the opaque bucket, so it
		# never reaches _faces_from/_shape_from_faces => zero collision,
		# and it never touches the surface-0 sidecar bytes the persist/
		# stream masters hash (geometry masters still change downstream,
		# because the WORLD has: new X-plane verts + rebased cubes).
		# M11b: pa[2] is now {id -> surface_arrays} — one bucket PER plant
		# id (each id gets its own cutout material = its own column surface;
		# 6 materials max world-wide). Iteration: ascending id, chunk order,
		# vertex order — explicit sort, dict order alone is not the law.
		if pa.size() > 2 and not pa[2].is_empty():
			var pids: Array = pa[2].keys()
			pids.sort()
			for pid in pids:
				var a2: Array = pa[2][int(pid)]
				var v2: PackedVector3Array = a2[ArrayMesh.ARRAY_VERTEX]
				var n2: PackedVector3Array = a2[ArrayMesh.ARRAY_NORMAL]
				var c2: PackedColorArray = a2[ArrayMesh.ARRAY_COLOR]
				var u2: PackedVector2Array = a2[ArrayMesh.ARRAY_TEX_UV]
				var x2: PackedInt32Array = a2[ArrayMesh.ARRAY_INDEX]
				var b2 := pv.size()
				for k in v2.size():
					pv.append(v2[k] + off)
				pn.append_array(n2)
				pc.append_array(c2)
				pu.append_array(u2)
				for k in x2.size():
					pi.append(x2[k] + b2)
				# M11b-FIX (draw-spam hunt 11-22): records RUNS (base, count),
				# not just totals — a plant id reappears once PER y-chunk, so
				# merged runs for one id are INTERLEAVED with the other ids'
				# runs, never one contiguous span. A count-only pvid sliced the
				# wrong vertex ranges and handed the renderer nq-length index
				# arrays (nq % 3 != 0 spam, 6 MB in 100 s, gate 1 hang).
				if not pvid.has(int(pid)):
					pvid[int(pid)] = []
				pvid[int(pid)].append({"b": b2, "n": v2.size()})
		# M11f: merge the leaf bucket (Mesher pa[3]) into world_root's own lv/..
		# arrays with the same column-offset + index-rebase the opaque bucket
		# uses, so leaf verts land in the identical column-local frame (they
		# MUST, or the union collision trimesh sits offset from the mesh).
		if pa.size() > 3 and not pa[3].is_empty():
			var la: Array = pa[3]
			var lvv: PackedVector3Array = la[ArrayMesh.ARRAY_VERTEX]
			var lnn: PackedVector3Array = la[ArrayMesh.ARRAY_NORMAL]
			var lcc: PackedColorArray = la[ArrayMesh.ARRAY_COLOR]
			var luu: PackedVector2Array = la[ArrayMesh.ARRAY_TEX_UV]
			var lxx: PackedInt32Array = la[ArrayMesh.ARRAY_INDEX]
			var lb := lv.size()
			for k in lvv.size():
				lv.append(lvv[k] + off)
			ln.append_array(lnn)
			lc.append_array(lcc)
			lu.append_array(luu)
			for k in lxx.size():
				li.append(lxx[k] + lb)
	return {"mineral": column_flags.has("mineral"), "ov": ov, "on": on, "oc": oc, "ou": ou, "oi": oi,
		"wv": wv, "wn": wn, "wc": wc, "wu": wu, "wi": wi,
		"lv": lv, "ln": ln, "lc": lc, "lu": lu, "li": li,
		"pv": pv, "pn": pn, "pc": pc, "pu": pu, "pi": pi, "pvid": pvid}


static func _faces_from(v: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	# create_trimesh_shape's exact face expansion (index order, per triangle)
	# plus the legacy PHYS_FLIP_WINDING correction, in one place for both the
	# serial and threaded shape paths (collision data stays identical).
	if v.size() == 0 or idx.size() == 0:
		return PackedVector3Array()
	var f := PackedVector3Array()
	f.resize(idx.size())
	if PHYS_FLIP_WINDING:
		var k := 0
		while k + 2 < idx.size():
			f[k] = v[idx[k]]
			f[k + 1] = v[idx[k + 2]]
			f[k + 2] = v[idx[k + 1]]
			k += 3
		while k < idx.size():
			f[k] = v[idx[k]]
			k += 1
	else:
		for k in idx.size():
			f[k] = v[idx[k]]
	return f


static func _shape_from_faces(faces: PackedVector3Array) -> ConcavePolygonShape3D:
	if faces.size() == 0:
		return null
	var shp := ConcavePolygonShape3D.new()
	shp.set_faces(faces)  # main thread; the tree bakes at space insertion
	return shp


static func _union_leaf_collision(a: Dictionary) -> PackedVector3Array:
	# M11f: opaque (surface-0) faces UNION leaf faces -> one collision trimesh.
	# Leaf faces render on their own dedicated scissored surface (the M11e lag
	# fix), but leaves are SOLID blocks (Mike's ruling), so they are added back
	# into the trimesh here — unioned, not relocated (the M11d mistake dropped
	# them from collision entirely). Shared by the serial + threaded shape paths
	# so the two can never drift. Opaque uses the raw ov/oi buckets; verts +
	# indices ride raw through the mesh commit (normals/colors quantize, shape
	# ignores them), so raw == surface-0-readback for the trimesh.
	var f: PackedVector3Array = _faces_from(a["ov"], a["oi"])
	f.append_array(_faces_from(a["lv"], a["li"]))
	return f


static func commit_column_arrays(a: Dictionary,
		plant_mats: Dictionary = {}) -> Dictionary:
	# M5a main-side materialize: server-object creation + memcpy commits only
	# (~2-4 ms); warmed static materials, no shader/first-use surprises.
	var mesh := ArrayMesh.new()
	var has_water: bool = a["wv"].size() > 0
	var pv_by_id: Dictionary = a.get("pvid", {})
	var has_plants: bool = a["pv"].size() > 0
	if a["ov"].size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,
			_arrays(a["ov"], a["on"], a["oc"], a["ou"], a["oi"]))
		var base := _mat_opaque()
		mesh.surface_set_material(0, TexturesPBR.terrain_material(base) if a.get("mineral", false) else base)
	if has_water:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,
			_arrays(a["wv"], a["wn"], a["wc"], a["wu"], a["wi"]))
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mat_water())
	# M11: render-only third surface (X-plane decor). Surface-0 readback for
	# the hashed sidecar + collision is invariant: plants ride their own slot.
	if has_plants:
		# Crossed meadow planes and saplings share one lit cutout surface.
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,
			_arrays(a["pv"], a["pn"], a["pc"], a["pu"], a["pi"]))
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mat_plants())
	# M11f LEAF CUTOUT: dedicated scissored leaf surface, appended LAST (surface
	# 0 = opaque keeps its early-Z + its sidecar readback; transparent surfaces
	# render after opaque regardless of surface index, so append order is a
	# non-issue visually). The scissor lives HERE, on a small leaf-only surface,
	# NOT on surface 0 — that was the M11e lag (scissoring the whole world mesh
	# disabled depth prepass for every block; measured 357 vs 497 fps).
	if a["lv"].size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,
			_arrays(a["lv"], a["ln"], a["lc"], a["lu"], a["li"]))
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mat_leaf())
	return {"mesh": mesh, "has_water": has_water, "has_plants": has_plants}


static func build_column_geometry(rdata: Dictionary, cx: int, cz: int,
		nbrs: Dictionary = {}) -> Dictionary:
	# Legacy main-thread entry (serial mount, _rebuild_col seams, headless
	# gates, perf_bench): pure arrays -> mesh + trimesh shape + the hashed
	# sidecar keys (persist master 6936b538 lineage — v/n/c/i values
	# byte-identical to pre-M5a; shape data identical to create_trimesh_shape).
	var a := build_column_arrays(rdata, cx, cz, nbrs)
	var g: Dictionary = commit_column_arrays(a)
	# Sidecar keys still ride the surface-0 commit READBACK (persist master
	# 6936b538 pinned those bytes): the engine quantizes NORMAL (snorm) +
	# COLOR (8-bit) per element while VERTEX/INDEX ride raw, element-wise
	# and order-preserving. Post bucket-split (t_5325e276) surface 0 is
	# ALWAYS the opaque bucket, never mis-slung water: a column carrying
	# water always has solid beneath it (surface_height >= 1), so chunk 0
	# emits lake-bed faces and surface 0 = opaque by construction. The 24
	# persist + 6 stream window columns contain no water-only chunks
	# (tests/_bucket_probe.gd: every row hashes old==new), so both masters
	# survive the split byte-identical.
	var mesh: ArrayMesh = g["mesh"]
	if mesh.get_surface_count() > 0:
		var ra: Array = mesh.surface_get_arrays(0)  # opaque bucket = surface 0 (invariant)
		g["verts"] = ra[ArrayMesh.ARRAY_VERTEX]
		g["normals"] = ra[ArrayMesh.ARRAY_NORMAL]
		g["colors"] = ra[ArrayMesh.ARRAY_COLOR]
		g["indices"] = ra[ArrayMesh.ARRAY_INDEX]
		g["uvs"] = ra[ArrayMesh.ARRAY_TEX_UV]
		# M11f: collision = opaque faces UNION leaf faces (shared helper, so the
		# serial path here and the threaded path at the worker-apply can never
		# drift). Leaves left surface 0 for the scissored render surface, so the
		# trimesh adds them back explicitly to keep them solid (Mike's ruling).
		g["shape"] = _shape_from_faces(_union_leaf_collision(a))
	else:
		g["shape"] = null
		g["verts"] = a["ov"]
		g["normals"] = a["on"]
		g["colors"] = a["oc"]
		g["indices"] = a["oi"]
		g["uvs"] = a["ou"]
	return g


static func _arrays(v: PackedVector3Array, n: PackedVector3Array,
		c: PackedColorArray, u: PackedVector2Array, i: PackedInt32Array) -> Array:
	var a: Array = []
	a.resize(ArrayMesh.ARRAY_MAX)
	a[ArrayMesh.ARRAY_VERTEX] = v
	a[ArrayMesh.ARRAY_NORMAL] = n
	a[ArrayMesh.ARRAY_COLOR] = c
	a[ArrayMesh.ARRAY_TEX_UV] = u
	a[ArrayMesh.ARRAY_INDEX] = i
	return a


static func _collide(v: PackedVector3Array, n: PackedVector3Array,
		i: PackedInt32Array) -> ConcavePolygonShape3D:
	if v.size() == 0:
		return null
	var idx := i.duplicate()
	if PHYS_FLIP_WINDING:
		var j := 0
		while j + 2 < idx.size():
			var t := idx[j + 1]
			idx[j + 1] = idx[j + 2]
			idx[j + 2] = t
			j += 3
	var cm := ArrayMesh.new()
	var ca: Array = []
	ca.resize(ArrayMesh.ARRAY_MAX)
	ca[ArrayMesh.ARRAY_VERTEX] = v
	ca[ArrayMesh.ARRAY_INDEX] = idx
	cm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ca)
	return cm.create_trimesh_shape()


# Materials mirror mesher.gd's private statics (vertex-color albedo modulating
# the M3a TexturesAtlas texture, NEAREST filtering; water unshaded + alpha).
# Kept local so the frozen W2 file stays untouched.
static var _opa: StandardMaterial3D
static var _wat: ShaderMaterial
static var _plt: ShaderMaterial

static func _mat_opaque() -> StandardMaterial3D:
	if _opa == null:
		_opa = StandardMaterial3D.new()
		if _gfx_textures_on():
			# W0-PLUMB: opaque surfaces ride the 256px woven PBR atlas
			# (albedo + normal + ORM-G roughness), lit by the M12 sun/sky.
			_opa.albedo_texture = TexturesPBR.albedo_tex()
			_opa.normal_enabled = true
			_opa.normal_texture = TexturesPBR.normal_tex()
			_opa.roughness_texture = TexturesPBR.orm_tex()
			_opa.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			_opa.vertex_color_use_as_albedo = true  # 12-18: COLOR now carries
			# pure skylight gray (mesher gray_col branch) — palette stays out
			# of the PBR look, darkness comes back. See mesher.gd face loop.
			# Mipmaps live in the atlas .import sidecars (added 12-18).
			# MIPs+aniso not optional: 256px tiles minify hard at vista
			# range; the old NEAREST_WITH_MIPS law was a 16px-tile rule.
			_opa.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		else:
			# M6 graphics/textures=false => classic flat look: vertex color
			# alone paints BLOCKS.PALETTE, no textures, no normal/rough.
			_opa.albedo_texture = null
			_opa.vertex_color_use_as_albedo = true
			_opa.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		# M11f (reverts the M11e scissor): surface 0 = PURE opaque blocks, NO
		# alpha discard. Scissoring surface 0 (M11e) disabled the depth prepass
		# for the ENTIRE world mesh — measured 357 vs 497 fps even facing blank
		# ground and far worse under canopy overdraw (Mike 11-23 08:19 "lags
		# really bad"). The foliage cutout now lives on _mat_leaf, a dedicated
		# small leaf-only surface, so everything else keeps early-Z.
	return _opa


static var _lf: StandardMaterial3D
static func _mat_leaf() -> StandardMaterial3D:
	# M11f LEAF CUTOUT (Mike 11-23 07:20 ruling, 08:19 perf fix): leaves are
	# SOLID blocks (collision via _union_leaf_collision) whose SEE-THROUGH look
	# comes from the atlas LEAF column's alpha + ALPHA_SCISSOR here — but on a
	# surface that holds ONLY leaf faces, so the discard costs frames on that
	# small subset instead of the whole world. Mirrors _mat_plant's proven
	# scissor pattern (binary 0.5 discard, deterministic, no blend/sort).
	if _lf == null:
		_lf = StandardMaterial3D.new()
		_lf.vertex_color_use_as_albedo = true
		_lf.albedo_texture = TexturesPBR.cutout_tex() if _gfx_textures_on() else null
		_lf.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_lf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_lf.alpha_scissor_threshold = 0.5  # 4.7 API: bare float, no hint enum
		_lf.cull_mode = BaseMaterial3D.CULL_DISABLED  # M11g: leaves are SEE-THROUGH,
		# so backface culling punches holes: through one leaf's alpha gap you'd hit
		# the neighbour leaf's ALREADY-CULLED facing side -> straight to sky (Mike
		# "you should only really see other leaves"). Rendering both sides fills
		# the canopy; adjacent coincident walls are the same alpha-cut texture, so
		# any z-fight is invisible. Plants use the same CULL_DISABLED for this reason.
	return _lf


static func _mat_water() -> ShaderMaterial:
	var rays:bool = SettingsStore.current().get('graphics/ray_reflections',false)==true and RenderingServer.get_current_rendering_method()=='forward_plus'
	if _wat == null or _wat.get_meta('rays',false)!=rays:
		_wat = ShaderMaterial.new()
		_wat.set_meta('rays',rays)
		_wat.shader = load('res://scripts/water_rays.gdshader') if rays else preload("res://scripts/water.gdshader")
		_wat.set_shader_parameter("ripples", _gfx_textures_on())
	return _wat


static func _mat_plants() -> ShaderMaterial:
	if _plt == null:
		_plt = ShaderMaterial.new()
		_plt.shader = preload("res://scripts/meadow.gdshader")
		_plt.set_shader_parameter("plants", TexturesPlants.texture())
		_plt.set_shader_parameter("textured", _gfx_textures_on())
	return _plt


## Deterministic spawn scan (also used by the interactive scene, so every
## mode starts on the same block). Returns capsule-center position in the
## region's LOCAL coords (valid as world coords for region (0,0), which is
## the only region find_spawn is ever run against).
static func find_spawn(rdata: Dictionary) -> Vector3:
	for z in range(64, 240):
		for x in range(64, 256 - CORRIDOR_LEN):
			if not _spawn_ok_col(rdata, x, z):
				continue
			var t0 := WorldGen.top_solid(rdata, x, z)
			var clear := true
			for dz in range(CORRIDOR_ROWS):
				for dx in range(CORRIDOR_LEN):
					if not _col_along_path(rdata, x + dx, z + dz, t0):
						clear = false
						break
				if not clear:
					break
			if clear:
				return Vector3(x + 0.5, t0 + 2.45, z + 0.5)
	return Vector3(-1, -1, -1)


static func _spawn_ok_col(rdata: Dictionary, x: int, z: int) -> bool:
	var t := WorldGen.top_solid(rdata, x, z)
	if t < SPAWN_MIN_TOP:
		return false
	if WorldGen.column_height(rdata, x, z) != t:  # heightmap > solid top = water above
		return false
	if not GROUND_IDS.has(WorldGen.block_at(rdata, x, t, z)):
		return false
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var t2 := WorldGen.top_solid(rdata, x + dx, z + dz)
			if t2 < SPAWN_MIN_TOP or absi(t2 - t) > 1:
				return false
			if WorldGen.column_height(rdata, x + dx, z + dz) != t2:
				return false
			if not GROUND_IDS.has(WorldGen.block_at(rdata, x + dx, t2, z + dz)):
				return false
	return true


static func _col_along_path(rdata: Dictionary, x: int, z: int, t_ref: int) -> bool:
	if x >= 256 or z < 0 or z >= 256:
		return false
	var t := WorldGen.top_solid(rdata, x, z)
	if t != t_ref:  # EXACT flat or the 1.0 m cliff stops the walker dead
		return false
	if WorldGen.column_height(rdata, x, z) != t:
		return false
	return GROUND_IDS.has(WorldGen.block_at(rdata, x, t, z))


## Amanatides & Woo voxel DDA from an eye position along dir (normalized
## internally), sampling WORLD coords across every loaded region (M3b) or
## the single rd_static region (M2 legacy path). Returns {} or
## {block: Vector3i (WORLD coords), normal: Vector3i, dist: float}.
## M11b (Mike 11-22: "the grass and flowers do not break"): plants are
## non-solid but TARGETABLE (plants=true) for mine/place/aim paths only;
## movement + every legacy caller keep the solid-only law untouched.
static func raycast_voxel(from: Vector3, dir: Vector3, max_dist: float,
		plants: bool = false, torch_stop: bool = false, water_stop:bool=false) -> Dictionary:
	if dir.length_squared() < 1e-12 or (worlds_ref.is_empty() and rd_static.is_empty()):
		return {}
	var d := dir.normalized()
	var bx := int(floor(from.x))
	var by := int(floor(from.y))
	var bz := int(floor(from.z))
	var sx := 1 if d.x > 0.0 else (-1 if d.x < 0.0 else 0)
	var sy := 1 if d.y > 0.0 else (-1 if d.y < 0.0 else 0)
	var sz := 1 if d.z > 0.0 else (-1 if d.z < 0.0 else 0)
	var dx := INF if d.x == 0.0 else absf(1.0 / d.x)
	var dy := INF if d.y == 0.0 else absf(1.0 / d.y)
	var dz := INF if d.z == 0.0 else absf(1.0 / d.z)
	var tmax_x := INF if d.x == 0.0 else ((bx + (1.0 if sx > 0 else 0.0)) - from.x) / d.x
	var tmax_y := INF if d.y == 0.0 else ((by + (1.0 if sy > 0 else 0.0)) - from.y) / d.y
	var tmax_z := INF if d.z == 0.0 else ((bz + (1.0 if sz > 0 else 0.0)) - from.z) / d.z
	var b0 := _sample_world(bx, by, bz)
	# M13l-G: a torch entity occupies a cell that is otherwise AIR. The DDA
	# targets it via the live world's cell set (torch_cells_ref mirrors the
	# worlds_ref static pattern); torch_stop opts in, legacy callers unaffected.
	if (b0 >= 0 and (Blocks.is_solid(b0) or (plants and Blocks.is_plant(b0)))) \
			or (torch_stop and b0 >= 0 and torch_cells_ref.has(Vector3i(bx, by, bz))):
		return {"block": Vector3i(bx, by, bz), "normal": Vector3i.ZERO, "dist": 0.0}
	for _it in 512:  # M6e1: 128 could not see ~100+ blocks over hilly air
		var axis := 0
		if tmax_y < tmax_x:
			axis = 1
		if tmax_z < (tmax_x if axis == 0 else tmax_y):
			axis = 2
		var t: float
		match axis:
			0:
				t = tmax_x
				bx += sx
				tmax_x += dx
			1:
				t = tmax_y
				by += sy
				tmax_y += dy
			2:
				t = tmax_z
				bz += sz
				tmax_z += dz
		if t > max_dist:
			return {}
		var id := _sample_world(bx, by, bz)
		if (id >= 0 and (Blocks.is_solid(id) or (plants and Blocks.is_plant(id)) or (water_stop and id==Blocks.Id.WATER))) \
				or (torch_stop and id >= 0 and torch_cells_ref.has(Vector3i(bx, by, bz))):
			var nrm := Vector3i.ZERO
			match axis:
				0: nrm = Vector3i(-sx, 0, 0)
				1: nrm = Vector3i(0, -sy, 0)
				2: nrm = Vector3i(0, 0, -sz)
			return {"block": Vector3i(bx, by, bz), "normal": nrm, "dist": t}
	return {}


# Static world sources for ray sampling. worlds_ref (streaming: the live
# regions dict of the active WorldRoot) wins over rd_static (M2 single-region
# legacy: set_ray_world(); its own rx/rz translate WORLD probe coords into
# region-local, which is identity for region (0,0) — so M2 behavior verbatim).
static var rd_static: Dictionary = {}
static var worlds_ref: Dictionary = {}
# M13l-G: the live world's torch-cell set (Vector3i -> true). Mirrors the
# worlds_ref pattern: assigned by reference at streaming boot, so the static
# DDA can TARGET torch entities (AIR cells) when torch_stop is requested.
static var torch_cells_ref: Dictionary = {}

static func set_ray_world(rdata: Dictionary) -> void:
	rd_static = rdata


## Block id at WORLD coords across loaded regions; -1 = unloaded cell or y
## out of [0,256).
static func _sample_world(x: int, y: int, z: int) -> int:
	if not worlds_ref.is_empty():
		var rd: Dictionary = worlds_ref.get(Vector2i(x >> 8, z >> 8), {})
		if rd.is_empty():
			return -1
		return WorldGen.block_at(rd, x & 255, y, z & 255)
	if not rd_static.is_empty():
		return WorldGen.block_at(rd_static, x - ((rd_static["rx"] as int) << 8), y,
			z - ((rd_static["rz"] as int) << 8))
	return -1


## Flip a block + keep the column heightmap honest (RegionIO + scans read it).
## x/y/z are REGION-LOCAL. Returns affected region-local column keys (base
## chunk + in-region border-neighbor columns; cross-REGION neighbors are
## handled by the WorldRoot instance edit path).
static func apply_edit_static(rdata: Dictionary, x: int, y: int, z: int, id: int) -> Array[int]:
	WorldGen.set_block(rdata, x, y, z, id)
	var blocks: PackedByteArray = rdata["blocks"]
	var hm: PackedByteArray = rdata["heightmap"]
	var colbase := (x << 8) + (z << 16)
	var top := 0
	var yy := 255
	while yy > 0 and blocks[colbase + yy] == Blocks.Id.AIR:
		yy -= 1
	top = yy
	hm[x + z * 256] = top
	var cx := x >> 4
	var cz := z >> 4
	var cols: Array[int] = [_col_key(cx, cz)]
	if (x & 15) == 0 and cx > 0:
		cols.append(_col_key(cx - 1, cz))
	if (x & 15) == 15 and cx + 1 < CHUNKS_SIDE:
		cols.append(_col_key(cx + 1, cz))
	if (z & 15) == 0 and cz > 0:
		cols.append(_col_key(cx, cz - 1))
	if (z & 15) == 15 and cz + 1 < CHUNKS_SIDE:
		cols.append(_col_key(cx, cz + 1))
	# M13: skylight is on-the-fly from the heightmap (updated above), so a
	# dig/place needs no light re-propagation — rebuilt columns sample the new
	# surface height automatically.
	return cols


# ---- region lifecycle (streaming) ------------------------------------------

## Load beats generate: a .gdr for (seed, rx, rz) on disk wins; corrupt or
## mismatched files fall back to regeneration (logged, never fatal).
func _load_or_gen_cell(rx: int, rz: int) -> Dictionary:

	var p := RegionIO.region_path(_save_base, _cfg_seed, rx, rz)
	if FileAccess.file_exists(p):
		var got := _load_valid_region(p, Vector2i(rx, rz))
		if not got.is_empty():
			return got
	_gen_n += 1
	_last_src = "gen"
	return WorldGen.generate_region(_cfg_seed, rx, rz, false)





## validated disk fetch + counter/provenance accounting (M5a: shared with the

## threaded dispatcher, where disk loads run inline on main at ~6.7 ms while

## the ~180 ms generate is pool work).

func _load_valid_region(p: String, cell: Vector2i) -> Dictionary:

	var got: Dictionary = RegionIO.load_region(p)
	if not got.is_empty() and int(got["seed"]) == _cfg_seed \
			and int(got["rx"]) == cell.x and int(got["rz"]) == cell.y:
		_disk_n += 1
		_last_src = "disk"
		preload('res://scripts/terrace_repair.gd').restore(got,p.get_base_dir())
		return got
	push_warning("WorldRoot: bad/foreign region file %s — regenerating" % p)
	return {}


func _register_region(cell: Vector2i, rdata: Dictionary, src: String) -> void:
	if regions.has(cell):
		# M6e-STOMP-GUARD: an async landing (worker gen task / disk reload
		# dispatched minutes ago) carrying a PRE-EDIT snapshot must never
		# overwrite a LIVE region. Live = mounted columns (meshes/collision
		# paint from it) or dirty edits not yet flushed. Symptom prevented:
		# "dig 3 blocks, 4th click reverts all 3 + can't move" — stale data
		# install stomped the dicts AND the old scene node leaked collision.
		# Legit same-session re-registration is structurally impossible:
		# _unload_far flushes+reaps before _required_now can re-queue.
		var m0: Dictionary = _rmeta[cell]
		var mounted: int = 0
		for wk0 in (m0["cols"] as Array):
			if _cols.has(wk0):
				mounted += 1
		print("M6E_STOMP_GUARD cell=%s src=%s dirty=%s mounted=%d — kept live, dropped %s" % [
			str(cell), src, str(bool(m0["dirty"])), mounted, src])
		return
	# A world may have placed torches and furniture but no voxel file yet.
	# Apply reservations on main, after either generation path and before meshing.
	if src == 'gen' and rdata.has('old_spans'):
		preload('res://scripts/terrace_repair.gd').restore(rdata,region_file_path(cell.x,cell.y).get_base_dir())
		rdata.erase('old_spans')
	regions[cell] = rdata
	if src == "disk":
		_flow.restore(region_file_path(cell.x, cell.y), cell, rdata)
	_flow.region_ready(cell)
	if streaming and not _has_water and _region_has_water(rdata):
		# M5a: latch the shimmer from region DATA at registration. Column
		# meshing moved off the main thread — the mount-time latch would
		# now depend on worker completion order (non-deterministic capture
		# shimmer phase). A C++ PackedByteArray.find over 4 MB is ~1 ms
		# and fires on identical data regardless of scheduling.
		_has_water = true
	var node := Node3D.new()
	node.name = "Region_%d_%d" % [cell.x, cell.y]
	node.position = Vector3(cell.x * 256.0, 0.0, cell.y * 256.0)
	add_child(node)
	_rmeta[cell] = {"dirty": rdata.erase('terrace_changed'), "src": src, "node": node, "cols": []}
	# M13l: spawn entities for any torches saved in this region (interactive only).
	_spawn_torches_in_region(cell, rdata)


## M5a: does this region's block data contain WATER anywhere? (shimmer
## unlock; deterministic across scheduling because it reads raw bytes.)
static func _region_has_water(rdata: Dictionary) -> bool:
	var blocks: PackedByteArray = rdata.get("blocks", PackedByteArray())
	return blocks.find(Blocks.Id.WATER) >= 0


func _nbrs_for(cell: Vector2i) -> Dictionary:
	return {
		"west": regions.get(Vector2i(cell.x - 1, cell.y), {}),
		"north": regions.get(Vector2i(cell.x, cell.y - 1), {}),
		"east": regions.get(Vector2i(cell.x + 1, cell.y), {}),
		"south": regions.get(Vector2i(cell.x, cell.y + 1), {}),
	}


## Enqueue every not-yet-mounted column of a loaded region (distance-sorted
## at pop time by d2 to the current player position).
func _queue_region_cols(cell: Vector2i) -> void:
	var m: Dictionary = _rmeta[cell]
	var base := Vector2i(cell.x * CHUNKS_SIDE, cell.y * CHUNKS_SIDE)
	for cz in CHUNKS_SIDE:
		for cx in CHUNKS_SIDE:
			var wk := base + Vector2i(cx, cz)
			if not (m["cols"] as Array).has(wk):
				(m["cols"] as Array).append(wk)  # may repeat across reload cycles; erase-tolerant
			if _cols.has(wk) or _colq_set.has(wk):
				continue
			if mesh_radius_blocks > 0.0 and _col_d2(wk) > mesh_radius_blocks * mesh_radius_blocks:
				continue  # requeued when the anchor moves
			_colq_set[wk] = true
			_col_q.append({"k": wk, "d2": _col_d2(wk)})
			_ev(wk, "QREG")


# Retain two extra chunk rings to avoid rebuilding on a short backtrack.
func _trim_columns() -> void:
	var outer := (mesh_radius_blocks+32.0)*(mesh_radius_blocks+32.0)
	for wk in _cols.keys():
		if _col_d2(wk)>outer:
			_cols[wk].node.queue_free()
			_cols.erase(wk)
	var keep := []
	for task in _col_q:
		if _col_d2(task.k)>outer:
			_colq_set.erase(task.k)
		else:
			keep.append(task)
	_col_q = keep


func _col_d2(wk: Vector2i) -> float:
	var pc := _anchor_pos
	var dx := wk.x * 16.0 + 8.0 - pc.x
	var dz := wk.y * 16.0 + 8.0 - pc.z
	return dx * dx + dz * dz


## Rebuild (or fresh-build) tasks for the columns of LOADED neighbors that
## touch `cell` — called when cell's data arrives or departs so shared-plane
## faces re-converge (cull on arrival, walls on departure).
const NBR_OFFS := [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]


func _queue_nbr_borders(cell: Vector2i) -> void:
	for off in NBR_OFFS:
		var n: Vector2i = cell + off
		if not regions.has(n):
			continue
		var base := Vector2i(n.x * CHUNKS_SIDE, n.y * CHUNKS_SIDE)
		for i in CHUNKS_SIDE:
			var wk: Vector2i
			match off.x:
				-1: wk = Vector2i(n.x * CHUNKS_SIDE + CHUNKS_SIDE - 1, base.y + i)  # n east edge
				1: wk = Vector2i(n.x * CHUNKS_SIDE, base.y + i)                      # n west edge
				_:
					if off.y == -1:
						wk = Vector2i(base.x + i, n.y * CHUNKS_SIDE + CHUNKS_SIDE - 1)  # n south edge
					else:
						wk = Vector2i(base.x + i, n.y * CHUNKS_SIDE)                     # n north edge
			if _cols.has(wk) and not _colq_set.has(wk):
				_colq_set[wk] = true
				_col_q.append({"k": wk, "d2": 0.0})  # seam corrections are urgent


func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _flush_cell(cell: Vector2i) -> bool:
	var p := RegionIO.region_path(_save_base, _cfg_seed, cell.x, cell.y)
	if _flow.save_region(p, cell, regions[cell]):
		_rmeta[cell]["dirty"] = false
		_flush_n += 1
		return true
	return false


## Flush every dirty region (interval timer, unload, and the M4 save-on-quit
## hook). Returns number of regions written.
func flush_dirty() -> int:
	if is_instance_valid(_living) and _living.mana_dirty:
		_living.save()
	return _flush_dirty_regions()


func _flush_dirty_regions() -> int:
	var n := 0
	for cell in _rmeta:
		if _rmeta[cell]["dirty"] and _flush_cell(cell):
			n += 1
	return n


func _unload_far() -> void:
	var keep := load_radius + unload_margin
	var doomed: Array = []
	for cell in regions:
		if _cheb(_anchor, cell) > keep:
			doomed.append(cell)
	for cell in doomed:
		if _rmeta[cell]["dirty"]:
			_flush_cell(cell)
		var m: Dictionary = _rmeta[cell]
		# surviving neighbors must re-grow the wall faces that pointed into
		# this region (captured BEFORE erase; _queue_nbr_borders is a no-op
		# once the cell is gone from `regions`)
		var nbr_cells: Array = []
		for off in NBR_OFFS:
			var n: Vector2i = cell + off
			if regions.has(n):
				nbr_cells.append(n)
		for wk in (m["cols"] as Array):
			_cols.erase(wk)
			_colq_set.erase(wk)
		# strip this region's queued tasks (any pending builds die with the data)
		var kept: Array = []
		for t in _col_q:
			if (t["k"] as Vector2i).x >> 4 != (cell.x as int) \
					or (t["k"] as Vector2i).y >> 4 != (cell.y as int):
				kept.append(t)
		_col_q = kept
		m["node"].free()
		# M13l: free this region's torch entities before the data goes.
		_remove_torches_in_region(cell)
		_flow.unload(cell)
		regions.erase(cell)
		_rmeta.erase(cell)
		for n in nbr_cells:
			_queue_nbr_borders(n)  # walls reappear at the departed edge


func _queue_required() -> void:
	for dz in range(-load_radius, load_radius + 1):
		for dx in range(-load_radius, load_radius + 1):
			var cell := Vector2i(_anchor.x + dx, _anchor.y + dz)
			if regions.has(cell) or _inq.has(cell):
				continue
			_inq[cell] = true
			_gen_q.append(cell)


func _pop_nearest_gen() -> Vector2i:
	var besti := 0
	var bestk := INF
	var c := _anchor
	for i in _gen_q.size():
		var cell: Vector2i = _gen_q[i]
		var d2 := float(_cheb(c, cell)) * 1e6 + float((cell.x - c.x) * (cell.x - c.x)
			+ (cell.y - c.y) * (cell.y - c.y))
		if bestk == INF or d2 < bestk:
			bestk = d2
			besti = i
	var out: Vector2i = _gen_q[besti]
	_gen_q.remove_at(besti)
	_inq.erase(out)
	return out


var _anchor_pos := Vector3.ZERO  # live player position (region math)


## One time-sliced streaming step. M5a: with threaded_streaming a tick

## harvests finished pool results (main-thread node assembly under

## assembly_budget_ms), then dispatches fresh pool work; the M3b serial

## slicing (threaded_streaming=false) is extracted verbatim into

## _serial_slice — the exact path every M3b/M4 number came from.

func _stream_tick(delta: float) -> void:

	var t0 := Time.get_ticks_usec()
	if _quit_seen:
		return  # M5a: quit requested: no fresh pool work past the join window
	
	_st_n += 1
	# dirty flush timer (gameplay time)
	_flush_t += delta
	if _flush_t >= flush_interval:
		_flush_t = 0.0
		var _f0 := Time.get_ticks_usec()
		var _fn := flush_dirty()
		_dbg("FLUSH t=%d n=%d ms=%.1f" % [_st_n, _fn, (Time.get_ticks_usec() - _f0) / 1000.0])
		_inventory_save_if_dirty()  # M10: JSON piggybacks this proven cadence
	# anchor follow (region-granular; cheap per-tick math)
	var pc := player.global_position if player != null else global_position
	if _home_target != Vector3i.ZERO: pc = Vector3(_home_target)
	_anchor_pos = pc
	var cc := Vector2i(floori(pc.x) >> 8, floori(pc.z) >> 8)
	var center := Vector2i(floori(pc.x)>>4,floori(pc.z)>>4)
	var moved_region := cc != _anchor
	if moved_region:
		_anchor = cc
		_queue_required()
		_unload_far()
	if moved_region or (mesh_radius_blocks > 0 and center != _mesh_center):
		_mesh_center = center
		if mesh_radius_blocks > 0:
			_trim_columns()
		for cell in regions:
			_queue_region_cols(cell)  # picks up mesh_radius skips + re-scores below
		_rescore_cols()
	var seg_pe := t0
	var seg_pa := t0
	var seg_pb := t0
	var seg_pc := t0
	var seg_pd := t0
	if _thr_resolved:
		seg_pe = Time.get_ticks_usec()
		seg_pa = seg_pe
		_collect_gen_results()
		seg_pb = Time.get_ticks_usec()
		_collect_col_results(t0)
		seg_pc = Time.get_ticks_usec()
		_dispatch_work(t0)
		seg_pd = Time.get_ticks_usec()
		if work_dbg > 0:
			work_dbg -= 1
			_dbg("PHASES t=%d prelude=%.1f collect_gen=%.1f collect_col=%.1f dispatch=%.1f" % [
				_st_n, (seg_pe - t0) / 1000.0, (seg_pb - seg_pa) / 1000.0, (seg_pc - seg_pb) / 1000.0, (seg_pd - seg_pc) / 1000.0])
	else:
		_serial_slice(t0)
	# M5a diag (TEMP): tasks in flight longer than 3 s are the stall we are
	# chasing; poll their completion flags so the log says whether the pool
	# is lying or the main side lost the ledger.
	if _thr_resolved and not _col_inflight.is_empty() and stuck_log_left > 0:
		var _oldest_us := Time.get_ticks_usec()
		for _e in _col_inflight:
			_oldest_us = mini(_oldest_us, int(_e.get("disp_us", 0)))
		if (Time.get_ticks_usec() - _oldest_us) / 1000.0 > 3000.0:
			stuck_log_left -= 1
			var parts: Array = []
			for _e2 in _col_inflight:
				parts.append("%s done=%s" % [str(_e2["wk"]),
					str(WorkerThreadPool.is_task_completed(int(_e2["id"])))])
			_dbg("TASK_STUCK t=%d n=%d %s" % [_st_n, parts.size(), " ".join(parts)])
	var work_us := Time.get_ticks_usec() - t0
	_work_us_total += work_us
	_worst_frame = maxf(_worst_frame, work_us / 1000.0)
	# M5a gate instrumentation (perf_test reads nothing here; transient diag):
	if work_us > 40000:
		var _age := 0.0
		if not _col_inflight.is_empty():
			var _m := 1 << 62
			for _e3 in _col_inflight:
				_m = mini(_m, int(_e3.get("disp_us", 0)))
			_age = (Time.get_ticks_usec() - _m) / 1000.0
		_dbg("SPIKE t=%d work_ms=%.1f seg prelude=%.1f gen=%.1f col=%.1f disp=%.1f col_age=%.1f gen_inf=%d col_inf=%d ready=%d pend_q=%d cols=%d" % [
			_st_n, work_us / 1000.0, (seg_pe - t0) / 1000.0, (seg_pb - seg_pa) / 1000.0,
			(seg_pc - seg_pb) / 1000.0, (seg_pd - seg_pc) / 1000.0,
			_age, _gen_inflight.size(), _col_inflight.size(),
			_col_ready.size(), _col_q.size(), _cols.size()])
	_update_boot_latch()





## M3b budget rules, kept verbatim (card scope 2): at most ONE region

## load/generate per tick (measured ~300 ms; allowed to complete), OR column

## meshes until frame_budget_ms elapsed; never more than one task overshoots

## the budget (a single column ~30-60 ms worst observed).

func _serial_slice(t0: int) -> void:

	var did_cols := false
	while true:
		var elapsed_ms := (Time.get_ticks_usec() - t0) / 1000.0
		if elapsed_ms >= frame_budget_ms:
			break
		if not _gen_q.is_empty() and not did_cols:
			var cell := _pop_nearest_gen()
			if not regions.has(cell):
				var tg0 := Time.get_ticks_usec()
				var rdata := _load_or_gen_cell(cell.x, cell.y)
				_register_region(cell, rdata, _last_src)
				var gms := (Time.get_ticks_usec() - tg0) / 1000.0
				_worst_gen = maxf(_worst_gen, gms)
				_queue_region_cols(cell)
				_queue_nbr_borders(cell)  # re-converge shared-plane faces
			break  # gen frame = gen only; columns resume next tick
		if _col_q.is_empty():
			break
		if elapsed_ms > frame_budget_ms - 90.0:
			break  # headroom: never START a column that overshoots ~500 ms
		var wk := _pop_nearest_col()
		var tc0 := Time.get_ticks_usec()
		_build_or_rebuild(wk)
		var cms := (Time.get_ticks_usec() - tc0) / 1000.0
		_worst_task = maxf(_worst_task, cms)
		if cms > 400.0:
			_dbg("TASK_SLOW k=%s %.1f ms (cols=%d pend=%d)" % [str(wk), cms, _cols.size(), _col_q.size()])
		did_cols = true




# ---- M5a worker-thread pool pipeline (streaming + threaded_streaming) -----

# Contract (verified byte-identical by tests/perf_bench.gd; perf_test.gd

# re-checks at runtime): a pool task receives ONLY its slot Dictionary plus

# by-value data refs (rd, nbrs, seed/coords) and writes ONLY into its own

# slot. No scene-tree, no renderer, no shared writes anywhere else. Main

# polls is_task_completed, waits each task EXACTLY once, then applies on

# main. Materials/atlas are warmed on main in _ready before first dispatch.



func _gen_task(slot: Dictionary, seed: int, rx: int, rz: int) -> void:

	var t0 := Time.get_ticks_usec()
	slot["rd"] = WorldGen.generate_region(seed, rx, rz, false)
	slot["us"] = Time.get_ticks_usec() - t0





func _col_task(slot: Dictionary, rd: Dictionary, cx: int, cz: int, nbrs: Dictionary) -> void:
	# M5a: worker thread — PURE data only (see build_column_arrays rationale).
	# (M6e 11-19: a 'private snapshot' experiment died here — PackedByteArray
	#  members ride COW *references*, so a cheap per-column copy was provably
	#  wrong-sized; the stamp protocol + MOUNT-NOW own this hazard instead.)
	var t0 := Time.get_ticks_usec()
	slot["arrs"] = build_column_arrays(rd, cx, cz, nbrs)
	slot["us"] = Time.get_ticks_usec() - t0


func _required_now(cell: Vector2i) -> bool:

	return _cheb(_anchor, cell) <= load_radius





## pop nearest required cell but KEEP it in _inq (dispatch bookkeeping:

## _inq erases at register-or-discard time, never at pop time, so a

## mid-flight cell is never double-dispatched by an anchor move).

func _pop_nearest_gen_cell() -> Vector2i:

	var besti := 0
	var bestk := INF
	var c := _anchor
	for i in _gen_q.size():
		var cell: Vector2i = _gen_q[i]
		var d2 := float(_cheb(c, cell)) * 1e6 + float((cell.x - c.x) * (cell.x - c.x)
			+ (cell.y - c.y) * (cell.y - c.y))
		if bestk == INF or d2 < bestk:
			bestk = d2
			besti = i
	var out: Vector2i = _gen_q[besti]
	_gen_q.remove_at(besti)
	return out





func _collect_gen_results() -> void:

	if _gen_inflight.is_empty():
		return
	var finished: Array = []
	for cell in _gen_inflight:
		if WorkerThreadPool.is_task_completed(int(_gen_inflight[cell]["id"])):
			finished.append(cell)
	for cell in finished:
		var e: Dictionary = _gen_inflight[cell]
		WorkerThreadPool.wait_for_task_completion(int(e["id"]))
		_gen_inflight.erase(cell)
		_inq.erase(cell)
		_worst_gen = maxf(_worst_gen, float(e["slot"].get("us", 0)) / 1000.0)
		var rdata: Dictionary = e["slot"].get("rd", {})
		if rdata.is_empty() or not _required_now(cell):
			continue  # anchor moved on while the worker ran: drop, re-queue later
		_gen_n += 1
		_last_src = "gen"
		var _r0 := Time.get_ticks_usec()
		_register_region(cell, rdata, "gen")
		_queue_region_cols(cell)
		_queue_nbr_borders(cell)
		_dbg("REG t=%d cell=%s cost=%.1f q_cols=%d" % [
			_st_n, str(cell), (Time.get_ticks_usec() - _r0) / 1000.0, _col_q.size()])





func _collect_col_results(t0: int) -> void:

	if not _col_inflight.is_empty():
		var i := _col_inflight.size() - 1
		while i >= 0:
			var e: Dictionary = _col_inflight[i]
			if WorkerThreadPool.is_task_completed(int(e["id"])):
				WorkerThreadPool.wait_for_task_completion(int(e["id"]))
				_col_inflight.remove_at(i)
				_col_ready.append(e)
			i -= 1
	while not _col_ready.is_empty():
		# M5a: check the budget BEFORE applying — the old check-after let a
		# 47 ms burst through (apply cost is ~3 ms on the median but a mesh
		# + collision assignment can spike 10-30x; cap = hard stop).
		if (Time.get_ticks_usec() - t0) / 1000.0 >= assembly_budget_ms:
			break
		var e2: Dictionary = _col_ready.pop_front()
		_worst_task = maxf(_worst_task, float(e2["slot"].get("us", 0)) / 1000.0)
		var _a0 := Time.get_ticks_usec()
		_apply_col(e2)
		var _ac := (Time.get_ticks_usec() - _a0) / 1000.0
		if _ac > 6.0:
			_dbg("ASM t=%d k=%s cost=%.1f" % [_st_n, str(e2["wk"]), _ac])





func _apply_col(e: Dictionary) -> void:

	var wk: Vector2i = e["wk"]
	var cell: Vector2i = e["cell"]
	if not regions.has(cell):
		return  # region unloaded while building; the by-value refs die here
	if mesh_radius_blocks>0 and _col_d2(wk)>pow(mesh_radius_blocks+32,2):
		return
	if int(e["stamp"]) != int(_col_stamp.get(wk, 0)):
		_ev(wk, "DISCARD e=%d cur=%d" % [int(e["stamp"]), int(_col_stamp.get(wk, 0))])
		# Player edits mount immediately, but a flow wave only refreshes
		# mounted columns. Retry a first mount caught in that race.
		if not _cols.has(wk) and not _colq_set.has(wk):
			_colq_set[wk] = true
			_col_q.append({"k": wk, "d2": _col_d2(wk)})
		return
	if int(e.get("ec", 0)) != _edit_counter:
		_ev(wk, "DISCARD_GBL e=%d cur=%d" % [int(e.get("ec", 0)), _edit_counter])
		return  # M6e-GLOBAL-EDIT-LAW: edits during build life -> stale snapshot cannot paint untouched cols either
	var arrs: Dictionary = e["slot"].get("arrs", {})
	if arrs.is_empty():
		return
	_ev(wk, "APPLY e=%d" % int(e["stamp"]))
	var _c0 := Time.get_ticks_usec()
	var geom: Dictionary = commit_column_arrays(arrs)
	var _c1 := Time.get_ticks_usec()
	geom["shape"] = _shape_from_faces(_union_leaf_collision(arrs))
	var _c2 := Time.get_ticks_usec()
	if stream_debug_prints and (_c1 - _c0) / 1000.0 + (_c2 - _c1) / 1000.0 > 20.0:
		_dbg("COMMIT t=%d k=%s mesh=%.1f trimesh=%.1f ms" % [
			_st_n, str(wk), (_c1 - _c0) / 1000.0, (_c2 - _c1) / 1000.0])
	if _cols.has(wk):
		_update_col_entry(_cols[wk], geom)  # seam rebuild converged
		return
	_msh_probe("MOUNT", wk, geom)
	_assemble_col(cell, wk, geom)





func _dispatch_work(t0: int) -> void:
	var _dp_a := Time.get_ticks_usec()

	# regions: the 6.7 ms disk hit stays inline on main (max 2 per tick, so
	# a cold-cache read burst can never spike a frame); the ~180 ms generate
	# goes to the pool (gen_worker_cap in flight).
	var inline_loads := 0
	var backlog: Array = []
	var _nstat := 0
	while not _gen_q.is_empty():
		var cell := _pop_nearest_gen_cell()
		if regions.has(cell):
			_inq.erase(cell)
			continue
		var p := RegionIO.region_path(_save_base, _cfg_seed, cell.x, cell.y)
		_nstat += 1
		if FileAccess.file_exists(p):
			if inline_loads < 2:
				var loaded := _load_valid_region(p, cell)
				if not loaded.is_empty():
					inline_loads += 1
					_inq.erase(cell)
					var _r1 := Time.get_ticks_usec()
					_register_region(cell, loaded, "disk")
					_queue_region_cols(cell)
					_queue_nbr_borders(cell)
					_dbg("REGD t=%d cell=%s load+q=%.1f" % [
						_st_n, str(cell), (Time.get_ticks_usec() - _r1) / 1000.0])
					continue
				# corrupt/foreign file: fall through to pool regeneration
			else:
				backlog.append(cell)  # on-disk version wins whenever it arrives;
				continue             # never regenerate past a capped inline load
		if _gen_inflight.size() + backlog.size() < gen_worker_cap:
			var slot := {"rx": cell.x, "rz": cell.y}
			var id := WorkerThreadPool.add_task(
				_gen_task.bind(slot, _cfg_seed, cell.x, cell.y), false,
				"voxel_gen_%d_%d" % [cell.x, cell.y])
			_gen_inflight[cell] = {"id": id, "t": _st_n, "slot": slot}
		else:
			backlog.append(cell)
	for cell in backlog:
		_gen_q.append(cell)
	var _dp_b := Time.get_ticks_usec()
	# columns: geometry to the pool, nearest-first (ground under the player
	# always dispatches first). rd + nbrs ride by-value, so the data stays
	# alive even if the region unloads while the worker is mid-build.
	var dispatched := 0
	while not _col_q.is_empty() and _col_inflight.size() < col_worker_cap and dispatched < 64:
		var wk := _pop_nearest_col()
		var cell2 := Vector2i(wk.x >> 4, wk.y >> 4)  # M6e-FIX: wk is a 16-block CHUNK-column key; >>8 (M5a) computed a bogus region cell -> every far column 'unloaded' + died silently (1280 skips/boot)
		if not regions.has(cell2):
			continue  # region unloaded; the queue entry simply dies here
		var slot2 := {}
		var id2 := WorkerThreadPool.add_task(
			_col_task.bind(slot2, regions[cell2], wk.x & 15, wk.y & 15, _nbrs_for(cell2)),
			false, "voxel_col_%d_%d" % [wk.x, wk.y])
		_col_inflight.append({"id": id2, "t": _st_n, "slot": slot2, "wk": wk, "cell": cell2,
			"stamp": int(_col_stamp.get(wk, 0)), "disp_us": Time.get_ticks_usec(), "ec": _edit_counter})
		dispatched += 1
	var _dp_c := Time.get_ticks_usec()
	# M5a: with the pool live, dispatch is dispatch — no serial side-line
	# build (the old keep-alive path added ~200 ms/tick of main-thread work
	# every time the pool happened to be full: 10 concurrent tasks meant it
	# ALWAYS was). The serial build survives only as a stall breaker for a
	# pool that refused the handoff outright (add_task error ids, -1/-2...),
	# and then strictly inside the assembly budget.
	if _col_inflight.is_empty() and not _col_q.is_empty():
		var wk2 := _pop_nearest_col()
		var tc0 := Time.get_ticks_usec()
		_build_or_rebuild(wk2)
		var cms := (Time.get_ticks_usec() - tc0) / 1000.0
		_worst_task = maxf(_worst_task, cms)
		if cms > 400.0:
			_dbg("TASK_SLOW k=%s %.1f ms (cols=%d pend=%d)" % [str(wk2), cms, _cols.size(), _col_q.size()])
	var _dp_d := Time.get_ticks_usec()
	if work_dbg > 0:
		_dbg("DP t=%d gen=%.1f colpop=%.1f serial=%.1f stats=%d gq=%d (q=%d inf=%d)" % [
			_st_n, (_dp_b - _dp_a) / 1000.0, (_dp_c - _dp_b) / 1000.0,
			(_dp_d - _dp_c) / 1000.0, _nstat, _gen_q.size(), _col_q.size(), _col_inflight.size()])





## one-way latch: boot ring registered + every discovered streaming task

## drained. The HUD overlay hides on it; capture batteries have fully

## drained before their first pose, so pinned pixels never see the overlay.

func _update_boot_latch() -> void:

	if boot_fill_done or not streaming:
		return
	if not _gen_q.is_empty() or not _gen_inflight.is_empty() \
			or not _col_q.is_empty() or not _col_inflight.is_empty() \
			or not _col_ready.is_empty():
		return
	var need := (2 * load_radius + 1) * (2 * load_radius + 1)
	if regions.size() < need:
		return
	boot_fill_done = true




func _pop_nearest_col() -> Vector2i:
	var besti := 0
	var bestk := INF
	for i in _col_q.size():
		var d2: float = _col_q[i]["d2"]
		if d2 < bestk:
			bestk = d2
			besti = i
	var wk: Vector2i = _col_q[besti]["k"]
	_col_q.remove_at(besti)
	_colq_set.erase(wk)
	return wk


func _rescore_cols() -> void:
	for t in _col_q:
		t["d2"] = _col_d2(t["k"])


func _build_or_rebuild(wk: Vector2i) -> void:
	var cell := Vector2i(wk.x >> 4, wk.y >> 4)
	if not regions.has(cell):
		return  # unloaded mid-flight; task pruned anyway
	if _cols.has(wk):
		_rebuild_col(wk)
	else:
		_mount_col(cell, wk.x & 15, wk.y & 15)


# ---- column mount / rebuild (single shared path for legacy + streaming) ----

func _mount_col(cell: Vector2i, cx: int, cz: int) -> void:

	var wk := Vector2i(cell.x * CHUNKS_SIDE + cx, cell.y * CHUNKS_SIDE + cz)
	var geom := build_column_geometry(regions[cell], cx, cz, _nbrs_for(cell))
	_assemble_col(cell, wk, geom)





## node assembly half (main thread ONLY; also the apply path for pool-built

## geometries — the geometry itself may have been merged on a worker).

func _assemble_col(cell: Vector2i, wk: Vector2i, geom: Dictionary) -> void:
	if geom.get("has_water", false) and not streaming:
		_has_water = true  # M3a mount-time latch — legacy mode only now
		# (streaming latches on region DATA in _register_region instead: pool
		# build completion order is not deterministic, and a mount-time latch
		# would let capture shimmer phase race)
	var cx := wk.x & 15
	var cz := wk.y & 15
	var node := Node3D.new()
	node.name = "col_%d_%d" % [cx, cz]
	var entry := {"cell": cell}
	var l_mi0 := 0.0
	var l_cs1 := 0.0
	var l_ac1 := 0.0
	var mesh: ArrayMesh = geom["mesh"]
	if mesh.get_surface_count() > 0:
		var _q0 := Time.get_ticks_usec()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		node.add_child(mi)
		entry["mi"] = mi
		l_mi0 = (Time.get_ticks_usec() - _q0) / 1000.0
	if geom["shape"] != null:
		var _q1 := Time.get_ticks_usec()
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 1
		var cs := CollisionShape3D.new()
		cs.shape = geom["shape"]
		body.add_child(cs)
		node.add_child(body)
		entry["cs"] = cs
		l_cs1 = (Time.get_ticks_usec() - _q1) / 1000.0
	entry["node"] = node
	_cols[wk] = entry
	var _q2 := Time.get_ticks_usec()
	_rmeta[cell]["node"].add_child(node)
	l_ac1 = (Time.get_ticks_usec() - _q2) / 1000.0
	if l_mi0 + l_cs1 + l_ac1 > 20.0:
		_dbg("ASMLEG t=%d k=%s mesh=%.1f shape=%.1f attach=%.1f ms" % [
			_st_n, str(wk), l_mi0, l_cs1, l_ac1])


func _rebuild_col(wk: Vector2i) -> void:

	if not _cols.has(wk):
		return  # outside the built set (headless tests): edit still lands in rd
	var entry: Dictionary = _cols[wk]
	var cell: Vector2i = entry["cell"]
	var geom := build_column_geometry(regions[cell], wk.x & 15, wk.y & 15, _nbrs_for(cell))
	_msh_probe("REBUILD", wk, geom)
	_update_col_entry(entry, geom)





func _msh_probe(tag: String, wk: Vector2i, geom: Dictionary) -> void:
	if OS.get_cmdline_user_args().has("--m6e-diag"):
		var gm: Mesh = geom.get("mesh")
		var vt := -1
		var surf := -1
		if gm != null:
			surf = gm.get_surface_count()
			if surf > 0:
				vt = (gm.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		print("M6E_DIAG %s wk=%s render_surfaces=%d render_verts=%d" % [
			tag, str(wk), surf, vt])

func _update_col_entry(entry: Dictionary, geom: Dictionary) -> void:

	if entry.has("mi"):
		(entry["mi"] as MeshInstance3D).mesh = geom["mesh"]
	if entry.has("cs"):
		(entry["cs"] as CollisionShape3D).shape = geom["shape"]


## Block id at WORLD coords; -1 = unloaded/out of range. Instance mirror of
## the static sampler (tests + gameplay).
func get_block_world(x: int, y: int, z: int) -> int:
	if streaming:
		return _sample_world(x, y, z)
	return WorldGen.block_at(rd, x, y, z)  # M2 semantics: rd-local


## Break/place at WORLD block (x,y,z): edit owning region's rd + rebuild
## affected meshes (incl. the neighbor region's touching column when the edit
## sits exactly on a region border) + mark region dirty for persistence.
func edit_block(x: int, y: int, z: int, id: int) -> void:
	var cell := Vector2i(x >> 8, z >> 8)
	var rdata: Dictionary
	if streaming:
		rdata = regions.get(cell, {})
		if rdata.is_empty():
			return  # cell's region not loaded (ray can't hit it anyway)
	else:
		rdata = rd  # M2: primary region only; coords are rd-local == world for (0,0)
		if cell != Vector2i(int(rd["rx"]), int(rd["rz"])):
			return
	var _pre := get_block_world(x, y, z)  # M6e-EDIT-TELL: what the data says at the exact target, pre/post write
	if streaming and cell == Vector2i(0, 0):  # M6e-CANARY: track edited 4KB pages
		_hot_pages[((y & 255) + ((x & 255) << 8) + ((z & 255) << 16)) >> 12] = true
	print("M6E_EDIT pre x=%d y=%d z=%d id=%d pre=%d" % [x, y, z, id, _pre])
	_edit_counter += 1  # M6e-GLOBAL-EDIT-LAW (see _apply_col)
	var cols_local := apply_edit_static(rdata, x & 255, y, z & 255, id)
	if _living and _living.decor.records.has(str(Vector3i(x, y + 1, z))):
		preload("res://scripts/roof_gables.gd").sync(_living.decor)
	if streaming:
		_flow.edited(self, Vector3i(x, y, z), _pre, id)
	# M10: EVERY break path (hold-mine, legacy instant, creative, harness
	# dig) funnels through here = single source of truth for drop spawn.
	# Interactive-only: _inventory null (gates) or drops-off => no entity,
	# no physics, pins untouched. Water->[] and leaf-roll handled by the
	# pinned drop table.
	if _inventory != null and id == Blocks.Id.AIR and _pre != Blocks.Id.AIR:
		_spawn_block_drop(Vector3i(x, y, z), _pre)
		if _pre == Blocks.Id.LOG: _cut_tree(Vector3i(x,y,z))
	if _inventory != null and id == Blocks.Id.SAPLING:
		_schedule(Vector3i(x,y,z),id,45.0+float(WorldGen._hash2(_cfg_seed,x,z)%31))
	# M13l-G: torches left the voxel grid (item 116 -> entity, see the
	# torch section) — edit_block no longer special-cases them.
	if streaming:
		_rmeta[cell]["dirty"] = true
	for k in cols_local:
		var wk := Vector2i(cell.x * CHUNKS_SIDE + (k >> 4), cell.y * CHUNKS_SIDE + (k & 15))
		_col_stamp[wk] = int(_col_stamp.get(wk, 0)) + 1  # M5a: void in-flight builds
		# M6e-MOUNT-NOW (11-19 ghost saga — THE fix): _rebuild_col silently
		# early-exits on a column that was queued-but-not-yet-assembled (boot
		# backlog / mesh-radius lag), so the edit landed in DATA only and the
		# player kept looking at a mesh that never existed in that form —
		# until the async backlog reached the column, if ever before they
		# walked away. Mike's exact symptoms: block 'never disappears, just
		# flips textures', '5 seconds later it changes', 'further out it never
		# changes at all'. _build_or_rebuild closes BOTH states: rebuild if
		# mounted, synchronous MOUNT from current data if not (~3 ms, max a
		# few columns per edit). The stale in-flight task's own assembly is
		# discarded by the stamp guard bumped above. Async re-queue kept only
		# as the seam-priority nudge it always was.
		if wk == Vector2i((cell.x * CHUNKS_SIDE) + (x >> 4), (cell.y * CHUNKS_SIDE) + (z >> 4)):
			print("M6E_EDIT post x=%d y=%d z=%d id=%d post=%d" % [x, y, z, id, get_block_world(x, y, z)])
		_build_or_rebuild(wk)
		_ev(wk, "MOUNTNOW")
	# cross-region seam: block faces poking through a shared plane change
	# visibility in the NEIGHBOR region's edge column.
	var lx := x & 255
	var lz := z & 255
	var nb := Vector2i(9999, 9999)
	var ncx := 0
	var ncz := 0
	if lx == 0:
		nb = Vector2i(cell.x - 1, cell.y); ncx = CHUNKS_SIDE - 1; ncz = lz >> 4
	elif lx == 255:
		nb = Vector2i(cell.x + 1, cell.y); ncx = 0; ncz = lz >> 4
	elif lz == 0:
		nb = Vector2i(cell.x, cell.y - 1); ncx = lx >> 4; ncz = CHUNKS_SIDE - 1
	elif lz == 255:
		nb = Vector2i(cell.x, cell.y + 1); ncx = lx >> 4; ncz = 0
	if regions.has(nb):
		var nwk := Vector2i(nb.x * CHUNKS_SIDE + ncx, nb.y * CHUNKS_SIDE + ncz)
		_col_stamp[nwk] = int(_col_stamp.get(nwk, 0)) + 1  # M5a stamp (see above)
		_build_or_rebuild(nwk)  # M6e-MOUNT-NOW: same guarantee across seams
		_ev(nwk, "MOUNTNOW-NB")


# ---- M13l-G: placed-torch entities (torch = non-block ITEM 116) -----------
# A torch is NOT a voxel cube: it left the block grid entirely (t_897290ff —
# the fake Blocks.Id.TORCH grew the atlas to 256 and broke the leaf alpha
# law; both hacks are gone). What you see + what lights the area is a small
# model (stick + emissive flame) + a warm OmniLight3D, spawned per torch
# CELL (world-level list, persisted in player_save.json). Interactive-only
# (gated on _inventory != null and not scripted_drive) so headless gates/pins
# never spawn entities or lights -> persist/stream/capture masters byte-identical.
func _ensure_torch_root() -> Node3D:
	if _torch_root == null:
		_torch_root = Node3D.new()
		_torch_root.name = "Torches"
		add_child(_torch_root)
	return _torch_root


func _make_torch_entity(pos: Vector3i) -> void:
	if _torch_entities.has(pos):
		return
	var root := _ensure_torch_root()
	var phase := float(pos.x)*.7 + float(pos.z)*1.3 + float(pos.y)*.37
	var node := TorchModel.new(false, phase)
	node.name = "Torch_%d_%d_%d" % [pos.x, pos.y, pos.z]
	node.transform = _torch_pose(pos)
	node.animate(_torch_flicker_t, node.basis)
	root.add_child(node)
	_torch_entities[pos] = node


func _torch_pose(pos: Vector3i) -> Transform3D:
	var center := Vector3(pos) + Vector3(.5, 0, .5)
	if not Blocks.is_solid(get_block_world(pos.x, pos.y - 1, pos.z)):
		var n := _torch_wall_normal(pos)
		if n != Vector3i.ZERO:
			return Transform3D(Basis.from_euler(_torch_wall_rot(n)), center + Vector3(n) * .5 + Vector3.UP * .12)
	return Transform3D(Basis.IDENTITY, center)


func _torch_wall_normal(pos: Vector3i) -> Vector3i:
	for n in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		if Blocks.is_solid(get_block_world(pos.x + n.x, pos.y, pos.z + n.z)):
			return n
	return Vector3i.ZERO


func _torch_wall_rot(n: Vector3i) -> Vector3:
	# lean the torch ~45 deg out from the wall (n points into the solid side).
	var a := 0.785
	if n.x == 1:
		return Vector3(0, 0, a)
	if n.x == -1:
		return Vector3(0, 0, -a)
	if n.z == 1:
		return Vector3(-a, 0, 0)
	if n.z == -1:
		return Vector3(a, 0, 0)
	return Vector3.ZERO


func _remove_torch_entity(pos: Vector3i) -> void:
	var n = _torch_entities.get(pos)
	if n != null:
		n.free()
	_torch_entities.erase(pos)


func _spawn_torches_in_region(cell: Vector2i, rdata: Dictionary) -> void:
	# M13l-G: torches are world-level entities (item 116), never region bytes.
	# LEGACY MIGRATION first: pre-migration saves stored placed torches as
	# voxel byte 15 (the old fake block). Convert them to AIR + world cells
	# HERE, before any column of this region meshes. Worldgen never emits 15
	# => the scan is a no-op for every fresh/pinned world (masters untouched).
	# M13l-F (t_0bc69b33) VERSION GATE: byte 15 is a REAL block now (PLANKS,
	# id 15), so only v1 region files (torch-era) may be migrated -- v2+ files
	# and fresh worldgen regions (no version key -> current) keep byte 15 as a
	# plank voxel, else freshly placed planks would vanish into torches on
	# reload. RegionIO stamps the version on load; saves write v2.
	var moved := 0
	if int(rdata.get("version", RegionIO.VERSION)) < 2:
		moved = _migrate_torch_voxels(cell, rdata)
	if moved > 0:
		_rmeta[cell]["dirty"] = true
		if _inventory != null:
			_inventory.mark_dirty()
		print("WR M13LG_MIGRATE region=%s legacy_torch_voxels=%d" % [str(cell), moved])
	if _inventory == null or scripted_drive:
		return  # entities are interactive-only (pin discipline)
	for pos in _torch_cells:
		if (pos.x >> 8) == cell.x and (pos.z >> 8) == cell.y:
			_make_torch_entity(pos)


func _remove_torches_in_region(cell: Vector2i) -> void:
	if _torch_entities.is_empty():
		return
	var doomed: Array = []
	for pos in _torch_entities:
		if (pos.x >> 8) == cell.x and (pos.z >> 8) == cell.y:
			doomed.append(pos)
	for pos in doomed:
		_remove_torch_entity(pos)


# ---- M13l-G: torch = non-block ITEM (items/torch.json) placed as entity ----
# The torch left the block grid (Blocks.Id.TORCH is gone; t_897290ff restores
# the blessed 240-wide atlas). Placing the item records the cell in
# _torch_cells — the WORLD-level truth, persisted in player_save.json as
# "torches": [[x,y,z],...] next to pos/rot/time/day — and spawns the entity.
# Breaking it despawns + drops the item. Region bytes never change, so the
# persist/stream/ghost/save masters stay byte-identical with torches afloat.
const TORCH_BREAK_TIME := 0.3   # was Blocks.BREAK_TIME["torch"] (M13l)
const LEGACY_TORCH_BYTE := 15   # pre-migration region byte (old Blocks.Id.TORCH).
# M13l-F: id 15 is PLANKS now -- this constant is meaningful ONLY for v1
# region files (see the version gate in _spawn_torches_in_region).


func _torch_supported(t: Vector3i) -> bool:
	# MC-style support: solid below OR a solid horizontal neighbor (wall
	# torch). y=0 floor-shell law keeps the world floor intact.
	if t.y <= 0 or t.y >= CHUNKS_Y * 16:
		return false
	if Blocks.is_solid(get_block_world(t.x, t.y - 1, t.z)):
		return true
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		if Blocks.is_solid(get_block_world(t.x + d.x, t.y, t.z + d.z)):
			return true
	return false


func _place_torch(t: Vector3i) -> void:
	_torch_cells[t] = true
	if not scripted_drive:
		_make_torch_entity(t)  # walkable: never blocks the player capsule
	if _inventory != null:
		_inventory.mark_dirty()  # autosave flushes the torches list


func _break_torch_cell(pos: Vector3i) -> void:
	if not _torch_cells.erase(pos):
		return  # double-break guard (creative click + release race)
	_remove_torch_entity(pos)
	if _inventory != null:
		_inventory.mark_dirty()
		var tid := Items.find_entity("torch")
		if tid > 0:
			var drop := ItemDrop.new()
			add_child(drop)
			drop.setup(tid, 1, Vector3(float(pos.x) + 0.5, float(pos.y) + 0.55, float(pos.z) + 0.5))
			_drops.append(drop)
			print("M13LG_DROP item=%d at (%d,%d,%d)" % [tid, pos.x, pos.y, pos.z])


func _try_break_torch(pos: Vector3i) -> bool:
	if not _torch_cells.has(pos):
		return false
	_break_torch_cell(pos)
	return true


## Deterministic save list: [[x,y,z],...] sorted x,y,z (JSON order stable).
func _torch_save_list() -> Array:
	var out: Array = []
	for pos in _torch_cells:
		out.append([pos.x, pos.y, pos.z])
	out.sort_custom(func(a, b): return [a[0], a[1], a[2]] < [b[0], b[1], b[2]])
	return out


## Legacy byte-15 -> world cell + AIR. Returns count moved. Pure data op.
## M13l-F: the CALLER version-gates this (v1 region files only) -- byte 15 is
## PLANKS in v2+, and a fresh worldgen region never contains 15 anyway.
func _migrate_torch_voxels(cell: Vector2i, rdata: Dictionary) -> int:
	var blocks: PackedByteArray = rdata.get("blocks", PackedByteArray())
	var hm: PackedByteArray = rdata.get("heightmap", PackedByteArray())
	if blocks.is_empty():
		return 0
	var n := 0
	var i := blocks.find(LEGACY_TORCH_BYTE)
	while i >= 0:
		var y := i & 255
		var lx := (i >> 8) & 255
		var lz := (i >> 16) & 255
		blocks[i] = Blocks.Id.AIR
		if not hm.is_empty():
			# keep the column heightmap honest after clearing the voxel
			var colbase := (lx << 8) + (lz << 16)
			var top := 0
			for yy in range(255, 0, -1):
				if blocks[colbase + yy] != Blocks.Id.AIR:
					top = yy
					break
			hm[lx + lz * 256] = top
		_torch_cells[Vector3i(cell.x * 256 + lx, y, cell.y * 256 + lz)] = true
		n += 1
		i = blocks.find(LEGACY_TORCH_BYTE, i + 1)
	return n


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	sky.sky_material = smat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env = env
	_sky_mat = smat
	# M6 additive (t_ee253a23): graphics/fog + graphics/sky read here. NO
	# settings file => env is the untouched pre-M6 environment (legacy env
	# never enabled fog, so the OFF default keeps capture pixels identical).
	if SettingsStore.file_loaded():
		var s := SettingsStore.current()
		if bool(s.get("graphics/fog", false)):
			env.fog_enabled = true
			_fog_strength = clampf(float(s.get("graphics/fog_density", .004)),.0002,.012)
			env.fog_mode = Environment.FOG_MODE_DEPTH
			env.fog_density = .94
			env.fog_depth_curve = 1.18
			env.fog_sky_affect = .15
		if not bool(s.get("graphics/sky", true)):
			env.sky = _flat_sky()
			_sky_mat = null
		# M12: day/night tunables (defaults keep capture pixels deterministic)
		_day_len = float(s.get("graphics/day_length", 900.0))
		if s.has("graphics/start_time"):
			_time = float(s.get("graphics/start_time", 0.40))
		_cycle_on = bool(s.get("graphics/day_night", true))
	if _sky_mat != null and not scripted_drive and DisplayServer.get_name() != "headless":
		_weather = Weather.new()
		add_child(_weather)
		_weather.setup(_cfg_seed)
	we.environment = env
	add_child(we)
	# --- M12 sun: animated, casts shadows that track it ---
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)
	_sun = sun
	# --- M12 moon: cool dim fill so night is never pitch black (no shadows) ---
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.light_energy = 0.0
	moon.shadow_enabled = false
	add_child(moon)
	_moon = moon
	var graphics := SettingsStore.current()
	var enhanced:bool = graphics.get('graphics/enhanced_lighting',false) == true
	var shafts:bool = graphics.get('graphics/shafts',false) == true
	if enhanced or shafts:
		_lighting571 = load('res://scripts/lighting571.gd')
		_lighting571.setup(self,enhanced,shafts)
	# scripted/headless => freeze the cycle for bit-stable capture pixels
	if scripted_drive or DisplayServer.get_name() == "headless":
		_cycle_on = false
	_apply_daylight()


# ---- interactive controls (M2 gate 3 keyboard bindings, now world-aware) ---

func _cancel_world_input() -> void:
	_drink.cancel()
	_archery.cancel()
	_press_item = -1
	_lmb_held = false
	_rmb_held = false
	_mine_cancel()
	_dismantle.reset()
	_swing.set_held(false)
	_cancel_contact = _swing.is_swinging()
	_build_preview.clear(self)


func _cancel_weapon_input() -> void:
	_drink.cancel()
	# Catch even a swap away and back between two physics steps.
	if _magic.handles(_press_item):
		_cancel_world_input()
	else:
		_archery.cancel()


func _rotate_preview() -> bool:
	if not _living or not _inventory or _inventory.selected_id() not in _living.decor.IDS:
		return false
	var cam := player.get_node("Camera3D") as Camera3D
	var ray := raycast_voxel(cam.global_position, -cam.global_basis.z, REACH, true, true)
	_build_preview.update(self, cam, ray)
	if not _build_preview.rotatable: return false
	_living.decor.turns = (_living.decor.turns + 1) % 4
	_build_preview.update(self, cam, ray)
	return true


# Contextual R must precede LivingWorld's unhandled Eat key, but not GUI input.
func _shortcut_input(event: InputEvent) -> void:
	if scripted_drive or not player or not _living or not _archery.equipped(_inventory): return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == Bindings.key("eat"):
		_archery.nock(self)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if scripted_drive or player == null:
		return
	## No duplicate-delivery guard: the full-stack ledger (DDIN 23:49 +
	## DDFUN stack tracer 00:25) proved parse_input_event delivers ONE
	## copy per input pass — the 22:45 'double toggle' symptom was the
	## smoke's own print label colliding with this handler's print, plus
	## my guard self-eating E via the HUD's _input stamp (11-21 00:41:
	## first run with NO guard = panel opens/closes first try, ledger
	## exact). Engine input cadence on this build is sound.
	if event is InputEventMouseButton and _living and _archery.button(self, event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		# M4: clicks only edit while the mouse is captured — the first
		# click after ESC-release re-arms capture (player.gd) and must not
		# also punch a hole in the world behind the cursor. Intent flag is
		# authoritative (headless dummy server never reports engine CAPTURED).
		# M6e-TRACE: fires on EVERY click, both capture states (MUST stay unconditional)
		print("M6E_CLICK btn=%d captured=%s engine_cap=%s" % [event.button_index, str(player.captured()), str(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)])
		if not player.captured() or player.inventory_open: return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if _living and _living.guarding: return
			if not event.shift_pressed and _rotate_preview():
				get_viewport().set_input_as_handled()
				return
			_press_item = _inventory.active_item() if _inventory else -1
			_lmb_held = true
			_swing.set_held(true)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if _living and _living.guarding: return
			if event.canceled: return
			if _living and _inventory and not _living.gear_action(player.global_position-Vector3.UP*.85,true).is_empty():
				get_viewport().set_input_as_handled()
				return
			_rmb_held = true
		# ---- M10 (solo-run forensics 11-20 22:11): wheel + hotbar keys +
		# creative toggle act on PRESS (Minecraft idiom). They were dead
		# code under the release branch's elif: that chain only evaluates
		# for InputEventMouseButton releases, so key events NEVER reached
		# it. G's old "toggle" was the stray swing below firing on key
		# press; nothing toggled at all. All gated on captured() so
		# typing in an uncaptured menu never reorders the hotbar. E is
		# NOT here — GameHUD owns the panel toggle (it swallows ESC from
		# the player's release-capture chain while the panel is open).
		if _inventory != null:
			# WHEEL lives here because the enclosing branch is MOUSE-press only
			# (run 22:27 proved it twice over: keys never entered this chain, and
			# the keycode elifs threw 'Invalid access to keycode' on every mouse
			# press that wasn't wheel — InputEventMouseButton HAS NO keycode
			# property). Hotbar KEYS + creative toggle got their own
			# InputEventKey branch after the release chain.
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_inventory.cycle_slot(-1)
				_cancel_weapon_input()
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_inventory.cycle_slot(1)
				_cancel_weapon_input()
				get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_LEFT:
			# Swing fires HERE on REAL LMB press only (proven by the same
			# run: keys carry button_index==NONE=0 and previously punched
			# the air on every keypress). Physics-tick edges miss the press
			# frame; the state machine still enforces the cooldown.
			# REAL-ENGINE LAW (solo M10 run 21:41): KEYBOARD presses arrive
			# in this branch too with button_index == MOUSE_BUTTON_LEFT-
			# ADJACENT ZERO (NONE == 0), so an unguarded key fired the swing
			# and (via later elif chains assuming MOUSE events) double-ran
			# toggles: press swings, release toggles. Gate on the button.
			if _living and _living.guarding: return
			if _inventory: _swing.configure(_inventory.active_item())
			_swing.begin_swing()
			if _magic.handles(_press_item):
				get_viewport().set_input_as_handled()
				return
			# M8-HOOK: sfx swing-whoosh
			# If the aimed voxel has a break_time, _m9_tick owns the break
			# (timer+crack+particles). Non-breakable targets (air/bedrock-
			# class) keep the legacy instant path so place/clear flows and
			# every harness click-gate stay intact.
			var m9ray: Dictionary = {}
			var cam9 := player.get_node("Camera3D") as Camera3D
			if cam9 != null:
				m9ray = raycast_voxel(cam9.global_position, -cam9.global_transform.basis.z, REACH, true, true)
			var skip_instant := false
			if not m9ray.is_empty():
				var c9: Vector3i = m9ray["block"]
				# M13l-G: a torch entity is hold-mined (TORCH_BREAK_TIME) like
				# any breakable target, never click-instant on press.
				var bt9 := TORCH_BREAK_TIME if _torch_cells.has(c9) else Blocks.break_time(get_block_world(c9.x, c9.y, c9.z))
				# MIKE DESIGN LAW (M9): y=0 floor shell is UNBREAKABLE, via
				# both the click-instant path and the hold-timer path.
				if bt9 > 0.0 or c9.y == 0:
					skip_instant = true
				elif _living:
					skip_instant = not _dismantle.aim(_living.decor, cam9, m9ray.dist).is_empty()
			if not skip_instant:
				_apply_ray_edit(Blocks.Id.AIR)
			# M10 creative instant-break: NO break here — the press above
			# only armed _lmb_held, and _m9_tick's creative branch breaks on
			# the very NEXT tick (<=16 ms, one edit per press). Breaking on
			# BOTH press and tick double-fired the first solo run (edits=6
			# for one click): press-break is redundant with the tick-break.
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			# M10: place uses the SELECTED inventory item when an inventory
			# exists (interactive path); gates (no inventory) keep the
			# legacy PLACE_BLOCK constant — zero pin disturbance. Consume
			# happens INSIDE _apply_ray_edit (only on a real edit), creative
			# never decrements.
			var pid := PLACE_BLOCK
			if _inventory != null:
				pid = _inventory.selected_id()
				if pid <= 0:
					print("M10_PLACE empty_hand")
					get_viewport().set_input_as_handled()
					return
			_apply_ray_edit(pid)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and not event.pressed:
		# M9-FIX: release edges feed _m9_tick's held flags + clear mining.
		# REAL-ENGINE LAW (proven by mike_repro 11-20): release events carry
		# button_index==0 and report the released button via button_mask
		# (MOUSE_BUTTON_MASK_LEFT = 1). button_index only identifies the
		# button for pressed events — ignoring this left _lmb_held stuck on
		# forever, turning every later aim() into a look-drag.
		if event.button_index == MOUSE_BUTTON_LEFT or (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			if not _swing.is_swinging(): _press_item = -1
			_lmb_held = false
			_mine_cancel()
			_dismantle.reset()
			_swing.set_held(false)
		elif event.button_index == MOUSE_BUTTON_RIGHT or (event.button_mask & MOUSE_BUTTON_MASK_RIGHT):
			_rmb_held = false


	# ---- M10 hotbar keys + creative toggle: REAL KEY BRANCH (press-time,
	# MC idiom; `not echo` kills key-repeat machine-gunning). Gated on
	# captured() so menu typing never reorders the hotbar or flips
	# creative. (11-20 forensic law: InputEventMouseButton HAS NO .keycode
	# and key events NEVER satisfy `event is InputEventMouseButton` —
	# chains for both device families under one mouse if/elif = half dead
	# code, half runtime throw.)
	if (
		event is InputEventKey and event.pressed and not event.echo
		and _inventory != null and player.captured()
	):
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			if event.keycode - KEY_1 != _inventory.selected_index(): _cancel_weapon_input()
			_inventory.select_slot(event.keycode - KEY_1)
			get_viewport().set_input_as_handled()
		elif event.keycode == Bindings.key("rotate") and _rotate_preview():
			get_viewport().set_input_as_handled()
		elif event.keycode == Bindings.key("creative"):
			_cancel_weapon_input()
			_inventory.set_creative(not _inventory.is_creative())
			print("WR M10_CREATIVE now=%s" % str(_inventory.is_creative()))
			if hud != null and hud.has_method("set_creative_state"):
				hud.set_creative_state(_inventory.is_creative(), true)  # M13j: toast + indicator
			_inventory.mark_dirty()
			get_viewport().set_input_as_handled()
		elif event.keycode == Bindings.key("torch"):
			_cancel_weapon_input()
			# M13l-G: the torch is a non-block ITEM now (was Blocks.Id.TORCH).
			# Test-grant one. Already holding one -> T selects an empty slot
			# to hide it (item kept); otherwise add a torch + select it. Toggles
			# the held-torch view so Mike can A/B the warm light against no light.
			var tid := Items.find_entity("torch")
			if _inventory.is_creative():
				_inventory.pick(0 if _inventory.selected_id() == tid else tid)
			elif _inventory.selected_id() == tid:
				var fe := _inventory.first_empty_slot()
				if fe >= 0:
					_inventory.select_slot(fe)
			else:
				if _inventory.count_of(tid) <= 0:
					_inventory.add(tid, 1)
				_inventory.select_item(tid)
			_inventory.mark_dirty()
			print("WR M13L_TORCH held=%d selected=%d" % [_inventory.count_of(tid), _inventory.selected_id()])
			get_viewport().set_input_as_handled()


func _eye_pos() -> Vector3:
	for c in get_children():
		if c is CharacterBody3D:
			return c.global_position + Vector3(0, 0.75, 0)
	return Vector3.ZERO  # no player node


func _build_cell(id: int, block: Vector3i, normal: Vector3i) -> Vector3i:
	if id == Blocks.Id.SAPLING and get_block_world(block.x, block.y, block.z) == Blocks.Id.GRASS_TUFT:
		return block
	return block + normal


# Shared by the preview and the fresh ray on right-click. No inventory or world writes.
func _can_build_cell(id: int, cell: Vector3i) -> bool:
	if cell.y <= 0 or cell.y >= CHUNKS_Y * 16 or _torch_cells.has(cell): return false
	if _living and _living.decor.occupied(cell): return false
	var target := get_block_world(cell.x, cell.y, cell.z)
	if Items.place_entity(id) == "torch":
		return target == Blocks.Id.AIR and _torch_supported(cell)
	if id <= 0 or id >= Blocks.COUNT or _intersects_player(cell): return false
	if id == Blocks.Id.SAPLING:
		return target in [Blocks.Id.AIR, Blocks.Id.GRASS_TUFT] and _soil(cell)
	return target == Blocks.Id.AIR or (target == Blocks.Id.WATER and Blocks.is_solid(id))


func _apply_ray_edit(new_id: int) -> void:
	var cam := player.get_node("Camera3D") as Camera3D
	if cam == null:
		return
	if not streaming:
		set_ray_world(rd)  # legacy single-region sampling (worlds_ref stays empty)
	var hit := raycast_voxel(cam.global_position, -cam.global_transform.basis.z, REACH, true, true, new_id in preload('res://scripts/furnishings.gd').FLOATS)
	hit = _build_preview.aim(self, cam, new_id, hit)
	if hit.is_empty():
		print("M6E_CLICK RAY_MISS dist=%.1f origin=%s" % [REACH, str(cam.global_position)])
		return
	var b: Vector3i = hit["block"]
	print("M6E_CLICK RAY_HIT b=(%d, %d, %d) n=(%d, %d, %d) d=%.2f eye=%s" % [b.x, b.y, b.z, hit.get("normal", Vector3i.ZERO).x, hit.get("normal", Vector3i.ZERO).y, hit.get("normal", Vector3i.ZERO).z, float(hit.get("dist", 0.0)), str(_eye_pos())])
	if new_id == Blocks.Id.AIR:
		# M13l-G: breaking at a torch-entity cell despawns the entity (the
		# voxel there is AIR — edit_block would be a no-op write).
		if _try_break_torch(b):
			print("WR M13LG_BREAK torch=(%d,%d,%d)" % [b.x, b.y, b.z])
			return
		if _living and _living.decor.supports(b): return
		edit_block(b.x, b.y, b.z, Blocks.Id.AIR)
	else:
		var n: Vector3i = hit["normal"]
		if _inventory and _build_preview.actor_in_front(self, cam, hit.dist): return
		var t := _build_cell(new_id, b, n)
		if _living and new_id in _living.decor.IDS:
			if _living.decor.place(new_id,t,hit.get("roof_look", -cam.global_basis.z),player.global_position-Vector3.UP*.85,n):
				preload("res://scripts/play_audio.gd").emit(self, "mining.placement")
				_living.save()
			else: _living.say("Choose a clear, supported space")
			return
		if not _can_build_cell(new_id, t): return
		if Items.place_entity(new_id) == "torch":
			if _inventory != null and not _inventory.consume_place(new_id):
				print("M10_PLACE denied id=%d (no item)" % new_id)
				return
			_place_torch(t)
			preload("res://scripts/play_audio.gd").emit(self, "mining.placement")
			print("M13LG_PLACE ok torch=(%d,%d,%d) item=%d left=%d" % [
				t.x, t.y, t.z, new_id, _inventory.count_of(new_id) if _inventory != null else -1])
			return
		var target := get_block_world(t.x, t.y, t.z)
		var prior_flow: int = _flow.levels.get(t, -1)
		edit_block(t.x, t.y, t.z, new_id)
		if get_block_world(t.x, t.y, t.z) != new_id: return
		# M10: consume AFTER the edit lands (blocked paths never consume).
		# Creative consume_place = always-true, no decrement (pinned rule).
		if _inventory != null:
			if _inventory.consume_place(new_id):
				print("M10_PLACE ok id=%d left=%d" % [new_id, _inventory.count_of(new_id)])
				_inventory.mark_dirty()
			else:
				# Defensive: pre-gate above makes this unreachable (pid came
				# from selected slot). Undo the place so the world and the
				# items never disagree — and note the ghost-drop caveat.
				edit_block(t.x, t.y, t.z, target)
				if prior_flow >= 0:
					_flow.levels[t] = prior_flow
				print("M10_PLACE denied id=%d (consume race)" % new_id)
				return
		if get_block_world(t.x, t.y, t.z) == new_id:
			preload("res://scripts/play_audio.gd").emit(self, "mining.placement")


## Don't place a block inside the player capsule (r 0.3, h 1.7, eyes +0.75).
func _intersects_player(cell: Vector3i) -> bool:
	if player == null:
		return false
	var p := player.global_position
	if absf(cell.x + 0.5 - p.x) > 0.8 or absf(cell.z + 0.5 - p.z) > 0.8:
		return false
	return float(cell.y) < p.y + 0.85 and float(cell.y + 1) > p.y - 0.85


# ---- stats / persistence API (M3b handoff for M4: use these, don't fork) --

func stream_stats() -> Dictionary:
	var dirty := 0
	for cell in _rmeta:
		if _rmeta[cell]["dirty"]:
			dirty += 1
	return {
		"seed": _cfg_seed, "regions": regions.size(),
		"gen": _gen_n, "disk": _disk_n, "cols": _cols.size(),
		"pending_gen": _gen_q.size() + _gen_inflight.size(),
		"pending_cols": _col_q.size() + _col_inflight.size() + _col_ready.size(),
		"gen_inflight": _gen_inflight.size(),
		"col_inflight": _col_inflight.size(),
		"boot_done": boot_fill_done, "progress": stream_progress(),
		"anchor": _anchor, "ready": _col_ready.size(),
		"flushes": _flush_n, "dirty": dirty,
		"worst_frame_ms": _worst_frame, "worst_task_ms": _worst_task,
		"worst_gen_ms": _worst_gen, "total_work_ms": _work_us_total / 1000.0,
	}





## M5a overlay progress 0..1: fraction of discovered streaming work done

## (one pending region counts as 256 column-equivalents). Monotone between

## anchor moves — done only grows, pending only shrinks. Good enough for a %.

func stream_progress() -> float:

	var w := _col_q.size() + _col_inflight.size() + _col_ready.size() \
		+ 256 * (_gen_q.size() + _gen_inflight.size())
	var d := _cols.size()
	if w + d <= 0:
		return 1.0
	return float(d) / float(w + d)





## M5a perf gate helper: write EVERY loaded region (dirty or not) through

## the RegionIO path — run1 seeds run2's disk boot path. ~82 ms/region;

## call it OUTSIDE any timed section.

func flush_all_loaded() -> int:

	var n := 0
	for cell in regions:
		if _flush_cell(cell):
			n += 1
	return n


## True once every queued task near the player is done (tests/capture wait
## on this; distance-limited so far-column streaming never blocks it).
func streaming_settled(max_blocks := 64.0) -> bool:

	if not _gen_q.is_empty() or not _gen_inflight.is_empty():
		return false
	var r2 := max_blocks * max_blocks
	for e in _col_ready:
		if _col_d2(e["wk"]) <= r2:
			return false
	for e2 in _col_inflight:
		if _col_d2(e2["wk"]) <= r2:
			return false
	for t in _col_q:
		if _col_d2(t["k"]) <= r2:
			return false
	return true


func region_source(rx: int, rz: int) -> String:
	var m: Dictionary = _rmeta.get(Vector2i(rx, rz), {})
	return str(m.get("src", "")) if not m.is_empty() else ""


func region_file_path(rx: int, rz: int) -> String:
	return RegionIO.region_path(_save_base, _cfg_seed, rx, rz)


## M4 quit-to-save: flush every dirty region through the M3b streaming
## persistence path (RegionIO -> seed-scoped dirs), then exit. Window X /
## Alt+F4 route through NOTIFICATION_WM_CLOSE_REQUEST (Godot broadcasts it
## to every node before the tree starts dying), so the shipped game saves
## on every normal quit. NOTIFICATION_PREDELETE stays as the last-resort
## backstop for get_tree().quit() paths (headless gates, script quits).
func save_and_quit() -> int:
	# PREDELETE only backs up dirty regions, never the player transform.
	if _inventory != null:
		_save_player()
	var n := flush_dirty()
	get_tree().quit()
	return n


# ---- M6 settings + menu-return (task t_ee253a23) ---------------------------

var menu_return_pending := false  # set by Save & Return to Title


## Reuse the pause overlay, leaving the current world in the tree.
func pause_game() -> void:
	if get_tree().paused or menu_return_pending or not is_instance_valid(player) or player.inventory_open: return
	_cancel_world_input()
	if _living: _living.guarding = false
	player.release_capture()
	var layer := get_node_or_null("PauseLayer") as CanvasLayer
	if not layer:
		layer = CanvasLayer.new()
		layer.name = "PauseLayer"
		layer.layer = 100 # above mobile controls, below the controller cursor
		add_child(layer)
		var pause = preload("res://scripts/pause_menu.gd").new()
		pause.name = "PauseMenu"
		layer.add_child(pause)
	layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	get_tree().paused = true
	layer.get_node("PauseMenu").begin(self)
	var controls := get_node_or_null("TouchControls")
	if controls: controls._sync_modal()


## M6: the quit-to-save promise keeps its proven flush_dirty() path; instead
## of quitting it flush-saves (same seed-scoped RegionIO dirs) and returns
## to the main menu. The scene switch frees this instance; the PREDELETE
## backstop then finds zero dirty regions (flushed here) and joins in-flight
## pool tasks per the M5a drain protocol - no double write, no dangling task.
func return_to_menu() -> void:
	if menu_return_pending:
		return
	menu_return_pending = true


func _do_menu_return() -> bool:
	menu_return_pending = false
	if _inventory != null:
		if not _save_player():
			_inventory.mark_dirty()
			return false
		# LivingWorld.save() calls back into dirty inventory during the flush.
		_inventory.take_dirty()
	var n := flush_dirty()
	var st := stream_stats()
	if int(st["dirty"]) > 0 or (is_instance_valid(_living) and _living.mana_dirty):
		return false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	print("MENU_RETURN_FLUSH flushes=%d seed=%d dirty_left=%d regions=%d" % [
		n, _cfg_seed, int(st["dirty"]), regions.size()])
	get_tree().call_deferred("change_scene_to_file", MENU_SCENE)
	return true


## user://settings.cfg consumer - strictly ADDITIVE. When the file is absent
## (every pinned legacy run) the block below is skipped entirely, so M5a
## capture pins / TEXTURE_OK stay byte-identical. mesh_radius_blocks and the
## other exports WIN over settings when explicitly set (WorldConfig convention).
## Called from _ready BEFORE the first stream tick, so view distance lands
## before any column is queued.
func _apply_m6_settings() -> void:
	# M13b: cave-darkness knob -> light-curve floor. current() merges DEFAULTS,
	# so this applies the shipped default (0.85 -> floor 0.045) even with no
	# settings file, and a user value when present. Runs at line 319, BEFORE any
	# region meshes, so the mesher's curve LUT bakes the right floor.
	var cd := float(SettingsStore.current().get("graphics/cave_darkness", 0.85))
	Lighting.cave_floor = 0.30 * (1.0 - clampf(cd, 0.0, 1.0))
	_sync_gfx_materials()  # only acts if shared mats exist AND disagree with settings
	if not SettingsStore.file_loaded():
		if streaming and not scripted_drive and mesh_radius_blocks == 0.0:
			mesh_radius_blocks = float(SettingsStore.current()["player/view_distance_blocks"])
		return
	var s := SettingsStore.current()
	var vd := float(s.get("player/view_distance_blocks", 0.0))
	if vd > 0.0 and mesh_radius_blocks == 0.0:
		mesh_radius_blocks = vd
		_dbg("M6 view_distance_blocks=%.0f applied from settings.cfg" % vd)
	SettingsStore.apply_window_mode_from_settings()


## graphics/textures master flag for both shared materials (default ON =
## the TEXTURE_OK 18f73ade legacy pin state on a no-file boot).
static func _gfx_textures_on() -> bool:
	return bool(SettingsStore.current().get("graphics/textures", true))


## In-process re-entry (menu -> settings change -> Start again) re-swaps the
## already-built shared materials; geometry/collision hashes never change.
static func _sync_gfx_materials() -> void:
	var want: Texture2D = null
	if _gfx_textures_on():
		want = TexturesAtlas.texture()
	# Opaque vertices use the PBR layout, never the HUD/foliage strip.
	if _opa != null and _opa.albedo_texture != (TexturesPBR.albedo_tex() if want else null):
		_opa = null
		_mat_opaque()
	if _wat != null:
		_wat.set_shader_parameter("ripples", want != null)
	if _lf != null:
		_lf.albedo_texture = TexturesPBR.cutout_tex() if want else null
	if _plt != null:
		_plt.set_shader_parameter("textured", _gfx_textures_on())


## graphics/sky=false fallback: 1x32 two-color vertical gradient panorama -
## no noise, no sun disc, deterministic by construction (house rule).
static func _flat_sky() -> Sky:
	var img := Image.create(1, 32, false, Image.FORMAT_RGB8)
	var top := Color(0.28, 0.46, 0.78)
	var hor := Color(0.72, 0.82, 0.90)
	for y in 32:
		img.set_pixel(0, y, top.lerp(hor, float(y) / 31.0))
	var sk := Sky.new()
	var pm := PanoramaSkyMaterial.new()
	pm.panorama = ImageTexture.create_from_image(img)
	sk.sky_material = pm
	return sk


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_world_input()

	if not streaming:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		# LivingWorld.save() can also write the player via dirty inventory.
		# Until the seed and spawn are ready, only flush region edits.
		if not _inv_loaded or player_held_by_stream or not is_instance_valid(player) or not is_instance_valid(_inventory):
			_flush_dirty_regions()
			return
		_save_player()  # Movement alone doesn't dirty inventory.
		flush_dirty()
	elif what == NOTIFICATION_PREDELETE:
		_dbg("NOTIF_PRE t=%d gen=%d col=%d" % [_st_n, _gen_inflight.size(), _col_inflight.size()])
		_flush_dirty_regions()  # no player or living writes during teardown
		_dbg("NOTIF_FLUSHED t=%d" % _st_n)
		_join_inflight()
		_dbg("NOTIF_JOINED t=%d" % _st_n)  # M5a: bound Callables keep this instance alive for
		# worker method resolution during teardown; wait every dispatched task
		# out before anything can dangle (worst case one ~180 ms gen tail —
		# quits already take longer)





## wait out every dispatched task EXACTLY once (WorkerThreadPool contract).

## Results are simply dropped: the tree is dying.

func _join_inflight(deadline_ms: int = 4000) -> void:
	# M5a: bounded by design — an unbounded wait bit the windowed quit path
	# (teardown-era tasks stranded the wait and hung the process 100+ s).
	# Completed ids get their contractual single wait; leftovers are dropped
	# (their results go unused anyway; pool finalize at exit won't strand).
	var dl := Time.get_ticks_msec() + deadline_ms
	while Time.get_ticks_msec() < dl and (not _gen_inflight.is_empty() or not _col_inflight.is_empty()):
		var gi: Array = []
		for cell in _gen_inflight:
			if WorkerThreadPool.is_task_completed(int(_gen_inflight[cell]["id"])):
				gi.append(cell)
		for cell in gi:
			WorkerThreadPool.wait_for_task_completion(int(_gen_inflight[cell]["id"]))
			_gen_inflight.erase(cell)
		var ci: Array = []
		for k in _col_inflight.size():
			if WorkerThreadPool.is_task_completed(int(_col_inflight[k]["id"])):
				ci.append(k)
		ci.reverse()
		for k in ci:
			WorkerThreadPool.wait_for_task_completion(int(_col_inflight[k]["id"]))
			_col_inflight.remove_at(k)
		OS.delay_msec(5)
	_gen_inflight.clear()
	_col_inflight.clear()
	

## ---- M9 (t_b6f138cb): gate surface (headless arm_test.gd reads these) ----
##
## These read-only accessors let the headless gate assert the M9 state
## machine, break_time table, crack-stage curve, and per-block particle
## counts WITHOUT spawning a camera/particles (they are pure reads of
## ArmSwing + Blocks, so they work even when show_hud is false).

## Current swing state machine snapshot (ArmSwing).
func m9_swing_state() -> Dictionary:
	return _swing.snapshot()

## Current hold-to-mine snapshot (host clock + stage + target block).
func m9_mine_state() -> Dictionary:
	return {
		"t": _mine_t,
		"stage": _crack_stage,
		"cell": _mine_cell,
		"block_id": _mine_block_id,
	}

## Per-block break-chip particle counts, straight from the table
## (Blocks.particle_count). The gate asserts these exact values.
func m9_break_counts() -> Dictionary:
	return {
		"grass": Blocks.particle_count(Blocks.Id.GRASS),
		"dirt": Blocks.particle_count(Blocks.Id.DIRT),
		"stone": Blocks.particle_count(Blocks.Id.STONE),
		"sand": Blocks.particle_count(Blocks.Id.SAND),
		"log": Blocks.particle_count(Blocks.Id.LOG),
		"leaf": Blocks.particle_count(Blocks.Id.LEAF),
		"water": Blocks.particle_count(Blocks.Id.WATER),
	}

## Break_time table, straight from Blocks (the single M10 multiplier hook).
func m9_break_times() -> Dictionary:
	return {
		"grass": Blocks.break_time(Blocks.Id.GRASS),
		"dirt": Blocks.break_time(Blocks.Id.DIRT),
		"stone": Blocks.break_time(Blocks.Id.STONE),
		"sand": Blocks.break_time(Blocks.Id.SAND),
		"log": Blocks.break_time(Blocks.Id.LOG),
		"leaf": Blocks.break_time(Blocks.Id.LEAF),
		"water": Blocks.break_time(Blocks.Id.WATER),
	}


## M11b: typed slicing for per-id plant surfaces (merged buckets are
## contiguous per id — mesher emits 8 verts + 12 in-bucket indices per plant,
## sorted id order — so a slice + index rebalance is exact). _slice is
## deliberately UNTYPED: it rides the packed array's own .slice() (Packed*
## arrays all have it, exact order), and GDScript's static checker rejects a
## PackedVector3Array promise handed to PackedColorArray/PackedVector2Array
## slots in _arrays() — the deep-parse wall bit attempt 1 at 09:50.
static func _slice(arr, from: int, n: int):
	return arr.slice(from, from + n)


static func _slicei(ix: PackedInt32Array, from: int, n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(n)
	for k in n:
		var iv: int = ix[k]
		out[k] = iv - from if iv >= from else iv
	return out  # (M11b multi-run commit inlines its own rebase; kept for probes)
