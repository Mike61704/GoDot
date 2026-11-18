class_name GameHUD
extends CanvasLayer
## M4 playable HUD (task t_9d2d568c): crosshair + F3 debug readout + a
## translucent highlight box on the block the 5-block reach ray currently
## aims at (LMB break / RMB place target). Built entirely in code — no
## .tscn, no uid churn, and WorldRoot only spawns it when show_hud = true
## (every pinned gate driver leaves that false => zero pixel drift on the
## M2/M3 capture + movie pins).
##
## Headless contract (tests/play_test.gd asserts these): hud_state() ->
## Dictionary with fps>0 once _process has ticked, crosshair/mouse flags,
## player pos, region coords, loaded-region count and the streamer's
## worst-frame stat. F3 (real key event pushed through the input pipeline)
## toggles the debug panel.

const CROSS_HALF := 12        # crosshair arm half-length, px
const CROSS_THICK := 1
const DEBUG_UPDATE_EVERY := 6 # frames between debug text refreshes

var world: WorldRoot = null
var player = null             # CharacterBody3D with view_yaw/pitch (player.gd)
var _label: Label = null
var _debug_on := false
var _fps := 0.0
var _frames := 0
var _highlight: MeshInstance3D = null
var _target := Vector3i(-9999, -9999, -9999)
# M5a two-phase boot overlay (built in code; capture frames never see
# it: every capture battery runs its world fully drained, and the panel
# hides the tick boot_fill_done latches — see _update_loading).
var _load_panel: ColorRect = null
var _load_label: Label = null
var _loading := false
var _load_pct := 0

## Call BEFORE add_child (WorldRoot._ready pattern, like player.external_drive).
func setup(w: WorldRoot, p) -> void:
	world = w
	player = p


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.name = "Root2D"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	# crosshair: two 1-px bars dead center (screen center == camera ray,
	# which is exactly what the highlight/edit raycast uses).
	for spec in [[CROSS_HALF, CROSS_THICK], [CROSS_THICK, CROSS_HALF]]:
		var bar := ColorRect.new()
		bar.color = Color(1, 1, 1, 0.85)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_left = 0.5
		bar.anchor_right = 0.5
		bar.anchor_top = 0.5
		bar.anchor_bottom = 0.5
		var hw := float(spec[0])
		var hh := float(spec[1])
		bar.offset_left = -hw
		bar.offset_top = -hh
		bar.offset_right = hw
		bar.offset_bottom = hh
		root.add_child(bar)
	_label = Label.new()
	_label.name = "DebugLabel"
	_label.position = Vector2(14, 12)
	_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.85, 0.95))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.visible = false
	root.add_child(_label)
	# M5a: dim veil + centred progress label while the boot ring streams.
	_load_panel = ColorRect.new()
	_load_panel.name = "BootVeil"
	_load_panel.color = Color(0.06, 0.07, 0.10, 0.62)
	_load_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_panel.visible = false
	root.add_child(_load_panel)
	_load_label = Label.new()
	_load_label.name = "BootProgress"
	_load_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_load_label.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0, 0.95))
	_load_label.add_theme_font_size_override("font_size", 26)
	_load_label.text = "Generating world... 0%"
	_load_panel.add_child(_load_label)
	# reach highlight: slightly oversized box over the aimed cell. Depth-test
	# on, unshaded alpha — cheap and it disappears correctly behind terrain.
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.014, 1.014, 1.014)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.16)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	_highlight = MeshInstance3D.new()
	_highlight.name = "ReachHighlight"
	_highlight.mesh = mesh
	_highlight.visible = false
	if world != null:
		world.add_child(_highlight)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F3:
		toggle_debug()
		get_viewport().set_input_as_handled()


func toggle_debug() -> void:
	set_debug(not _debug_on)


func set_debug(on: bool) -> void:
	_debug_on = on
	if _label != null:
		_label.visible = on
		if on:
			_label.text = _debug_text()  # instant: F3 gate needs text NOW


# M5a: veil flag must track the hold at PHYSICS rate — during boot the
# render loop is starved to ~1 frame, so a _process-only sample can miss
# the entire hold window (perf_test veil audit bit exactly that way).
func _physics_process(_delta: float) -> void:
	_update_loading()


func _process(delta: float) -> void:
	_frames += 1
	if delta > 0.0:
		var inst := 1.0 / delta
		_fps = inst if _fps <= 0.0 else _fps * 0.9 + inst * 0.1
	_update_highlight()
	_update_loading()
	if _debug_on and _label != null and _frames % DEBUG_UPDATE_EVERY == 0:
		_label.text = _debug_text()


## M5a: the veil marks the M4 boot-hold window ONLY — the span in which the
## player is frozen waiting for real collision under the spawn point. It
## hides on hold release (= the first playable frame), and it can never
## appear in a pinned capture pixel: every capture battery drives scripted,
## and the hold is armed on the interactive branch only, so the veil simply
## never becomes visible there. The full-ring drain (boot_fill_done) keeps
## running underneath at streaming pace — it is stats, no longer a UX gate.
func _update_loading() -> void:
	if _load_panel == null or world == null:
		return
	_loading = bool(world.player_held_by_stream)
	if _loading:
		# honest percent against the hold horizon (mounts needed to stand
		# the player up ~ a few dozen cols; the veil's whole life is that
		# window). 100 is reserved for the release instant -> panel gone.
		var mounted := mini(int(world._cols.size()), 96)
		_load_pct = int(round(100.0 * float(mounted) / 96.0))
		if _load_pct > 95:
			_load_pct = 95
		_load_label.text = "Generating world... %d%%" % _load_pct
	else:
		_load_pct = 100
	_load_panel.visible = _loading


## Center-screen ray against the streamed voxel data (world_root's DDA,
## data-space: no physics-sync dependency). Only meaningful on the
## interactive streamed build; null world/player => stay hidden.
func _update_highlight() -> void:
	if _highlight == null or world == null or player == null:
		return
	if not world.streaming:
		_highlight.visible = false
		return
	var cam := player.get_node_or_null("Camera3D") as Camera3D
	if cam == null:
		_highlight.visible = false
		return
	var hit: Dictionary = WorldRoot.raycast_voxel(
		cam.global_position, -cam.global_transform.basis.z, WorldRoot.REACH)
	if hit.is_empty():
		_target = Vector3i(-9999, -9999, -9999)
		_highlight.visible = false
		return
	_target = hit["block"]
	_highlight.visible = true
	_highlight.position = Vector3(float(_target.x) + 0.5, float(_target.y) + 0.5,
		float(_target.z) + 0.5)


func _debug_text() -> String:
	var st := world.stream_stats()
	var p = player.global_position if player != null else Vector3.ZERO
	var anc: Vector2i = st.get("anchor", Vector2i.ZERO)
	return "GoDot  fps %.0f\npos %.1f %.1f %.1f\nregion %d,%d   seed %d\nregions %d (gen %d disk %d) cols %d\ndirty %d  flushes %d\nworst frame %.1f ms\naim %s" % [
		_fps, p.x, p.y, p.z, anc.x, anc.y, st["seed"], st["regions"],
		st["gen"], st["disk"], st["cols"], st["dirty"], st["flushes"],
		st["worst_frame_ms"], Blocks.NAMES[WorldGen.block_at(
			world.regions.get(Vector2i(_target.x >> 8, _target.z >> 8), {}),
			_target.x & 255, _target.y, _target.z & 255)]
		if _target.x > -9000 and world.regions.has(Vector2i(_target.x >> 8, _target.z >> 8))
		else "-",
	]


## Machine-readable HUD snapshot (M4 gate). Plain scalars/arrays only.
func hud_state() -> Dictionary:
	var st := world.stream_stats() if world != null else {}
	var p = player.global_position if player != null else Vector3.ZERO
	var anc: Vector2i = st.get("anchor", Vector2i.ZERO)
	return {
		"crosshair": _highlight != null,
		"debug": _debug_on,
		"loading": _loading,          # M5a: overlay-visible flag (assertable)
		"load_pct": _load_pct,        # M5a: last rendered progress percent
		"fps": _fps,
		"frames": _frames,
		"pos": [p.x, p.y, p.z],
		"seed": st.get("seed", 0),
		"region": [anc.x, anc.y],
		"regions_loaded": st.get("regions", 0),
		"cols": st.get("cols", 0),
		"dirty": st.get("dirty", 0),
		"worst_frame_ms": st.get("worst_frame_ms", 0.0),
		"mouse_captured": player != null and bool(player.captured()),
		"block_target": [_target.x, _target.y, _target.z],
		# M4: full rendered debug panel text (what the Label shows) so
		# headless gates can assert content, not just the on/off flag.
		"debug_text": _debug_text() if (_debug_on and world != null and player != null) else "",
	}
