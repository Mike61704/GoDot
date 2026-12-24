extends RefCounted
## One-shot events only; callers own acceptance, attack commitment and reward state.
const Audio = preload("res://scripts/play_audio.gd")
const DIR := "res://assets/audio/charter518/"

static func play(live, event: String, at: Vector3 = Vector3.INF):
	if not is_instance_valid(live) or not live.is_inside_tree() or live.is_queued_for_deletion():
		return null
	if AudioServer.get_driver_name() == "Dummy" and not live.get_tree().has_meta("audio_probe"):
		return null
	var music := event in ["guild", "legendary", "complete"]
	if not music and (event not in ["wisp", "revenant"] or not at.is_finite()): return null
	for bus in [0, AudioServer.get_bus_index("Music" if music else "Effects")]:
		if bus < 0 or AudioServer.is_bus_mute(bus) or AudioServer.get_bus_volume_linear(bus) <= .0001:
			return null
	if music:
		return live.score.interlude(event, load(DIR + event + ".ogg"))
	# Alternate on successful emissions, not rejected or inaudible requests.
	var camera: Camera3D = live.get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_to(at) >= 34: return null
	var field: Node = live.field
	var key := "charter_" + event
	var now := Time.get_ticks_msec()
	if now < field.get_meta(key + "_until", 0): return null
	var take := int(field.get_meta(key, 0))
	var stream: AudioStream = load(DIR + event + str(take) + ".ogg")
	# Keep cooldowns on this scene, not the process-wide field bank.
	var player = Audio.emit(field, key, at, 0.0, false, stream)
	if player:
		field.set_meta(key + "_until", now + 420)
		field.set_meta(key, 1 - take)
		player.process_mode = Node.PROCESS_MODE_PAUSABLE
		player.unit_size = 6
		player.max_db = -9.5 if event == "revenant" else -7
	return player
