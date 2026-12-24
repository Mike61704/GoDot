extends SceneTree
# Run with --max-fps 60. Exercise the actual mixer, including Dummy on CI.
const Test = preload('res://tests/mage_hall_test.gd')

func _initialize(): run.call_deferred()

func run():
	root.size=Vector2i(577,360)
	set_meta('audio_probe',true)
	var w := Test.Fixture.new()
	root.add_child(w)
	w.player.free()
	w.player = Test.Guest.new()
	var camera := Camera3D.new()
	camera.name = 'Camera3D'
	camera.position.y = .72
	w.player.add_child(camera)
	w.setup()
	var live = Test.Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	var p := Vector3(live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)+Test.LOT
	w.player.position = p+Vector3.UP*.85
	live.populate(p)
	var heard := []
	var shown := ''
	var okay := true
	var began := Time.get_ticks_msec()
	while live.clock<22:
		live.clock = (Time.get_ticks_msec()-began)*.001
		live.mage_hall.tick(live,p)
		live.street.tick(live,p,false)
		var caption:Label = live.street.caption
		if not caption.visible and not heard.is_empty(): break
		if caption.visible and shown!=caption.text:
			var view := caption.get_viewport_rect().size
			if caption.get_global_rect().end.x>view.x-254*preload('res://scripts/hud_scale.gd').stats(view):
				print('LESSON_HUD_COLLISION ',caption.get_global_rect())
				okay=false
			shown = caption.text
			var index := heard.size()+1
			var source = live.mage_hall.lesson.voice
			if not is_instance_valid(source):
				push_error('Lesson audio missing at '+shown)
				okay = false
				break
			var cue:String = source.stream.resource_path.get_file()
			print('Beat ',index,' ',cue,' ',source.bus,' ',source.stream.get_length(),'s: ',shown)
			if not source.playing or source.bus!='Dialogue' or not cue.ends_with('lesson%d.ogg'%index): okay = false
			heard.append(cue)
		var playing = live.mage_hall.lesson.voice
		if is_instance_valid(playing):
			var mouth:Node3D = live.mage_hall.room.get_node('Archmage' if heard.size()%2 else 'Apprentice')
			if playing.global_position.distance_to(mouth.global_position+Vector3.UP*1.4)>.01: okay = false
		await process_frame
	okay = okay and heard.size()==4 and not live.street.caption.visible
	await create_timer(.5).timeout
	w.free()
	await process_frame
	if okay: print('MAGE_HALL_VOICE_OK')
	quit(int(not okay))