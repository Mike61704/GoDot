extends RefCounted
## All four joints and the contact cue share the same stride clock.
const Fauna = preload('res://scripts/fauna.gd')
const LEGS:= ['RearLeft','FrontLeft','RearRight','FrontRight']
const WALK:= [0.0,.25,.5,.75]
const CANTER:= [0.0,.29,.29,.58]
const GALLOP:= [0.0,.36,.18,.54]
var top:=11.0
var cycle:=0.0
var breath:=0.0
var air:=0.0
var landing:=0.0
var stride:=0.0
var airborne:=false
var previous:=[0.0,0.0,0.0,0.0]

func pose(player,horse:Node3D,motion,dt:float) -> bool:
	var speed:float=motion.velocity.length()
	var canter:=smoothstep(.28,.65,speed/top)
	var gallop:=smoothstep(.80,1.0,speed/top)
	var old:=cycle
	if not motion.flying:
		var rate:=minf(speed/2.65,1.05+.66*canter+.35*gallop)
		cycle=fposmod(cycle+rate*dt,1.0)
	stride=move_toward(stride,smoothstep(0,2.5,speed),dt*9)
	breath+=dt*2.7
	if airborne and not motion.flying: landing=air
	airborne=motion.flying
	air=move_toward(air,1.0 if motion.flying else 0.0,dt*8)
	landing=move_toward(landing,0,dt*4)
	var wave:=sin(cycle*TAU)
	var lift:=stride*lerpf(absf(wave)*.022,(1-wave)*.041,canter)*(1-air)
	var pitch:=air*clampf(motion.vertical*.022,-.14,.19)
	var compression:=sin(PI*landing)*.065
	if player:
		# Lean past the saddle bow without leaving the tested footprint.
		player.camera().position.x=.27*motion.duck
		player.camera().position.z=-.2*motion.duck
		player.camera().position.y=1.89+lift*.65-compression-.84*motion.duck
	Fauna.pose(horse,breath)
	var body:=horse.get_node('Body')
	body.position.y+=lift-compression
	body.rotation.z+=pitch+.046*wave*canter*stride*(1-air)
	body.rotation.x=.022*stride*wave*(1-air)
	body.get_node('Neck').rotation.z-=body.rotation.z*.55+.055*wave*stride+.07*air+.7*motion.duck
	body.get_node('Tail').rotation.y+=.23*stride*sin(cycle*TAU-.5)
	# Reach for the bank before touching down, not after landing.
	var extend:=smoothstep(3.0,8.0,-motion.vertical) if motion.flying else 1.0
	var contact:=false
	for i in LEGS.size():
		var delay:=lerpf(lerpf(WALK[i],CANTER[i],canter),GALLOP[i],gallop)
		var foot:=fposmod(cycle-delay,1.0)
		if old!=cycle and previous[i]>.7 and foot<.3: contact=true
		previous[i]=foot
		var joint:=body.get_node(LEGS[i])
		var front:=i%2==1
		var reach:=cos((foot+.16)*TAU)*stride*(.31+.22*canter+.09*gallop)
		var flex:=maxf(0,-sin((foot+.16)*TAU))*stride*(.4+.32*canter)
		var upper:=lerpf(1.04,.26,extend) if front else lerpf(-.84,-.09,extend)
		var lower:=lerpf(-1.54,-.08,extend) if front else lerpf(.49,.06,extend)
		joint.rotation.z=lerpf(reach+.3*flex,upper,air)
		joint.get_node(LEGS[i]+'Lower').rotation.z=lerpf(-flex,lower,air)
	return contact
