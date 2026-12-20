extends SceneTree
func _initialize():go.call_deferred()
func go():
	if not ResourceLoader.exists('res://scripts/play_audio.gd'):
		print('FAIL no game audio')
		quit(1)
		return
	set_meta('audio_probe',true)
	var fx=load('res://scripts/play_audio.gd')
	var sound=fx.emit(root,'steps.grass')
	assert(sound is AudioStreamPlayer and sound.playing)
	assert(fx.emit(root,'steps.grass')==null)
	var a=fx.emit(root,'voice.guard.alarm',Vector3(3,0,4))
	assert(a is AudioStreamPlayer3D and a.global_position.x==3 and a.playing)
	assert(fx.emit(root,'voice.farmer.greet',Vector3.ZERO)==null)
	assert(fx.emit(root,'missing')==null)
	var mix=fx.new()
	root.add_child(mix)
	mix.bed('weather.rain',Vector3.ZERO)
	mix.bed('weather.rain',Vector3.RIGHT)
	assert(mix.get_child_count()==1)
	assert(mix.has_method('travel'),'No movement audio')
	assert(mix.travel(Vector3.ZERO,true,false,Blocks.Id.GRASS)=='')
	assert(mix.travel(Vector3.RIGHT*2,true,false,Blocks.Id.GRASS)=='steps.grass')
	assert(mix.travel(Vector3.RIGHT*3,false,true,Blocks.Id.WATER)=='water.splash')
	mix.free()
	a.free()
	sound.free()
	for i in 30:
		OS.delay_msec(12)
		await process_frame
	print('PLAY_AUDIO_OK')
	quit()
