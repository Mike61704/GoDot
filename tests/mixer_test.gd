extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var menu = preload("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	if menu.hover_sfx.bus != &"Effects" or menu.click_sfx.bus != &"Effects":
		push_error("Menu cues must use Effects")
		quit(1)
		return
	menu.show_settings()
	var tab=menu.find_child('AudioTab',true,false)
	assert(tab!=null,'Missing mixer tab')
	tab.pressed.emit()
	await process_frame
	for bus in menu.Mixer.BUSES:
		assert(menu._rows['audio/'+bus][0].is_visible_in_tree())
	var path='user://mix_'+str(Time.get_ticks_usec())+'.cfg'
	assert(SettingsStore.save_cfg({'audio/Music':37,'audio/mute':true},path)==OK)
	menu.Mixer.apply(SettingsStore.load_cfg(path))
	assert(AudioServer.is_bus_mute(0))
	assert(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index('Music')),.37))
	DirAccess.remove_absolute(path)
	menu.free()
	for i in 30:
		OS.delay_msec(12)
		await process_frame
	print("MIXER_OK")
	quit()
