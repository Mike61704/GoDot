extends RefCounted
# One clock drives the staging, gestures, caption and positional voice. The
# pupils' practice effect never joins the combat projectile list.
const People = preload('res://scripts/townsfolk.gd')
const Timber = preload('res://scripts/bastion.gd')
const Fx = preload('res://scripts/spell_duel_fx.gd')
const Stride = preload('res://scripts/stride.gd')
const PlayAudio = preload('res://scripts/play_audio.gd')
const WORDS := ['What holds a spirit here?', 'The circle, Master?',
	'Your focus. The circle just keeps your boots safe.', 'That explains the scorch marks.']
const DURATIONS := [2.1,1.7,3.64,2.34]
const FROST := Color('6beaff')
var master: Node3D
var reader: Node3D
var student: Node3D
var ring: Node3D
var bolt: Node3D
var book: MeshInstance3D
var line := -1
var deadline := 0.0
var previous := 0.0
var training := 0.0
var voice

func _actor(room,role:String,title:String,seed_id:int,at:Vector3,scale:float):
	var actor = People.create(role,seed_id,title.hash())
	actor.name = title
	room.add_child(actor)
	actor.set_process(false)
	actor.position = at
	actor.scale = Vector3.ONE*scale
	return actor

func setup(room,seed_id:int) -> void:
	master = _actor(room,'sorcerer','Archmage',seed_id,Vector3(0,.035,1.05),1.05)
	master.rotation.y = PI
	reader = _actor(room,'healer','Reader',seed_id,Vector3(-1.18,.026,-.68),.91)
	student = _actor(room,'sorcerer','Apprentice',seed_id,Vector3(1.42,.035,-.53),.88)
	book = MeshInstance3D.new()
	book.mesh = _grimoire()
	reader.add_child(book)
	book.scale = Vector3.ONE*.85
	ring = Fx.charge(room,FROST,'sorcerer',false)
	ring.name = 'PracticeSpell'
	ring.hide()
	bolt = Fx.bolt(room,FROST,Vector3.ZERO,Vector3.BACK)
	bolt.hide()

func stop(live,cooldown:float) -> void:
	if line<0: return
	if is_instance_valid(voice):
		voice.stop()
		voice.queue_free()
	if live.street.chats.is_empty(): live.street.caption.hide()
	line = -1
	deadline = live.clock+cooldown

func _speak(live,local:Vector3) -> void:
	var player = live.world.player
	var inside := absf(local.x)<2.23 and absf(local.y)<.8 and local.z<1.75 and local.z> -2.7
	var in_doorway := local.z> -1.65 or absf(local.x)<.88
	var safe:bool = live.alarms.get('(0, 0)/',0)<=live.clock and live.focus_until<=live.clock
	if not inside or not in_doorway or not safe or not player.has_method('captured') or not player.captured():
		stop(live,9)
		return
	if live.clock<deadline: return
	if line==WORDS.size()-1:
		stop(live,64)
		return
	if line<0:
		if live.until>live.clock or not live.street.chats.is_empty(): return
		if PlayAudio.speaker and is_instance_valid(PlayAudio.speaker.get_ref()): return
	line += 1
	var actor := master if line%2==0 else student
	var pos := actor.global_position+Vector3.UP*1.4
	voice = PlayAudio.emit(live.field,'rpg.lesson'+str(line+1),pos)
	deadline = live.clock+DURATIONS[line]
	if is_instance_valid(voice): deadline = maxf(deadline,live.clock+voice.stream.get_length()+.3)
	live.street.next = maxf(live.street.next,deadline+.5)
	var caption:Label = live.street.caption
	var screen := caption.get_viewport_rect().size
	var width := minf(710,screen.x*.85)
	caption.offset_left = -width*.5
	caption.offset_right = width*.5
	caption.offset_top = clampf(screen.y*.17,72,165)
	caption.offset_bottom = caption.offset_top+1
	caption.add_theme_font_size_override('font_size',clampi(int(screen.y/40),14,22))
	caption.text = str(actor.name)+'  ·  '+WORDS[line]
	caption.show()

func _grimoire() -> Mesh:
	var m := Timber.new()
	m.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	m.box(Vector3.ZERO,Vector3(.075,.42,.109),'ab6d35')
	for side in [-1,1]:
		var angle:float = side*.23
		var page := Vector3(side*.16,0,-.045)
		m.box(page,Vector3(.32,.405,.055),'32285a',angle)
		m.box(page+Vector3(0,0,-.04),Vector3(.294,.37,.04),'ffe4a6',angle)
		for row in 7:
			var ink := 'b13d2f' if row==0 else '704636'
			m.box(page+Vector3(0,.125-.042*row,-.063),Vector3(.23-.027*(row%3),.014,.006),ink,angle)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	m.surface.set_material(mat)
	m.surface.index()
	return m.surface.commit()

func _study(t:float,dt:float) -> void:
	# Walk the length of the stacks, find a passage and trace the words.
	var phase := fposmod(t,11)
	var walk := smoothstep(3,4.55,phase)-smoothstep(8,9.55,phase)
	if reader.get_parent().expanded:
		reader.position.x = -.71
		reader.position.z = -.74+.92*walk
	else:
		reader.position.z = -.77+1.41*walk
	var toward := 0.0 if phase<6 else PI
	var turn := smoothstep(2.55,3.15,phase)-smoothstep(4.35,5,phase)+smoothstep(7.55,8.15,phase)-smoothstep(9.35,10,phase)
	reader.rotation.y = lerpf(2.31,toward,turn)
	Stride.track(reader,dt)
	reader.pose(t)
	var study := 1-turn
	reader.actions.head.rotation.x = .12+.4*study+.043*sin(t*3)
	reader.actions.right.rotation = Vector3(-.75-.56*study, .42, .1)
	reader.actions.left.rotation = Vector3(-.75-.6*study,-.42,.01)
	book.position = Vector3(0,.81+.22*study+.018*sin(t*3),.4+.1*study)
	book.rotation.x = .3+.39*study

func animate(live,local:Vector3) -> void:
	_speak(live,local)
	var t:float = live.clock
	var dt := clampf(t-previous,0,.12)
	previous = t
	_study(t,dt)
	master.pose(t)
	student.pose(t)
	var talking := line>=0
	master.rotation.y = lerp_angle(master.rotation.y,2.44 if talking else PI,dt*5)
	master.actions.head.rotation.x = .11+.09*sin(6*t) if line in [0,2] else .045
	master.actions.left.rotation.x = -.83+.27*sin(4*t) if line in [0,2] else -.12
	var listening := line in [0,1,3]
	if listening: training = 0
	else: training = fposmod(training+dt,6.8)
	var step := smoothstep(2.65,3.48,training)-smoothstep(5.5,6.45,training)
	student.position.z = move_toward(student.position.z,-.53-.48*step,dt*.98)
	# The apprentice steps back into the circle during the final reply.
	if line in [1,3] and is_instance_valid(voice):
		voice.global_position = student.global_position+Vector3.UP*1.4
	student.rotation.y = lerp_angle(student.rotation.y,-.85 if listening else -.07,dt*5)
	Stride.track(student,dt)
	student.pose(t)
	student.actions.equipment.hide()
	student.actions.head.rotation.x = -.17+.11*sin(7*t) if listening else .07
	student.actions.left.rotation.x = -.92+.14*sin(t*5) if line in [1,3] else -.18
	var cast := smoothstep(.23,1.06,training)-smoothstep(1.92,2.43,training)
	student.actions.right.rotation = Vector3(-1.55*cast,.37*cast,0)
	ring.visible = training>.38 and training<1.7
	bolt.visible = training>=1.7 and training<2.01
	var source := student.position+Vector3(-.18,1.03,.14)
	var aim := Vector3(1.46,1.01,.91)
	var dir := source.direction_to(aim)
	if ring.visible: Fx.focus(ring,source,dir,(training-.38)/1.32)
	if bolt.visible:
		bolt.position = (source+dir*.48).lerp(aim,(training-1.7)/.31)
		bolt.scale = Vector3.ONE*.48
	if training>=2.01 and training-dt<2.01:
		Fx.burst(student.get_parent(),aim,FROST)
		if not talking and local.length()<5: PlayAudio.emit(live.field,'magic.fizzle',student.get_parent().to_global(aim))
