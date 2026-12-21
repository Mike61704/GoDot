extends Node
var title:AudioStreamPlayer
var road:AudioStreamPlayer
var night:AudioStreamPlayer
var danger:AudioStreamPlayer
var lute:AudioStreamPlayer3D
var hold:=0.0
var pressure:=0.0
var dusk:=0.0
var arrival:=0.0
var audience:=0.0
var performer:Node3D

func track(id:String) -> AudioStreamOggVorbis:
	var stream:AudioStreamOggVorbis=load('res://assets/score/'+id+'.ogg')
	stream.loop=true
	return stream

func layer(id:String) -> AudioStreamPlayer:
	var player:=AudioStreamPlayer.new()
	player.stream=track(id)
	player.bus='Music'
	player.volume_db=-80
	add_child(player)
	player.play()
	return player

func start(menu:bool) -> void:
	if AudioServer.get_bus_index('Music')<0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count-1,'Music')
	if menu:
		title=layer('title')
		title.volume_linear=0
		create_tween().tween_property(title,'volume_linear',.34,1.8)
		return
	road=layer('road')
	night=layer('night')
	danger=layer('danger')
	lute=AudioStreamPlayer3D.new()
	# Use the existing spatial player and performance envelope, never a second layer.
	const SUITE = 'res://assets/audio/bard57/reed_ferry.ogg'
	var suite: AudioStreamOggVorbis = load(SUITE) if ResourceLoader.exists(SUITE) else AudioStreamOggVorbis.load_from_file(SUITE)
	suite.loop = true
	lute.stream = suite
	lute.bus='Music'
	lute.unit_size=4
	lute.max_distance=25
	lute.max_db=-9
	lute.volume_db=-80
	add_child(lute)

func victory() -> void:
	if has_node('Victory'): return
	var cue:=AudioStreamPlayer.new()
	cue.name='Victory'
	cue.bus='Music'
	cue.volume_db=-7
	cue.stream=load('res://assets/score/warden_return.ogg')
	add_child(cue)
	cue.finished.connect(cue.queue_free)
	hold=0
	cue.play()

func mix(dt:float,threat:bool,dark:bool,bard:Node3D) -> void:
	hold=5.0 if threat else maxf(0,hold-dt)
	pressure=move_toward(pressure,1 if hold>0 else 0,dt/(1.6 if hold>0 else 7.0))
	dusk=move_toward(dusk,1 if dark else 0,dt/8)
	arrival=minf(1,arrival+dt/4)
	var present:=is_instance_valid(bard) and not dark
	if is_instance_valid(performer) and (not present or performer!=bard):
		performer.remove_meta("playing_lute")
	performer=bard if present else null
	if present:
		bard.set_meta("playing_lute",pressure<.97)
		lute.global_position=bard.global_position+Vector3.UP*1.15
		if not lute.playing: lute.play()
	audience=move_toward(audience,1 if present else 0,dt/2.5)
	if audience==0 and lute.playing:lute.stop()
	var calm:float=arrival*(1-pressure)*(1-.78*audience)
	road.volume_linear=.21*calm*(1-dusk)
	night.volume_linear=.17*calm*dusk
	danger.volume_linear=.23*pressure
	lute.volume_linear=.34*audience*(1-pressure)
	if has_node('Victory'):
		var gain:=lerpf(.18,1.0,smoothstep(3.0,5.9,$Victory.get_playback_position()))
		for channel in [road,night,danger,lute]: channel.volume_linear*=gain
