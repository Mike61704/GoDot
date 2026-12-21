extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var menu=load('res://scenes/menu.tscn').instantiate()
	root.add_child(menu)
	await process_frame
	for key in ['graphics/enhanced_lighting','graphics/shafts','graphics/ray_reflections']:
		assert(SettingsStore.DEFAULTS.get(key)==false)
		for profile in ['Fast','Balanced','Pretty']:
			assert(SettingsStore.PRESETS[profile].get(key)==(profile=='Pretty'))
		var toggle=menu._rows[key][0]
		assert(toggle is CheckBox and toggle.text!='')
	var temp='user://light-options-test.cfg'
	assert(SettingsStore.save_cfg(SettingsStore.PRESETS.Pretty,temp)==OK)
	assert(SettingsStore.load_cfg(temp)==SettingsStore.PRESETS.Pretty)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	menu.queue_free()
	await process_frame
	print('LIGHT_OPTIONS_OK')
	quit()
