extends SceneTree
func _initialize(): run.call_deferred()
func run():
	if not ResourceLoader.exists('res://scripts/frontier_score.gd'):
		print('FAIL no adaptive score')
		quit(1)
		return
	var s=load('res://scripts/frontier_score.gd').new()
	root.add_child(s)
	s.start(true)
	assert(s.title.playing and s.title.stream.get_length()>45)
	s.free()
	s=load('res://scripts/frontier_score.gd').new()
	root.add_child(s)
	s.start(false)
	var bard=preload("res://scripts/townsfolk.gd").create("bard",1337,7)
	root.add_child(bard)
	bard.position=Vector3(4,0,3)
	for i in 120:s.mix(.05,false,false,bard)
	assert(s.lute is AudioStreamPlayer3D and s.lute.playing and s.lute.global_position.x==4)
	bard.pose(.0)
	var hand=bard.torso.get_node("LeftArm/LeftHand")
	var initial=hand.rotation
	bard.pose(.12)
	assert(hand.rotation.distance_to(initial)>.08,"bard not strumming")
	assert(s.road.playing and s.danger.playing and s.road.volume_db>s.danger.volume_db)
	for i in 50:s.mix(.05,true,false,bard)
	assert(s.danger.volume_db>s.road.volume_db and s.lute.volume_db < -45)
	for i in 60:s.mix(.05,false,false,null)
	assert(s.danger.volume_db>s.road.volume_db)
	for i in 320:s.mix(.05,false,true,null)
	bard.pose(.2)
	assert(hand.rotation.is_zero_approx())
	assert(s.night.volume_db>s.danger.volume_db and not s.lute.playing)
	s.free()
	bard.free()
	# AudioServer releases Vorbis playbacks on real mixer ticks, not fixed simulation time.
	for tick in 30:
		OS.delay_msec(12)
		await process_frame
	print('SCORE_OK title spatial_bard threat_hold recovery night')
	quit()
