class_name SettingsStore
extends RefCounted
## M6 settings persistence (task t_ee253a23). ONE ConfigFile at
## user://settings.cfg, addressed in code as a FLAT dict with
## "section/key" string keys. NOT an autoload — the same static-var
## pattern WorldConfig uses, so project.godot stays at one changed line
## (main_scene) and parallel branches cannot collide in [autoload].
##
## THE NO-FILE CONTRACT (M5a capture-pin discipline, load-bearing):
## load_cfg() returns {} when the file is absent or unreadable, every
## consumer keeps engine/legacy defaults, and file_loaded() stays false
## so world_root/player skip their whole settings block. That is what
## keeps terrain_capture 645ab564 / stream 3993b8f9 / TEXTURE 18f73ade
## byte-identical on trees that never created the file. Pin sweeps MUST
## run with NO user://settings.cfg present (menu_test.gd round-trips
## through its own test path and never creates the canonical one).
##
## M7+ API CONTRACT (mirrored in docs/M6_HANDOFF.md — key names are
## stable; M7 loading screen and M8 volume sliders extend THIS table):
##   player/mouse_sensitivity   float  default 0.0025  (player.gd)
##   player/fov                 float  default 75.0    (Camera3D fov)
##   player/view_distance_blocks float 0 = unlimited    (WorldRoot mesh_radius)
##   window/fullscreen          bool   default false   (DisplayServer)
##   graphics/textures          bool   default true    (false = flat palette:
##                                    material albedo_texture swapped out;
##                                    mesh arrays + all geometry hashes UNTOUCHED)
##   graphics/fog               bool   default false   (legacy env never had
##                                    fog => default OFF is the byte-identity)
##   graphics/fog_density       float  default 0.004   (only read when fog on)
##   graphics/sky               bool   default true    (false = flat vertical
##                                    gradient panorama fallback)
## PRESETS Fast|Balanced|Pretty apply the graphics/view cluster only
## (window + player keys untouched). Presets are WRITE-ME-ONCE UI sugar:
## the merged dict lands in the file like any other change.

const DEFAULT_PATH := "user://settings.cfg"

const RENDER_PERCENTAGES := [0, 60, 70, 85, 100]
const TOUCH_CHOICES := {
	"touch/size": [80, 100, 120],
	"touch/opacity": [40, 65, 90],
	"touch/sensitivity": [50, 100, 150, 200],
	"touch/left_handed": [false, true],
	"touch/invert_y": [false, true],
	"touch/auto_jump": [false, true],
}
const MOBILE_DEFAULTS := {"player/view_distance_blocks": 128.0}

const HUD_SIZES := [0,75,100,125,150,175,200]
const HUD_PARTS := {"hud/compass":"Compass & clock", "hud/stats":"Player stats", "hud/minimap":"Minimap", "hud/hotbar":"Hotbar"}
const DIFFICULTIES := ["Peaceful", "Easy", "Medium", "Hard", "Legendary"]
const DEFAULTS := {
	"gameplay/difficulty": 2,
	"hud/compass":0, "hud/stats":0, "hud/minimap":0, "hud/hotbar":0,
	"touch/size": 100, "touch/opacity": 65, "touch/sensitivity": 100,
	"touch/left_handed": false, "touch/invert_y": false, "touch/auto_jump": false,
	"audio/Master": 100.0, "audio/Music": 80.0, "audio/Effects": 90.0,
	"audio/Dialogue": 100.0, "audio/Ambience": 85.0, "audio/mute": false,
	"player/mouse_sensitivity": 0.0025,
	"player/fov": 75.0,
	"player/view_distance_blocks": 192.0,
	"window/fullscreen": false,
	"graphics/textures": true,
	"graphics/driver": "auto",
	"graphics/shaft_strength": 2,
	"graphics/render_percent": 0,
	"graphics/fog": false,
	"graphics/enhanced_lighting": false,
	"graphics/shafts": false,
	"graphics/ray_reflections": false,
	"graphics/fog_density": 0.004,
	"graphics/sky": true,
	"graphics/day_length": 900.0,
	"graphics/cave_darkness": 0.85,
}

const PRESETS := {
	"Fast": {
		"graphics/ray_reflections": false,
		"graphics/enhanced_lighting": false,
		"graphics/shafts": false,
		"graphics/textures": false,
		"graphics/sky": false,
		"player/view_distance_blocks": 192.0,
	},
	"Balanced": {
		"graphics/ray_reflections": false,
		"graphics/enhanced_lighting": false,
		"graphics/shafts": false,
		"graphics/textures": true,
		"graphics/sky": true,
		"player/view_distance_blocks": 192.0,
	},
	"Pretty": {
		"graphics/ray_reflections": true,
		"graphics/enhanced_lighting": true,
		"graphics/shafts": true,
		"graphics/textures": true,
		"graphics/sky": true,
		"graphics/fog": true,
		"player/view_distance_blocks": 384.0,
	},
}

static var _cache: Dictionary = {}
static var _loaded := false
static var _file_existed := false


static func touch_enabled() -> bool:
	return OS.has_feature("android") or "--touch" in OS.get_cmdline_user_args()


## Merged defaults+file view (cached per process; save paths refresh it).
static func current() -> Dictionary:
	if not _loaded:
		_loaded = true
		_file_existed = FileAccess.file_exists(DEFAULT_PATH)
		_cache = DEFAULTS.duplicate(true)
		if touch_enabled():
			_cache.merge(MOBILE_DEFAULTS, true)
		_cache.merge(load_cfg(DEFAULT_PATH), true)
		Bindings.reconcile(_cache)
	return _cache


## True when the canonical settings.cfg existed for this process.
## Every additive consumer gates on this so a NO-FILE boot executes
## exactly the pre-M6 lines (byte-identical pin contract).
static func file_loaded() -> bool:
	current()
	return _file_existed


## Raw file contents as a flat "sec/key" dict; {} when absent/corrupt.
static func load_cfg(path: String = DEFAULT_PATH) -> Dictionary:
	var d := {}
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return d
	for sec in cf.get_sections():
		for key in cf.get_section_keys(sec):
			d["%s/%s" % [sec, key]] = cf.get_value(sec, key)
	var choices := {"graphics/driver":["auto","vulkan","d3d12","gl_compatibility"],
		"graphics/shaft_strength":[1,2,3], "graphics/render_percent": RENDER_PERCENTAGES}
	choices["gameplay/difficulty"] = range(DIFFICULTIES.size())
	choices.merge(TOUCH_CHOICES)
	for key in HUD_PARTS: choices[key] = HUD_SIZES
	for key in choices:
		if d.has(key) and (typeof(d[key]) != typeof(DEFAULTS[key]) or not choices[key].has(d[key])):
			d[key] = DEFAULTS[key]
	return d


## Write a flat dict back out as sections. Returns Error (OK = 0).
## The canonical path also refreshes the process cache.
static func save_cfg(d: Dictionary, path: String = DEFAULT_PATH) -> int:
	var cf := ConfigFile.new()
	for full in d:
		var slash: int = String(full).find("/")
		if slash <= 0 or slash == String(full).length() - 1:
			continue  # malformed key defensively; never crash the save
		cf.set_value(String(full).substr(0, slash), String(full).substr(slash + 1), d[full])
	var err := cf.save(path)
	if err == OK and path == DEFAULT_PATH:
		_cache = d.duplicate(true)
		Bindings.reconcile(_cache)
		_loaded = true
		_file_existed = true
	return err


## The settings-panel write path: merge edits into the merged view and
## persist immediately (menu UX: changes apply on release, no Apply button).
static func set_values(kv: Dictionary) -> void:
	var d := current().duplicate(true)
	for k in kv:
		d[k] = kv[k]
	save_cfg(d)


## Preset = merge the preset cluster over current and save (M7 API note).
static func apply_preset(preset_name: String) -> bool:
	if not PRESETS.has(preset_name):
		return false
	set_values(PRESETS[preset_name].duplicate(true))
	return true


## Existing per-seed save dirs under WorldConfig.save_root (RegionIO's
## seed_<N>/ layout). Machine-state: [] when nothing saved yet. Consumed
## by the menu's Single Player save list; M7 resume-list reuses it.
## Returns Array[{ "seed": int, "regions": int }] sorted by seed.
static func list_world_saves() -> Array:
	var out: Array = []
	var da := DirAccess.open(WorldConfig.save_root)
	if da == null:
		return out
	var seeds: Array = []
	da.list_dir_begin()
	while true:
		var e := da.get_next()
		if e.is_empty():
			break
		if e == "." or e == ".." or not da.current_is_dir():
			continue
		if not e.begins_with("seed_"):
			continue
		var rest: String = e.substr(5)
		if not rest.is_valid_int():
			continue
		seeds.append(rest.to_int())
	da.list_dir_end()
	seeds.sort()
	for s in seeds:
		var fd := DirAccess.open("%s/seed_%d" % [WorldConfig.save_root, int(s)])
		var n := 0
		if fd != null:
			fd.list_dir_begin()
			while true:
				var fe := fd.get_next()
				if fe.is_empty():
					break
				if fe.ends_with(".gdr"):
					n += 1
			fd.list_dir_end()
		out.append({"seed": int(s), "regions": n})
	return out


## window/fullscreen application — headless-safe (the dummy driver has no
## real window; every legacy pin run is untouched by this early return).
static func apply_window_mode_from_settings() -> void:
	if touch_enabled() or DisplayServer.get_name() == "headless":
		return
	var want_fullscreen := bool(current().get("window/fullscreen", false))
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if want_fullscreen \
		else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want, 0)
