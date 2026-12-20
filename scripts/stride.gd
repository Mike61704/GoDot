extends RefCounted
# Measured translation, never the requested speed. Blocked actors settle to rest.
static func track(actor:Node3D,dt:float) -> void:
	var pos:=Vector2(actor.position.x,actor.position.z)
	var prev:Vector2=actor.get_meta('stride_anchor',pos)
	actor.set_meta('stride_anchor',pos)
	var distance:=pos.distance_to(prev)
	if distance>.5: distance=0
	var gait:Vector2=actor.get_meta('gait',Vector2.ZERO)
	gait.x=wrapf(gait.x+distance*4.6,0,TAU)
	gait.y=move_toward(gait.y,clampf(distance/maxf(.001,dt*1.7),0,1),dt*7)
	actor.set_meta('gait',gait)

static func apply(actor:Node3D,body:Node3D,t:float,working:bool) -> void:
	var gait:Vector2=actor.get_meta('gait',Vector2.ZERO)
	var weight:=0.0 if working else gait.y
	var swing:=sin(gait.x)*weight
	var rest:float=body.get_meta('stance_y',body.position.y)
	if not body.has_meta('stance_y'): body.set_meta('stance_y',rest)
	body.position.y=rest+.031*weight*absf(cos(gait.x))
	body.rotation.z=.024*swing
	for side in ['Left','Right']:
		var leg:=body.get_node_or_null(side+'Leg') as Node3D
		if not leg: continue
		var sign_side:=1.0 if side=='Left' else -1.0
		leg.rotation.x=.47*sign_side*swing
		var shin:=leg.get_node_or_null(side+'Shin') as Node3D
		if shin and (weight>0 or side=='Right' or not 'torso' in actor):
			shin.rotation.x=.48*weight*maxf(0,-sign_side*cos(gait.x))
		var arm:=body.get_node_or_null(side+'Arm') as Node3D
		if arm and not working:
			arm.rotation.x+=.025*sin(1.7*t+.3*sign_side)-sign_side*swing*(.18 if side=='Right' else .31)
