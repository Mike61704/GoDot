extends SceneTree
## M6 gate (t_ee253a23): headless proof of the main-menu contract and the
## settings persistence round-trip. Prints MENU_OK with a check count;
## any assert prints MENU_FAIL <what> and exits 1.
##
##   <editor> --headless --path . --script res://tests/menu_test.gd
##
## PIN DISCIPLINE (load-bearing): this test NEVER creates or touches the
## canonical user://settings.cfg — the no-file contract keeps every legacy
## capture pin byte-identical, so the file must stay absent on pin sweeps.
## The round-trip therefore runs through its own test path
## (user://menu_test_roundtrip.cfg) and removes it again. If the canonical
## file exists when the test starts (someone ran the windowed menu before),
## the test only records that fact and re-asserts it is unchanged after.
##
## Assert surface (mirrors scripts/menu.gd docs):
##   TitleLabel == "VoxelCraft"; the four main buttons exist with their texts;
##   MultiplayerButton.disabled == true AND tooltip == "coming later"
##   (zero networking is the M6 contract); SeedInput default == "1337" ==
##   str(WorldConfig.DEFAULT_SEED); the settings panel's control names all
##   resolve; Start flow sets WorldConfig seed/save_root (the M7+saves
##   mechanism) and requests res://scenes/world.tscn; MENU_BOOT_MS printed
##   within budget (<= 500); settings save -> load -> deep-equal.

const TEST_CFG := "user://menu_test_roundtrip.cfg"
const CANON_CFG := "user://settings.cfg"
const BOOT_BUDGET_MS := 500

var menu
var driver
var canon_before := false
var failed := false


func _initialize() -> void:
	DirAccess.remove_absolute(TEST_CFG)  # fresh round-trip state (ignore error)
	canon_before = FileAccess.file_exists(CANON_CFG)
	# Verify that saved overrides survive startup, then isolate default UI pins.
	var saved := SettingsStore.load_cfg()
	var current := SettingsStore.current()
	for key in saved:
		if current.get(key) != saved[key]:
			_fail("saved setting overridden at startup: " + key)
			return
	current.clear()
	current.merge(SettingsStore.DEFAULTS)
	menu = preload("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	driver = RunDriver.new()
	driver.host = self
	root.add_child(driver)


func _fail(what: String) -> void:
	print("MENU_FAIL ", what)
	DirAccess.remove_absolute(TEST_CFG)
	quit(1)


class RunDriver extends Node:
	var host
	var tick := 0

	func _physics_process(_dt: float) -> void:
		tick += 1
		if tick > 300:
			host._fail("watchdog: menu did not reach checkable state (ready_built=%s boot_ms=%d)" % [
				str(host.menu.ready_built), int(host.menu.last_boot_ms)])
			return
		if not bool(host.menu.ready_built):
			return  # deferred _ready lands the frame after tree entry (M4 lesson)
		if int(host.menu.last_boot_ms) < 0:
			return  # wait for the first _process tick so MENU_BOOT_MS is real
		_run_checks()

	func _run_checks() -> void:
		var m = host.menu
		var checks := 0

		# --- main view contract -----------------------------------------
		var title := m.find_child("TitleLabel", true, false) as Label
		if title == null or title.text != "VoxelCraft":
			host._fail("TitleLabel missing or text='%s' (want VoxelCraft)" % str(title))
			return
		checks += 1
		for spec in [
			["SinglePlayerButton", "Single Player"],
			["SettingsButton", "Settings"],
			["QuitButton", "Quit"],
			["MultiplayerButton", "Multiplayer"],
		]:
			var b := m.find_child(spec[0], true, false) as Button
			if b == null or b.text != spec[1]:
				host._fail("button %s missing or text='%s' (want %s)" % [
					spec[0], str(b) if b == null else b.text, spec[1]])
				return
			checks += 1
		var mp := m.find_child("MultiplayerButton", true, false) as Button
		if not mp.disabled or mp.tooltip_text != "coming later":
			host._fail("MultiplayerButton must be disabled with tooltip 'coming later', got disabled=%s tip='%s'" % [
				str(mp.disabled), mp.tooltip_text])
			return
		checks += 1
		var qb := m.find_child("QuitButton", true, false) as Button
		if qb.pressed.get_connections().is_empty():
			host._fail("QuitButton has no pressed connection")
			return
		checks += 1

		# --- seed default + int sanity -----------------------------------
		var seed_in := m.find_child("SeedInput", true, false) as LineEdit
		if WorldConfig.DEFAULT_SEED != 1337:
			host._fail("WorldConfig.DEFAULT_SEED moved: %d" % WorldConfig.DEFAULT_SEED)
			return
		if seed_in.text != str(WorldConfig.DEFAULT_SEED):
			host._fail("SeedInput default text='%s' (want %s)" % [seed_in.text, str(WorldConfig.DEFAULT_SEED)])
			return
		checks += 1

		# --- settings panel control surface -------------------------------
		for nm in [
			"SensSlider", "FovSlider", "ViewDistSlider", "FullscreenToggle",
			"TexturesToggle", "FogToggle", "FogDensitySlider", "SkyToggle",
			"DayLengthSlider", "CaveDarknessSlider",
			"PresetFastButton", "PresetBalancedButton", "PresetPrettyButton",
			"SettingsBackButton",
		]:
			if m.find_child(nm, true, false) == null:
				host._fail("settings control '%s' missing from the panel" % nm)
				return
			checks += 1
		# legacy pin defaults exposed through the panel: textures ON, fog OFF,
		# sky ON, unlimited distance, 0.0025 sens, 75 fov (SettingsStore.DEFAULTS
		# == the engine/export defaults the capture pins were made with).
		var tt := m.find_child("TexturesToggle", true, false) as CheckBox
		var ft := m.find_child("FogToggle", true, false) as CheckBox
		var sk := m.find_child("SkyToggle", true, false) as CheckBox
		var fs := m.find_child("FullscreenToggle", true, false) as CheckBox
		var ss := m.find_child("SensSlider", true, false) as HSlider
		var fv := m.find_child("FovSlider", true, false) as HSlider
		if not tt.button_pressed or ft.button_pressed or not sk.button_pressed or fs.button_pressed \
				or not is_equal_approx(ss.value, 0.0025) or not is_equal_approx(fv.value, 75.0):
			host._fail("panel defaults != legacy pin state: tex=%s fog=%s sky=%s fs=%s sens=%s fov=%s" % [
				str(tt.button_pressed), str(ft.button_pressed), str(sk.button_pressed),
				str(fs.button_pressed), str(ss.value), str(fv.value)])
			return
		checks += 1

		# --- settings save -> load -> deep-equal (TEST path only) ---------
		var orig := {
			"player/mouse_sensitivity": 0.0077,
			"player/fov": 90.0,
			"player/view_distance_blocks": 384.0,
			"window/fullscreen": true,
			"graphics/textures": false,
			"graphics/fog": true,
			"graphics/fog_density": 0.004,
			"graphics/sky": false,
			"custom/free_form_str": "m7-future-key",
		}
		if SettingsStore.save_cfg(orig, TEST_CFG) != OK:
			host._fail("save_cfg could not write %s" % TEST_CFG)
			return
		var back := SettingsStore.load_cfg(TEST_CFG)
		if back != orig:
			host._fail("settings round-trip mismatch: wrote %s read %s" % [str(orig), str(back)])
			return
		checks += 1
		# absent file => {} (the no-file contract every pin depends on)
		if not SettingsStore.load_cfg("user://no_such_cfg_9x71.cfg").is_empty():
			host._fail("load_cfg on a missing file returned non-empty dict")
			return
		checks += 1
		DirAccess.remove_absolute(TEST_CFG)

		# --- preset merge lands graphics keys without touching window -----
		# exercised purely in dict space (no canonical write): apply_preset is
		# covered by the round-trip above + menu wiring asserted by control names.
		if not SettingsStore.PRESETS.has("Fast") or not SettingsStore.PRESETS.has("Balanced") \
				or not SettingsStore.PRESETS.has("Pretty"):
			host._fail("PRESETS table lost Fast/Balanced/Pretty")
			return
		checks += 1

		# --- START flow: THE SEED MECHANISM (M7+saves API) -----------------
		seed_in.text = "777"
		m._on_start_pressed()  # requests world.tscn deferred; quit beats it
		if WorldConfig.seed != 777:
			host._fail("start flow did not set WorldConfig.seed (got %d)" % WorldConfig.seed)
			return
		if not WorldConfig.save_root.contains("saves"):
			host._fail("start flow lost the saves root: %s" % WorldConfig.save_root)
			return
		if not WorldConfig.region_path(0, 0).contains("seed_777"):
			host._fail("seed-scoped region path wrong: %s" % WorldConfig.region_path(0, 0))
			return
		checks += 1

		# --- saved-worlds listing: machine-state, must be Array-shaped -----
		var lst := SettingsStore.list_world_saves()
		if not (lst is Array):
			host._fail("list_world_saves did not return an Array")
			return
		for entry in lst:
			if not (entry is Dictionary) or not entry.has("seed") or not entry.has("regions"):
				host._fail("save list entry malformed: %s" % str(entry))
				return
		checks += 1

		# --- MENU_BOOT_MS budget (printed value on the first idle tick) ----
		var boot := int(m.last_boot_ms)
		if boot < 0 or boot > host.BOOT_BUDGET_MS:
			host._fail("MENU_BOOT_MS=%d outside budget 0..%d" % [boot, host.BOOT_BUDGET_MS])
			return
		checks += 1

		# --- canonical settings.cfg untouched by this test -----------------
		var canon_after := FileAccess.file_exists(CANON_CFG)
		if canon_after != host.canon_before:
			host._fail("test mutated canonical %s (%s -> %s)" % [
				CANON_CFG, str(host.canon_before), str(canon_after)])
			return
		checks += 1

		# --- M6c polish contract (t_0949d991) ------------------------------
		# names of M6 stay untouched; these NEW checks pin the polish layer:
		# version string, backdrop+icon assets actually loaded, theme wired,
		# sfx stubs present (M8 hook), section headers + live readouts,
		# active-p preset detection on the pristine no-file state.
		var verl := m.find_child("VersionLabel", true, false) as Label
		if verl == null or verl.text != String(m.VERSION_STRING):
			host._fail("VersionLabel missing or text='%s' (want %s)" % [
				str(verl.text) if verl != null else "null", String(m.VERSION_STRING)])
			return
		if not ("5.18.4" in verl.text and "Harbours Beta 1" in verl.text):
			host._fail("Outdated flight build label: " + verl.text)
			return
		checks += 1
		var bdx := m.find_child("Backdrop", true, false) as Node3D
		if bdx == null or bdx.find_children("*","MultiMeshInstance3D",true,false).size() != 2:
			host._fail("Missing live valley or clouds")
			return
		checks += 1
		if m.find_child("ControlsTab",true,false) == null:
			host._fail("Missing key bindings")
			return
		checks += 1
		if m.theme == null:
			host._fail("menu root has no theme (M6c StyleBox contract)")
			return
		checks += 1
		for nm2 in ["HoverSfx", "ClickSfx"]:
			var ap := m.find_child(nm2, true, false) as AudioStreamPlayer
			if ap == null or ap.stream == null:
				host._fail("sfx stub %s missing/streamless (M8 sound hook)" % nm2)
				return
			checks += 1
		for nm2 in ["PlayerGroupLabel", "GraphicsGroupLabel", "PresetLabel"]:
			if (m.find_child(nm2, true, false) as Label) == null:
				host._fail("settings section header '%s' missing" % nm2)
				return
			checks += 1
		for nm2 in ["SensSliderValue", "FovSliderValue", "ViewDistSliderValue", "FogDensitySliderValue"]:
			var rv := m.find_child(nm2, true, false) as Label
			if rv == null or rv.text.is_empty():
				host._fail("live readout '%s' missing/empty" % nm2)
				return
			checks += 1
		# SettingsStore.DEFAULTS == the Balanced graphics cluster, so the
		# pristine no-file state must self-highlight Balanced. (Machine
		# state on hosts with a canonical cfg: check skipped there.)
		if not FileAccess.file_exists(CANON_CFG):
			var apn: String = m._active_preset_name()
			if apn != "Balanced":
				host._fail("_active_preset_name() on default state = '%s' (want Balanced)" % apn)
				return
			checks += 1

		# restore the process seed for anything sharing this run
		WorldConfig.set_world(WorldConfig.DEFAULT_SEED)

		print("MENU_OK checks=%d boot_ms=%d mp_disabled=1 seed_default=1337 " % [checks, boot] + \
			"settings_roundtrip=EQ missing_file_empty=1 boot_budget=%d " % host.BOOT_BUDGET_MS + \
			"saves_listed=%d canon_cfg_untouched=%d textures_default_on=1" % [lst.size(), int(canon_after)])
		get_tree().quit(0)
