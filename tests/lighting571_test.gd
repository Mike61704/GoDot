extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var settings := SettingsStore.current()
	SettingsStore._file_existed = true
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	var ok := true
	for enhanced in [false,true]:
		for shafts in [false,true]:
			settings["graphics/enhanced_lighting"] = enhanced
			settings["graphics/shafts"] = shafts
			settings["graphics/fog"] = true
			settings["graphics/sky"] = forward
			var w := WorldRoot.new()
			w.scripted_drive = true
			w._build_environment()
			var env := w._env
			var rays: bool = forward and shafts
			ok = ok and env.ssao_enabled == (forward and enhanced)
			ok = ok and env.volumetric_fog_enabled == rays and env.fog_enabled
			ok = ok and w._sun.directional_shadow_blend_splits == (forward and enhanced)
			if rays:
				var p := preload("res://scripts/player.gd").new()
				w.player = p
				p._camera = Camera3D.new()
				p.add_child(p._camera)
				p._camera.environment = env
				p._update_water_view(true)
				w._apply_daylight()
				ok = ok and not p._camera.environment.volumetric_fog_enabled
				ok = ok and is_equal_approx(p._camera.environment.fog_density,.18)
				p._update_water_view(false)
				w._apply_daylight()
				ok = ok and p._camera.environment == env and env.volumetric_fog_enabled
				w.player = null
				p.free()
				w._lighting571.update(w,1.0,1.0)
				ok = ok and not env.volumetric_fog_enabled
				w._time = 0
				w._apply_daylight()
				ok = ok and not env.volumetric_fog_enabled and w._moon.light_energy > .3
				w._time = .31
				w._apply_daylight()
				ok = ok and env.volumetric_fog_enabled and w._sun.light_volumetric_fog_energy > 3.0
			w.free()
	await process_frame
	await process_frame
	print("LIGHTING571_OK" if ok else "LIGHTING571_FAIL", " renderer=",RenderingServer.get_current_rendering_method())
	quit(int(not ok))
