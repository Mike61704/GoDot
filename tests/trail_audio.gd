extends SceneTree
const Audio=preload('res://scripts/play_audio.gd')
class Ground:
	var player: Ground:
		get: return self
	var wet:=false
	func is_on_floor(): return true # Cached since the last pedestrian move_and_slide.
	func get_block_world(_x,y,_z): return Blocks.Id.WATER if wet and y>=0 else Blocks.Id.GRASS

func mounted_audio(kind:String) -> bool:
	var field:=Audio.new()
	root.add_child(field)
	field.next_scan=INF
	var live:={'world':Ground.new(),'clock':0.0,'horse_ride':{'mounted':false},'rowboat':{'mounted':false}}
	field.listen(live,Vector3.ZERO,false)
	field.listen(live,Vector3.RIGHT,false)
	live[kind].mounted=true
	live.world.wet=kind=='rowboat'
	for x in [2,3,4]: field.listen(live,Vector3.RIGHT*x,false)
	var silent:=field.get_child_count()==0 and field.stride==0
	live[kind].mounted=false
	field.listen(live,Vector3.RIGHT*6,false)
	silent=silent and field.get_child_count()==0 and field.stride==0
	field.listen(live,Vector3.RIGHT*8,false)
	var resumed:=field.get_child_count()==1
	if not silent or not resumed: print('Mount audio failure: ',kind,' silent=',silent,' resumed=',resumed)
	return silent and resumed

func _initialize():
	run.call_deferred()

func run():
	preload('res://scripts/audio_mixer.gd').setup()
	set_meta('audio_probe',true)
	var ok := mounted_audio('horse_ride')
	ok=mounted_audio('rowboat') and ok
	if ok: print('MOUNT_AUDIO_TRANSITIONS_OK')
	var wavs := {}
	for name in ['whistle','lasso','saddle','hooves','oar','vent','summon','coyote','bear']:
		var cue:String='trail.'+name
		var player=Audio.emit(root,cue,Vector3(1,2,3))
		if not player:
			print('Missing ',cue)
			ok=false
			continue
		var wav:AudioStreamWAV=player.stream
		var samples:=wav.data
		var peak:=0
		for i in range(0,samples.size(),2): peak=maxi(peak,absi(samples.decode_s16(i)))
		ok=ok and player.bus=='Effects' and player.playing and peak>3000 and peak<27000 and samples.decode_s16(0)==0 and absi(samples.decode_s16(samples.size()-2))<10
		ok=ok and not wavs.has(hash(samples)) and Audio.emit(root,cue)==null
		wavs[hash(samples)]=true
		if '--preview' in OS.get_cmdline_user_args(): wav.save_to_wav('user://'+name+'.wav')
	await create_timer(1.55).timeout
	if ok: print('TRAIL_AUDIO_OK')
	quit(0 if ok else 1)
