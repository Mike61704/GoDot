extends MultiMeshInstance3D
## A single draw, outside MeshInstance3D targeting and independent of actor scale.
const COUNT := 32
const CENTER := Vector3(0,0,1.35)
const RADIUS := 2.05
var style:String
var delay := 1.05
var released := false
var start:float
var rig:Node3D
var center:=Vector3.ZERO
var exposed:=false

func contains(point:Vector3) -> bool:
	if absf(point.y) > .65: return false
	point.y = 0
	match style:
		'lance': return point.z>=0 and point.z<=5 and absf(point.x)<=.82
		'snap': return point.z>=0 and point.length()<=2.05
		'brand': return point.distance_to(center)<=2.2
		'hollow': return point.length()>=2 and point.length()<=6
		"reprisal": return point.length() <= 2.85
		"cleave": return point.z >= 0 and point.length() <= 2.65
		"sunder": return point.z >= 0 and point.z <= 4 and absf(point.x) <= .72
		"breath": return point.z >= 0 and point.z <= 6 and absf(point.x) <= .48*point.z
	return point.distance_to(CENTER) <= RADIUS

func impact() -> String:
	match style:
		'lance': return 'combat.blade'
		'snap': return 'giant_spider.attack'
		'brand','hollow': return 'magic.ember'
		"reprisal": return "magic.frost"
		"cleave": return "combat.blade"
		"breath": return "magic.ember"
		"sunder": return "dark_knight.attack"
	return "mining.stone_break"

func edge(i:int) -> Vector3:
	var u := float(i)/COUNT
	match style:
		'brand': return center+Vector3.BACK.rotated(Vector3.UP,TAU*u)*2.2
		'hollow': return Vector3.BACK.rotated(Vector3.UP,TAU*u)*6
		'lance':
			if i<12: return Vector3(-.82,0,5*i/12.0)
			if i<16: return Vector3(-.82+.41*(i-12),0,5)
			if i<28: return Vector3(.82,0,5*(28-i)/12.0)
			return Vector3(.82-.41*(i-28),0,0)
		"reprisal": return Vector3.BACK.rotated(Vector3.UP,TAU*u)*2.85
		'cleave','snap':
			var reach:=2.05 if style=='snap' else 2.65
			if i < 24: return Vector3.BACK.rotated(Vector3.UP,PI*(i/24.0-.5))*reach
			return Vector3.RIGHT*reach*(1-(i-24)/4.0)
		"sunder":
			if i < 12: return Vector3(-.72,0,i/3.0)
			if i < 16: return Vector3(-.72+.36*(i-12),0,4)
			if i < 28: return Vector3(.72,0,(28-i)/3.0)
			return Vector3(.72-.36*(i-28),0,0)
		"breath":
			if i < 12: return Vector3(-.24*i,0,.5*i)
			if i < 20: return Vector3(-2.88+.72*(i-12),0,6)
			return Vector3(.24*(32-i),0,.5*(32-i))
	return CENTER + Vector3.BACK.rotated(Vector3.UP,TAU*u)*RADIUS

func _ready():
	top_level = true
	start = get_parent().get_parent().clock
	var actor = get_parent()
	rig = actor.torso if "torso" in actor else actor.body
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	material_override = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = BoxMesh.new()
	multimesh.instance_count = COUNT*(3 if style=='hollow' else 2)

func _process(_dt):
	var elapsed:float = get_parent().get_parent().clock - start
	var t := minf(1,elapsed/delay)
	var lift := smoothstep(0,.55,t)
	var fall := smoothstep(.78,1,t)
	var rest := 1.0-smoothstep(.72,1.15,elapsed-delay) if exposed else 1.0-smoothstep(.1,.6,elapsed-delay)
	pose(lift,fall,rest)
	var burst := clampf((elapsed-delay)/.38,0,1)
	visible = burst < 1
	if not visible: return
	for i in COUNT:
		var rim := edge(i) + Vector3.UP*.05
		var span := edge(i+1) - edge(i)
		var axis := Basis(Vector3.UP,atan2(-span.z,span.x))
		var size := Vector3(span.length()*.78,.075,.105)
		var point := rim + span*.5
		multimesh.set_instance_transform(i,Transform3D(axis.scaled_local(size),point))
		multimesh.set_instance_color(i,Color("d83e13"))
		var origin := CENTER if style == "smash" else center
		if style=='hollow':
			# The moving teeth sweep inwards to the fixed safe eye.
			origin=point
			point/=3.0
			point.y=.06
			var inner:=Vector3(size.x/3,.11,.11)
			multimesh.set_instance_transform(2*COUNT+i,Transform3D(axis.scaled_local(inner),point))
			multimesh.set_instance_color(2*COUNT+i,Color('72f6e2'))
			size.x*=lerpf(1,.34,t)
		point = (origin+Vector3.UP*.06).lerp(point,.17+.82*t)
		var color := Color("ffcd48")
		if released:
			var fire := style in ["breath","reprisal","brand","hollow"]
			point += Vector3.UP * sin(burst*PI)*(.28+.17*(i%4))
			size = (Vector3(.27,1,.27) if fire else Vector3.ONE*.19)*(1-burst)
			color = Color("ff8112") if fire else Color("975732")
		if style == "reprisal": color = Color("79efff")
		multimesh.set_instance_transform(COUNT+i,Transform3D(axis.scaled_local(size),point))
		multimesh.set_instance_color(COUNT+i,color)

func pose(lift:float, fall:float, rest:float):
	if style=='snap':
		rig.position.z=(-.14*lift+.56*fall)*rest
		rig.get_node('Head').rotation.x=(-.54*lift+.8*fall)*rest
		return
	if rig.has_node('Hammer1'):
		# Chimejaw strikes with both stone weights, not a humanoid weapon.
		rig.rotation.x=(-.13*lift+.5*fall)*rest
		rig.position.y=get_parent().rest_y-.11*fall*rest
		for side in ['Hammer1','Hammer-1']:
			rig.get_node(side).rotation.x=(-2.36*lift+1.84*fall)*rest
		return
	rig.rotation.x = (-.14*lift+.48*fall)*rest
	if style == "breath":
		rig.get_node("Neck").rotation.x = (-.32*lift+.42*fall)*rest
		return
	var arm := rig.get_node("RightArm") as Node3D
	if style in ['reprisal','brand','hollow']:
		arm.rotation.x = (-2.5*lift+1.3*fall)*rest
		rig.get_node("LeftArm").rotation.x = arm.rotation.x
		return
	if style == "cleave":
		rig.rotation.y = (.92*lift-1.84*fall)*rest
		arm.rotation.x = -1.14*lift*rest
		return
	arm.rotation.x = (-1.96*lift+1.72*fall)*rest
	if style == "smash":
		rig.get_node("LeftArm").rotation.x = (-1.94*lift+1.69*fall)*rest
		arm.rotation.x = (-2.3*lift+1.7*fall)*rest
		rig.rotation.x += .37*fall*rest
		# Fold into the strike so the axe reaches the floor without burying the boots.
		var bend := fall*rest
		rig.position.y = get_parent().rest_y - .16*bend*bend
		for side in ["Left","Right"]:
			var leg := rig.get_node(side+"Leg") as Node3D
			leg.rotation.x = -1.85*bend
			leg.get_node(side+"Shin").rotation.x = 1.45*bend
		rig.get_node("RightArm/RightHand").rotation.x = -.95+(1.6*lift+.65*fall)*rest

func finish():
	pose(0,0,0)
	set_process(false)
	hide()
	queue_free()
