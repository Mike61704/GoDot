extends SceneTree

const Combat = preload("res://tests/combat_balance.gd")
const Live = preload("res://scripts/living_world.gd")
const Audio = preload("res://scripts/play_audio.gd")
const DIR = "res://assets/audio/creature56/"
const BEASTS = ["giant_spider","slime","dragon","troll","orc","goblin","silex_mite","chimejaw"]
const SPEAKERS = ["bandit","dark_knight","necromancer","witch","sorcerer","ghost","skeleton","zombie"]
var failures := 0

func _initialize(): run.call_deferred()

func force_voice():
	# Force even the rare 20% post-contact taunt branch.
	for n in 100:
		Audio.random.seed = n
		if Audio.random.randf() < .2:
			Audio.random.seed = n
			return

func check(ok:bool, detail:String):
	if not ok:
		failures += 1
		print("FAIL ", detail)

func run():
	set_meta("audio_probe",true)
	var w := Combat.Ring.new()
	root.add_child(w)
	w.player.free()
	w.player = Combat.Player.new()
	w.add_child(w.player)
	w.add_child(w._inventory)
	w.regions[Vector2i.ONE] = {}
	w.player.position = Vector3(128,80.84,128)
	w.player.add_child(Camera3D.new())
	var live := Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	live.next_scan = INF
	for kind in BEASTS:
		Audio.deadlines.clear() # Isolate species sharing a sound bank.
		var pos := Vector3(128,80,126.5)
		live.add_actor(kind,"boss" if kind == "dragon" else "enemy",kind,pos)
		var actor:Dictionary = live.actors[kind]
		actor.special_ready = INF # Exercise ordinary contact, not a special windup.
		force_voice()
		live._physics_process(Combat.DT)
		if kind == "giant_spider":
			var bus := AudioServer.get_bus_index("Effects")
			var peak := Vector2(-200,-200)
			for frame in 15:
				OS.delay_msec(10)
				await process_frame
				peak.x = maxf(peak.x, AudioServer.get_bus_peak_volume_left_db(bus,0))
				peak.y = maxf(peak.y, AudioServer.get_bus_peak_volume_right_db(bus,0))
			print("Spider detect Effects peak dB: ", peak)
			check(minf(peak.x,peak.y) > -55 and maxf(peak.x,peak.y) < 0,"spider mix")
		expect(kind+".detect",pos+Vector3.UP)
		for frame in 32:
			force_voice()
			live._physics_process(Combat.DT)
		expect(kind+".attack",pos+Vector3.UP)
		force_voice()
		live.hit(actor,1,true)
		expect(kind+".hurt",pos+Vector3.UP*.7)
		live.hit(actor,1,false)
		check(get_nodes_in_group("field_sound").is_empty(),kind+" double hurt")
		w.player.position.y += 5
		live._physics_process(Combat.DT)
		w.player.position.y -= 5
		expect(kind+".retreat",pos+Vector3.UP)
		pos = actor.node.position
		live.hit(actor,actor.hp)
		expect(kind+".death",pos+Vector3.UP*.7)
		live.health = live.max_health
	for kind in Live.Threat.BASE:
		check(kind in BEASTS or kind in SPEAKERS,"Unclassified voice: "+kind)
		if kind in SPEAKERS:
			live.add_actor(kind,"enemy",kind,Vector3(128,80,126.5))
			force_voice()
			live.hit(live.actors[kind],1,true)
			var sounds := get_nodes_in_group("field_sound")
			check(sounds.size() == 1 and sounds[0].bus == "Dialogue",kind+" missing dialogue")
			for player in sounds: player.free()
			Audio.deadlines.clear()
			live.remove_actor(kind)
	for kind in Live.Animals.SPECIES:
		live.add_actor(kind,"animal",kind,Vector3(128,80,126.5))
		live.hit(live.actors[kind],1,true)
		var sounds := get_nodes_in_group("field_sound")
		check(sounds.size() == 1 and sounds[0].stream.resource_path == Audio.DIR+kind+".injury.ogg",kind+" injury")
		for player in sounds: player.free()
		live.remove_actor(kind)
	if FileAccess.file_exists(live.path):
		DirAccess.remove_absolute(live.path)
		DirAccess.remove_absolute(w.folder)
	w.free()
	for frame in 30:
		OS.delay_msec(12)
		await process_frame
	if failures == 0: print("CREATURE_AUDIO_OK")
	quit(int(failures > 0))

func expect(cue:String,at:Vector3):
	var clips := []
	for player in get_nodes_in_group("field_sound"):
		if player is AudioStreamPlayer3D:
			clips.append(player.stream.resource_path)
			check(player.playing and player.bus == "Effects" and player.global_position.is_equal_approx(at),cue+" player")
		player.free()
	var bank := cue.replace('silex_mite.', 'giant_spider.').replace('chimejaw.', 'troll.')
	var expected:=DIR+bank+".ogg"
	# Ordinary mite contact is a snap; ordinary Chimejaw contact is NOT a smash.
	var replacements:={'silex_mite.attack':'mite_snap_v2','silex_mite.detect':'mite_cry','chimejaw.detect':'jaw_cry'}
	if replacements.has(cue):
		var id:String=replacements[cue]
		var path:String='res://assets/audio/writ517/'+id+'.ogg'
		if id=='mite_snap_v2' or id in preload('res://scripts/writ_bank.gd').TAKES.values():
			check(ResourceLoader.exists(path),'Missing reviewed '+id)
			expected=path
	check(clips == [expected],cue+" got "+str(clips))
