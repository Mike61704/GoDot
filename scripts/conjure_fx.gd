extends RefCounted
## Local copies only: the village watch keeps its own materials and shadows.
const Fx = preload('res://scripts/spell_duel_fx.gd')
var health:Label3D
var beam:MeshInstance3D
var fade := 0.0
var dyes := {}
var motes := Node3D.new()

func _init(node:Node3D, tint:Color):
	for part in node.find_children('*','MeshInstance3D',true,false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in part.mesh.get_surface_count():
			var source:Material = part.get_active_material(i)
			if not source is StandardMaterial3D: continue
			if not dyes.has(source):
				var dye:StandardMaterial3D = source.duplicate()
				var brightness := dye.albedo_color.v
				dye.albedo_color = tint.darkened((1-brightness)*.85).lerp(dye.albedo_color,.23)
				dye.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
				dye.emission_enabled = true
				dye.emission = dye.albedo_color
				dye.emission_energy_multiplier = .45
				if part.name=='Equipment':
					dye.emission = tint.lightened(.5)
					dye.emission_energy_multiplier = .95
				dyes[source] = dye
			part.set_surface_override_material(i,dyes[source])
	if 'body' in node:
		# The original wraith's eyes recede inside the translucent head.
		# A stepped mask, slit pupils and a forehead star identify this ally.
		var head:Node3D = node.body.get_node('Head')
		var ink := Color('21193f')
		var ice := Color('a5fffb')
		_mask(head,ink,Vector3(.425,.26,.04),Vector3(0,.174,.319))
		_mask(head,ink,Vector3(.308,.12,.04),Vector3(0,.034,.319))
		for side in [-1,1]:
			_mask(head,ice,Vector3(.065,.104,.022),Vector3(.108*side,.168,.346))
		_mask(head,ice,Vector3(.08,.08,.03),Vector3(0,.318,.347)).rotation.z=PI/4
	node.add_child(motes)
	for i in 12:
		var mote := Fx._shard(motes,tint.lightened(.48),Vector3(.052,.082,.052),Vector3.ZERO)
		mote.rotation.z = PI/4
	animate(0,10)

func _mask(head:Node3D, color:Color, size:Vector3, at:Vector3) -> MeshInstance3D:
	var piece := Fx._shard(head,color,size,at)
	var material:StandardMaterial3D = piece.mesh.material
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	dyes[piece] = material
	return piece

func animate(age:float, left:float):
	var strength := smoothstep(0,.37,age)*smoothstep(0,.8,left)
	for dye in dyes.values(): dye.albedo_color.a = (.76+.05*sin(age*4))*strength
	for i in motes.get_child_count():
		var u := fmod(i*.413+age*.67,1.0)
		var mote := motes.get_child(i) as Node3D
		var radius := .48+.25*(1-strength)+.08*sin(age*3+i)
		mote.position = Vector3(radius,.08+u*(1.1+1-strength),0).rotated(Vector3.UP,i*2.4+age)
		mote.scale = Vector3.ONE*sin(u*PI)*(1.65-strength)

func ray(node:Node3D, point:Vector3, now:float):
	if not beam:
		beam = Fx._shard(node,Color('eccfff'),Vector3.ONE,Vector3.ZERO)
		beam.top_level = true
	var origin := node.global_position+Vector3.UP
	var delta := point-origin
	if delta.length_squared()<.001: return
	beam.global_position = origin.lerp(point,.5)
	beam.global_basis = Basis.looking_at(delta,Vector3.UP if absf(delta.normalized().y)<.98 else Vector3.RIGHT)
	beam.mesh.size = Vector3(.054,.054,delta.length())
	fade = now+.17
	beam.show()

func injury(spirit:Dictionary):
	if not health:
		health = Label3D.new()
		health.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		health.font_size = 40
		health.outline_size = 10
		health.modulate = spirit.style.tint.lightened(.4)
		health.position.y = 1.48 if spirit.kind=='wolf' else 2.28
		spirit.node.add_child(health)
	health.text = '%d / %d' % [spirit.hp,spirit.max_hp]
	health.show()

func recoil(node:Node3D,left:float):
	if not health: return
	health.visible = left> -1.35
	node.rotation.x = -.17*smoothstep(0,.18,left)

func pose(node, now:float):
	var t:float = now-node.get_meta('swing_start',-10.0)
	var raise := smoothstep(0,.15,t)
	var drive := smoothstep(.15,.245,t)
	var recover := 1.0-smoothstep(.29,.61,t)
	if recover<=0 and node.has_meta('swing_start'): node.remove_meta('swing_start')
	if node.has_node('Body/Neck'):
		var gait:Vector2 = node.get_meta('gait',Vector2.ZERO)
		preload('res://scripts/fauna.gd').pose(node,now*1.7+gait.x,gait.y)
		var body:Node3D = node.get_node('Body')
		body.position.x = (-.14*raise+.35*drive)*recover
		body.position.y += (-.1*raise+.22*drive)*recover
		body.get_node('Neck').rotation.z += (.34*raise-.63*drive)*recover
		body.get_node('FrontLeft').rotation.z += .65*drive*recover
		body.get_node('FrontRight').rotation.z += .48*drive*recover
		return
	node.pose(now)
	if 'body' in node:
		if beam: beam.visible = now<fade
		node.body.rotation.x = (-.23*raise+.4*drive)*recover
		for side in ['LeftArm','RightArm']:
			node.body.get_node(side).rotation.x = (-2.6*raise+1.05*drive)*recover
		return
	# Rotate at the grip, not the elbow, to put the tip on target at contact.
	var rig:Node3D = node.torso
	rig.rotation.x = (-.14*raise+.38*drive)*recover
	if recover<=0: return
	# The hip is the root of this rig. Counter-rotate the legs or the
	# entire knight tips like a plank and both boots skid backwards.
	var brace := (.21*raise+.18*drive)*recover
	rig.position.y -= .053*raise*recover
	rig.get_node('RightLeg').rotation.x = -rig.rotation.x-brace
	rig.get_node('LeftLeg').rotation.x = -rig.rotation.x+brace
	rig.get_node('RightLeg/RightShin').rotation.x = brace*.44
	rig.rotation.y = (-.25*raise+.53*drive)*recover
	rig.get_node('LeftArm').rotation.x = (-.7*raise+.54*drive)*recover
	rig.get_node('RightArm').rotation.x = (-2.5*raise+.85*drive)*recover
	rig.get_node('RightArm/RightHand/Equipment').rotation.x = (1.81*raise+1.09*drive)*recover
