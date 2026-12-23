extends SceneTree
func _initialize(): check.call_deferred()
func check():
	preload('res://scripts/audio_mixer.gd').setup()
	set_meta('audio_probe',true)
	var sound=load('res://scripts/fire_sound.gd')
	assert(sound,'missing positional crackle')
	var scene=Node3D.new()
	root.add_child(scene)
	var camera=Camera3D.new()
	scene.add_child(camera)
	var mixer=sound.new()
	scene.add_child(mixer)
	var fires=[]
	for i in 8:
		var fire=Node3D.new()
		scene.add_child(fire)
		fire.position=Vector3(i,0,-2)
		fires.append(fire)
		for repeat in 2: sound.attach(fire,Vector3.UP,8.0)
	assert(get_node_count_in_group('open_fire_source')==8)
	camera.position.z=20
	for i in 20: await process_frame
	assert(mixer.get_child_count()==0)
	camera.position.z=0
	for i in 40: await process_frame
	assert(mixer.get_child_count()==2)
	var a=mixer.get_child(0)
	assert(a is AudioStreamPlayer3D and a.playing and a.stream.loop and a.bus=='Ambience')
	assert(a.global_position==Vector3(0,1,-2))
	var gain=a.volume_db
	camera.position.z=4
	for i in 40: await process_frame
	assert(a.volume_db<gain-4)
	camera.position.z=12
	for i in 40: await process_frame
	assert(mixer.get_child_count()==0)
	camera.position.z=0
	for i in 25: await process_frame
	for fire in fires: fire.free()
	for i in 45: await process_frame
	assert(mixer.get_child_count()==0)
	scene.free()
	# Fixed FPS runs faster than the mixer thread. Allow deferred playback cleanup.
	for frame in 20:
		OS.delay_msec(15)
		await process_frame
	print('FIRE_SOUND_OK')
	quit()
