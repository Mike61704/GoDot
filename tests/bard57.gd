extends SceneTree

class Stage extends Node:
	var score = preload("res://scripts/frontier_score.gd").new()
	var field = preload("res://scripts/play_audio.gd").new()
	func _ready():
		add_child(field)
		add_child(score)
		score.start(false)

func _initialize(): run.call_deferred()

func run():
	set_meta("audio_probe", true)
	var audio = preload("res://scripts/play_audio.gd")
	var child := {"title":"Child", "kind":"villager", "activity":"Supper", "watch":false}
	if audio.work_sound(child) != "":
		print("FAIL child got adult work cue")
		quit(1)
		return
	child.title = "Traveler"
	assert(audio.work_sound(child) == "innkeeper.work")
	var stage := Stage.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	root.add_child(camera)
	var bard := Node3D.new()
	root.add_child(bard)
	bard.position = Vector3(2, 0, -2)
	var score = stage.score
	var lute: AudioStreamPlayer3D = score.lute
	if lute.stream.get_length() < 90 or not lute.stream.loop:
		print("FAIL expected long lute suite, got ", lute.stream.get_length())
		quit(1)
		return
	assert(not lute.playing)
	assert(stage.field.emit(stage.field, "bard.work", bard.position) == null)
	for layer in [score.road, score.danger, score.night]: layer.stop()
	for i in 100: score.mix(.05, false, false, bard)
	assert(bard.get_meta("playing_lute") and lute.playing)
	assert(lute.global_position == bard.position + Vector3.UP * 1.15)
	var bus := AudioServer.get_bus_index("Music")
	var peak := -100.0
	for i in 90:
		await process_frame
		peak = maxf(peak, AudioServer.get_bus_peak_volume_right_db(bus, 0))
	assert(peak > -45 and peak < 0 and lute.get_playback_position() > .5)
	for i in 60: score.mix(.05, true, false, bard)
	assert(not bard.get_meta("playing_lute") and lute.volume_db < -50)
	for i in 300: score.mix(.05, false, false, bard)
	assert(bard.get_meta("playing_lute") and lute.volume_db > -15)
	for i in 60: score.mix(.05, false, true, bard)
	assert(not lute.playing and not bard.has_meta("playing_lute"))
	print("BARD57_OK seconds=", lute.stream.get_length(), " peak_db=", peak)
	stage.queue_free()
	bard.queue_free()
	camera.queue_free()
	await create_timer(1.5).timeout
	quit()
