extends RefCounted
## Optional imports: the caption, action and older banks never depend on a take.
const Audio=preload('res://scripts/play_audio.gd')
const Bank=preload('res://scripts/writ_bank.gd')
const DIR='res://assets/audio/writ517/'

static func cue(event:String,role:String,words:='')->String:
	return Bank.TAKES.get(event+'|'+role+'|'+words,'')

static func recording(id:String)->AudioStream:
	if id=='' or id not in Bank.TAKES.values(): return null
	var path:=DIR+id+'.ogg'
	return load(path) if ResourceLoader.exists(path) else null

static func retire(player):
	player.stop()
	# Deferred deletion must not displace a same-frame replacement or warning.
	if player.is_in_group('field_sound'): player.remove_from_group('field_sound')
	if Audio.speaker and Audio.speaker.get_ref()==player: Audio.speaker=null
	player.queue_free()

static func speak(host:Node,event:String,role:String,words:String,at:=Vector3.INF):
	if words=='': return null
	var id:=cue(event,role,words)
	var stream:=recording(id)
	if not stream: return null
	# Leave the final field slot for the simultaneous combat warning.
	if host.get_tree().get_node_count_in_group('field_sound')>=15: return null
	var player=Audio.emit(host,'voice.writ.'+id,at,8,false,stream)
	if player and event!='court':
		player.process_mode=Node.PROCESS_MODE_PAUSABLE
		if event in ['challenge','phase']:
			player.volume_db=-10
			player.max_db=-10
	return player

# Replace, never layer. A cooldown refusal must not trigger the old sample.
static func effect(live,event:String,role:String,at:Vector3,fallback:String,delay:float):
	var id:=cue(event,role)
	var stream:=recording(id)
	if not stream:
		return Audio.emit(live.field,fallback,Vector3.INF if fallback=='ui.select' else at,delay)
	var ear:Vector3=live.world.player.global_position
	if live.field.get_tree().get_node_count_in_group('field_sound')>=15: return null
	if ear.distance_to(at)>34 or not live.unobstructed(ear,at+Vector3.UP*.1): return null
	var player=Audio.emit(live.field,'writ.'+id,at,delay,false,stream)
	if player:
		player.process_mode=Node.PROCESS_MODE_PAUSABLE
		player.max_db=-8
	return player
