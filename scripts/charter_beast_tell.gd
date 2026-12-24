extends 'res://scripts/enemy_tactics_fx.gd'
## The ring, clock, cast pose and moment of impact are one top-level node.
## A MultiMesh never widens the monster's melee or ranged hitbox.
const Audio=preload('res://scripts/play_audio.gd')
const BELL=preload('res://assets/field_audio/village.bell.ogg')
const BRIAR_RADIUS:=1.5
const KNELL_RADIUS:=3.8
const MOTES:=16

func _ready():
	super()
	multimesh.instance_count=2*COUNT+MOTES

func radius() -> float:
	return KNELL_RADIUS if style=='knell' else BRIAR_RADIUS

func contains(point:Vector3) -> bool:
	point-=center
	return absf(point.y)<=.65 and Vector2(point.x,point.z).length()<=radius()

func sound(host:Node):
	if style=='knell':
		# Own the cooldown: the market bell can lock its cue for a minute.
		var toll=Audio.emit(host,'combat.knell',global_position+Vector3.UP*.3,.4,false,BELL)
		if toll: toll.pitch_scale=.68
	else: Audio.emit(host,'magic.grove',to_global(center),.35)

func _process(_dt):
	var elapsed:float=get_parent().get_parent().clock-start
	var t:=clampf(elapsed/delay,0,1)
	var rest:=1.0-smoothstep(.08,.60,elapsed-delay)
	pose(smoothstep(0,.65,t),smoothstep(.81,1,t),rest)
	var burst:=clampf((elapsed-delay)/.43,0,1)
	visible=burst<1
	if not visible: return
	sparks(t,burst)
	var reach:=radius()
	for i in COUNT:
		var axis:=Basis(Vector3.UP,TAU*i/COUNT)
		var spoke:=axis.z
		var rim:=center+spoke*reach+Vector3.UP*.08
		var width:=TAU*reach/COUNT*.81
		var size:=Vector3(width,.085,.085)
		multimesh.set_instance_transform(i,Transform3D(axis.scaled_local(size),rim))
		multimesh.set_instance_color(i,Color('fc552c'))
		var point:=rim-spoke*reach*(1-t)
		var color:=Color('bdff70')
		if style=='knell':
			color=Color('ffd357')
			if released:
				point=rim-spoke*reach*(1-burst)+Vector3.UP*sin(burst*PI)*.41
				size=Vector3(width*(.2+burst),.31*(1-burst),.23)
				color=Color('fff5be')
			elif i%4==0:
				point=rim+Vector3.UP*(.13+.24*t)
				size=Vector3(.14,.32+.45*t,.14)
		elif released:			# Eight hooked thorns, rather than a screen-sized solid flash of rods.
			var branch:=i%4
			var root_axis:=Basis(Vector3.UP,TAU*(i-branch)/COUNT)
			var height:=(1-burst)*(1.35 if i%8<4 else 1.05)
			var stalk:=center+root_axis.z*(1.10 if i%8<4 else .74)
			var lean:=Vector3.UP-root_axis.z*.23
			match branch:
				0:
					point=stalk+lean*.36*height
					size=Vector3(.13,.79*height,.13)
					axis=root_axis.rotated(root_axis.x,-.23)
					color=Color('347557')
				1:
					point=stalk+(lean*.76-root_axis.z*.10)*height
					size=Vector3(.11,.31*height,.11)
					axis=root_axis.rotated(root_axis.x,-.93)
					color=Color('89da70')
				2:
					point=stalk+(lean*.83-root_axis.z*.27)*height
					size=Vector3(.07,.19*height,.07)
					axis=root_axis.rotated(root_axis.x,-1.48)
					color=Color('ffe997')
				3:
					point=stalk+(lean*.42+root_axis.x*.10)*height
					size=Vector3(.085,.37*height,.085)
					axis=root_axis.rotated(root_axis.z,-.68)
					color=Color('80cb64')
		elif i%4==0:
			# Upright buds are visible from inside the warning in first person.
			size=Vector3(.09,.32+.63*t,.09)
			point=rim+Vector3.UP*size.y*.5-spoke*.11
			axis=axis.rotated(axis.x,-.29)
		elif i%4==1:
			# Hooks grow from the base of each warning thorn.
			axis=Basis(Vector3.UP,TAU*(i-1)/COUNT)
			point=center+Vector3.UP*(.26+.13*t)+axis.z*reach
			axis=axis.rotated(axis.x,.75)
			size=Vector3(.065,.35,.065)
			color=Color('ffce4d')
		multimesh.set_instance_transform(COUNT+i,Transform3D(axis.scaled_local(size),point))
		multimesh.set_instance_color(COUNT+i,color)

func sparks(t:float,burst:float):
	var bell:=style=='knell'
	var socket:Node3D=rig.get_node('RightArm/Bell' if bell else 'Flame')
	var start_at:=to_local(socket.global_position)
	for i in MOTES:
		var angle:=TAU*i/MOTES
		var radial:=Vector3.BACK.rotated(Vector3.UP,angle)
		var at:Vector3
		var width:=.055+.025*(i%3)
		if released:
			var source:=start_at if bell else center
			source.y=center.y+.05
			at=source+radial*(.35+burst*(2.0 if bell else 1.2))
			at.y+=sin(PI*burst)*(.5+.18*(i%4))
			width*=1-burst
		elif bell:
			at=start_at+radial*(.55-.13*t)+Vector3.DOWN*(.62+.15*sin(angle+t*TAU))
			width*=t
		else:
			# A twisting stream connects the beating lantern to the fixed mark.
			var u:=fposmod(i/float(MOTES)+1.5*t,1.0)
			at=start_at.lerp(center,u)
			at+=Vector3(.33*sin(TAU*u*2+t*5),.15*sin(PI*u)+.17*cos(TAU*u*2+t*5),0)
		var index:=2*COUNT+i
		var spin:=Basis(Vector3.FORWARD,angle+TAU*t)
		multimesh.set_instance_transform(index,Transform3D(spin.scaled_local(Vector3.ONE*width),at))
		multimesh.set_instance_color(index,Color('ffbb43') if bell else Color('bcff69'))

func pose(lift:float,fall:float,rest:float):
	if style=='knell':
		# Counter-rotate the hanging weight so the clapper strikes the ground.
		var bend:=fall*rest
		var arm:=-.36+(-1.76*lift+1.40*fall)*rest
		rig.rotation.x=(-.12*lift+.4*fall)*rest
		rig.position.y=get_parent().rest_y-.125*bend
		rig.get_node('Head').rotation.x=(.18*lift-.44*fall)*rest
		rig.get_node('RightArm').rotation.x=arm
		rig.get_node('RightArm/Bell').rotation.x=-arm-rig.rotation.x
		rig.get_node('LeftArm').rotation.x=(-1.15*lift+.9*fall)*rest
		for side in ['Left','Right']:
			var leg:Node3D=rig.get_node(side+'Leg')
			leg.rotation.x=-rig.rotation.x-.63*bend
			leg.get_node(side+'Shin').rotation.x=1.18*bend
		return
	var flare:=(lift-fall)*rest
	rig.get_node('Flame').scale=Vector3.ONE*(1+flare*.8)
	rig.get_node('Head').rotation.x=(-.38*lift+.85*fall)*rest
	for s in [-1,1]:
		rig.get_node('Wing%d'%s).rotation.z=s*(.75*lift-1.28*fall)*rest
