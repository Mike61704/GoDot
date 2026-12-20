extends Node
## Two spatial loops shared across a town. Unlit props and previews have no marker.
const SOURCE := &"open_fire_source"
const LIMIT := 2
var voices := {}
var scan := 0.0
var loop: AudioStreamOggVorbis

static func attach(item:Node3D, local_point:Vector3, reach:float) -> void:
	if item.has_node('FireSource'): return
	var point := Marker3D.new()
	point.name = 'FireSource'
	point.position = local_point
	point.set_meta('reach',reach)
	item.add_child(point)
	point.add_to_group(SOURCE)

func _process(dt:float) -> void:
	scan -= dt
	if scan <= 0:
		scan = .12
		_update_targets()
	for id in voices.keys():
		var voice:AudioStreamPlayer3D = voices[id]
		var goal:float = voice.get_meta('target')
		voice.volume_linear = move_toward(voice.volume_linear,goal,dt*3.0)
		if goal==0 and voice.volume_linear<.0001:
			voice.stop()
			voice.queue_free()
			voices.erase(id)

func _update_targets() -> void:
	for voice in voices.values(): voice.set_meta('target',0.0)
	if AudioServer.get_driver_name()=='Dummy' and not get_tree().has_meta('audio_probe'): return
	var camera := get_viewport().get_camera_3d()
	if not camera: return
	var nearest := []
	for point:Node3D in get_tree().get_nodes_in_group(SOURCE):
		if not point.is_visible_in_tree() or point.get_world_3d()!=camera.get_world_3d(): continue
		var reach:float = point.get_meta('reach')
		var distance := camera.global_position.distance_to(point.global_position)
		if distance>=reach: continue
		var level := (1.0-smoothstep(.8,reach,distance)) * clampf(reach/8.0,.35,1.0)
		var id := point.get_instance_id()
		var priority := level * (1.1 if voices.has(id) else 1.0)
		var rank := 0
		while rank<nearest.size() and nearest[rank].priority>=priority: rank+=1
		if rank>=LIMIT: continue
		nearest.insert(rank,{'point':point,'id':id,'priority':priority,'gain':level})
		if nearest.size()>LIMIT: nearest.pop_back()
	for entry in nearest:
		var voice:AudioStreamPlayer3D = voices.get(entry.id)
		if not voice:
			if voices.size()>=LIMIT: continue
			if not loop:
				loop=preload('res://assets/hearth_crackle.ogg').duplicate()
				loop.loop=true
			voice=AudioStreamPlayer3D.new()
			voice.bus='Ambience'
			voice.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
			voice.volume_db=-70
			voice.stream=loop
			add_child(voice)
			voices[entry.id]=voice
			voice.global_position=entry.point.global_position
			voice.play(fmod(float(entry.id%997)*.37,loop.get_length()))
		voice.global_position=entry.point.global_position
		voice.set_meta('target',entry.gain*.65)
