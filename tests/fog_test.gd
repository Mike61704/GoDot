extends SceneTree

func _initialize() -> void:
	# In-memory only. Test procedural and flat skies without writing a profile.
	var settings := SettingsStore.current()
	var saved := SettingsStore.load_cfg()
	if saved.has("graphics/fog"):
		var loaded := WorldRoot.new()
		loaded._build_environment()
		if loaded._env.fog_enabled != saved["graphics/fog"]:
			quit(1)
			return
		print("SAVED_FOG enabled=", loaded._env.fog_enabled)
		loaded.free()
	SettingsStore._file_existed = true
	var ok := true
	for sky in [true,false]:
		for fog in [true,false]:
			settings["graphics/sky"] = sky
			settings["graphics/fog"] = fog
			settings["graphics/fog_density"] = .004
			var w := WorldRoot.new()
			w._build_environment()
			var env := w._env
			ok = ok and env.fog_enabled == fog
			if fog:
				w._update_fog(1,1,0)
				var clear := env.fog_depth_end
				w._update_fog(.35,0,0)
				var dawn := env.fog_depth_end
				w._update_fog(1,1,1)
				ok = ok and env.fog_depth_end < clear and dawn < clear and env.fog_depth_begin >= 3
				w._fog_strength = .009
				w._update_fog(1,1,0)
				ok = ok and env.fog_depth_end < clear
			w.free()
	for preset in ["Balanced","Fast"]:
		ok = ok and not SettingsStore.PRESETS[preset].has("graphics/fog")
	print("FOG_OK skies=2 twilight=ok slider=ok presets=ok" if ok else "FOG_FAIL")
	quit(int(not ok))
