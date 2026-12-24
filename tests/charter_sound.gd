extends SceneTree
## Run at --max-fps 60; the dummy mixer needs real time to render samples.
const Sound = preload("res://scripts/charter_sound.gd")
const Mixer = preload("res://scripts/audio_mixer.gd")
const SOURCE := Vector3(4, 0, -3)

class Stage extends Node:
	var field := preload("res://scripts/play_audio.gd").new()
	var score := preload("res://scripts/frontier_score.gd").new()
	func _ready():
		add_child(field)
		add_child(score)

func _initialize():
	probe.call_deferred()

func probe():
	set_meta("audio_probe", true)
	Mixer.setup()
	root.add_child(Camera3D.new())
	var live := stage()
	if "--record" in OS.get_cmdline_user_args():
		await record_mix(live)
	else:
		await effects(live)
		await music_path(live)
		await interruptions()
	await create_timer(.4).timeout
	quit()

func stage() -> Stage:
	var live := Stage.new()
	root.add_child(live)
	return live

func effects(live: Stage):
	var fx := AudioServer.get_bus_index("Effects")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 2
	AudioServer.add_bus_effect(fx, capture)
	AudioServer.set_bus_mute(0, true)
	assert(not Sound.play(live, "wisp", SOURCE))
	AudioServer.set_bus_mute(0, false)
	AudioServer.set_bus_mute(fx, true)
	assert(not Sound.play(live, "wisp", SOURCE))
	AudioServer.set_bus_mute(fx, false)
	assert(not get_node_count_in_group("field_sound"))
	assert(not Sound.play(live, "wisp", SOURCE * 20), "distant warning steals the local telegraph")
	var wisp = Sound.play(live, "wisp", SOURCE)
	assert(wisp is AudioStreamPlayer3D and wisp.bus == &"Effects" and wisp.global_position == SOURCE)
	assert(not wisp.stream.loop and wisp.stream.get_length() < 1.1)
	assert(not Sound.play(live, "wisp", SOURCE))
	assert(get_node_count_in_group("field_sound") == 1)
	var first: String = wisp.stream.resource_path
	await create_timer(1.3).timeout
	assert(not is_instance_valid(wisp))
	var peak := Vector2.ZERO
	for frame in capture.get_buffer(capture.get_frames_available()):
		peak = peak.max(frame.abs())
	print("WISP right/left ", peak.y, " / ", peak.x)
	assert(peak.y > peak.x and peak.y > .001)
	var bell = Sound.play(live, "revenant", -SOURCE)
	assert(bell, "Bell Revenant has no heavy warning")
	assert(bell.bus == &"Effects" and bell.global_position == -SOURCE)
	assert(bell.max_db <= -9, "heavy warning not tamed at point blank")
	assert(not Sound.play(live, "revenant", -SOURCE))
	assert(not bell.stream.loop and bell.stream.get_length() < 1.6)
	var bronze: String = bell.stream.resource_path
	assert(first != bronze)
	await create_timer(1.55).timeout
	peak = Vector2.ZERO
	for frame in capture.get_buffer(capture.get_frames_available()):
		peak = peak.max(frame.abs())
	print("REVENANT left/right ", peak.x, " / ", peak.y)
	assert(peak.x > peak.y and peak.x > .001)
	assert(not is_instance_valid(bell))
	assert(Sound.play(live, "revenant", SOURCE).stream.resource_path != bronze)
	assert(Sound.play(live, "wisp", SOURCE).stream.resource_path != first)
	assert(not Sound.play(live, "wisp") and not Sound.play(live, "unknown", SOURCE))
	AudioServer.remove_bus_effect(fx, 0)

func music_path(live: Stage):
	var score = live.score
	score.start(false)
	var bard := Node3D.new()
	live.add_child(bard)
	for i in 100: score.mix(.05, false, false, bard)
	var music := AudioServer.get_bus_index("Music")
	AudioServer.set_bus_mute(music, true)
	assert(not Sound.play(live, "guild"))
	AudioServer.set_bus_mute(music, false)
	AudioServer.set_bus_volume_linear(music, 0)
	assert(not Sound.play(live, "guild"))
	AudioServer.set_bus_volume_linear(music, .8)
	var guild = Sound.play(live, "guild")
	assert(guild, "no guild interlude on acceptance")
	assert(guild is AudioStreamPlayer and guild.bus == &"Music")
	assert(guild.volume_linear < .1, "full gain attack over music bed")
	assert(not guild.stream.loop and guild.stream.get_length() > 15)
	assert(not Sound.play(live, "guild"))
	for i in 40:
		score.mix(.017, false, false, bard)
		await process_frame
	assert(guild.playing and guild.get_playback_position() > .1 and guild.volume_linear > .2)
	assert(score.road.volume_db < -55 and score.lute.volume_db < -55)
	assert(not bard.get_meta("playing_lute", false))
	var legend = Sound.play(live, "legendary")
	assert(legend, "no encounter score to take over from guild")
	assert(not Sound.play(live, "legendary"))
	assert(not Sound.play(live, "guild"))
	for i in 50:
		score.mix(.04, true, false, bard)
		await process_frame
	assert(legend.stream.resource_path.ends_with("legendary.ogg") and legend.playing)
	assert(not legend.stream.loop and legend.stream.get_length() > 20)
	assert(score.danger.volume_db < -55 and score.road.volume_db < -55)
	for i in 40: score.mix(.05, false, false, null)
	assert(legend.playing, "brief retreat must not break the encounter cue")
	var paid = Sound.play(live, "complete")
	assert(paid and not Sound.play(live, "complete"))
	await create_timer(.74).timeout
	assert(paid.playing and paid.stream.resource_path.ends_with("complete.ogg"))
	assert(not paid.stream.loop and paid.stream.get_length() < 7)
	for channel in score.get_children():
		if channel != paid: assert(not channel.playing or channel.volume_db < -55)
	paid.seek(paid.stream.get_length() - .3)
	await create_timer(.7).timeout
	for i in 200: score.mix(.05, false, true, null)
	assert(score.night.volume_db > -25 and not Sound.play(live, "complete"))
	var final_effect = Sound.play(live, "wisp", SOURCE)
	assert(final_effect)
	live.free()
	assert(not is_instance_valid(final_effect))
	assert(not is_instance_valid(paid))

func interruptions():
	var live := stage()
	var score = live.score
	score.start(false)
	var guild = Sound.play(live, "guild")
	assert(Sound.play(live, "wisp", SOURCE), "old scene ate a new warning")
	assert(guild and guild.playing, "new scene should not inherit the old score")
	var legend = Sound.play(live, "legendary")
	score.victory()
	assert(not Sound.play(live, "complete"))
	await create_timer(.4).timeout
	assert(not legend.playing, "pending interlude plays over warden victory")
	assert(score.get_node("Victory").playing)
	live.free()
	live = stage()
	score = live.score
	score.start(false)
	guild = Sound.play(live, "guild")
	for i in 40:
		score.mix(.05, true, false, null)
		await process_frame
	assert(not guild.playing, "normal combat leaves guild tune playing")
	legend = Sound.play(live, "legendary")
	for i in 210: score.mix(.05, false, false, null)
	await create_timer(1).timeout
	assert(not legend.playing, "sustained escape leaves encounter music playing")
	for i in 120: score.mix(.05, false, false, null)
	assert(score.road.volume_db > -25)
	live.free()
	print("CHARTER_SOUND_OK wisp revenant rotation guild legendary complete recovery victory escape teardown")

# Optional real-time mixer audition, separate from the automated assertion run.
# --max-fps 60 --script res://tests/charter_sound.gd -- --record
func record_mix(live: Stage):
	var recorder := AudioEffectRecord.new()
	recorder.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0, recorder)
	recorder.set_recording_active(true)
	await create_timer(.45).timeout
	var score = live.score
	score.start(false)
	var events := [
		[2.5, "guild", Vector3.INF], [9., "legendary", Vector3.INF],
		[10.5, "wisp", Vector3(6, 0, -5)], [12.5, "revenant", -SOURCE],
		[14.5, "wisp", Vector3(-6, 0, -5)], [16.5, "revenant", SOURCE],
		[19., "complete", Vector3.INF]
	]
	var t := 0.0
	while t < 27.5:
		if not events.is_empty() and t >= events[0][0]:
			var e: Array = events.pop_front()
			var player = Sound.play(live, e[1], e[2])
			assert(player)
			print("MIX ", t, " ", e[1], " ", e[2])
		var dt := live.get_process_delta_time()
		score.mix(dt, t >= 9 and t < 19, false, null)
		t += dt
		await process_frame
	recorder.set_recording_active(false)
	var path := "user://charter_mix.wav"
	var result := recorder.get_recording().save_to_wav(path)
	assert(result == OK)
	print("CHARTER_MIX_OK ", ProjectSettings.globalize_path(path))
	AudioServer.remove_bus_effect(0, 0)
	live.free()
