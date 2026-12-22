extends SceneTree

const Audio = preload("res://scripts/play_audio.gd")
const BANK := "res://assets/audio/rpg513/"
var failures := 0

func _initialize() -> void:
	probe.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", what)

func probe() -> void:
	set_meta("audio_probe", true)
	preload("res://scripts/audio_mixer.gd").setup()
	var host := Audio.new()
	root.add_child(host)
	var hoof := {}
	var duration := 0.0
	for take in "hoof hoof2 hoof3 neigh snort crunch bread meal drink rest lesson1 lesson2 lesson3 lesson4".split(" "):
		var stream = load(BANK + take + ".ogg")
		check(stream is AudioStreamOggVorbis and not stream.loop and stream.get_length() > .05, take)
		if not stream: continue
		duration = maxf(duration, stream.get_length())
	for take in ["hoof", "hoof", "hoof", "neigh", "snort", "crunch", "bread", "meal", "drink", "rest", "lesson1"]:
		var p = Audio.emit(host, "rpg."+take, Vector3.ZERO, 0.0)
		check(p is AudioStreamPlayer3D and p.playing, take+" playback")
		if not p: continue
		check(p.bus == ("Dialogue" if take == "lesson1" else "Effects"), take+" bus")
		if take == "hoof": hoof[p.stream.resource_path] = true
		else: check(p.stream.resource_path == BANK+take+".ogg", take+" mapping")
	check(hoof.size() == 3,"hoof rotation")
	await create_timer(duration + .6).timeout
	check(get_node_count_in_group("field_sound") == 0, "one-shot cleanup")
	host.queue_free()
	await process_frame
	await process_frame
	if not failures: print("RPG_AUDIO_OK")
	quit(int(failures > 0))
