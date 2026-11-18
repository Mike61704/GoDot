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


func _process(delta: float) -> void:
	_frames += 1
	if delta > 0.0:
		var inst := 1.0 / delta
		_fps = inst if _fps <= 0.0 else _fps * 0.9 + inst * 0.1
	_update_highlight()
	if _debug_on and _label != null and _frames % DEBUG_UPDATE_EVERY == 0:
		_label.text = _debug_text()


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
