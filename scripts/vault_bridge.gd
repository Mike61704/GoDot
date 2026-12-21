extends RefCounted
## One permanent shortcut, with a release on either bank. Leave the side shelf clear.
static func part(parent:Node3D,pos:Vector3,size:Vector3,tint:String,lit:=false):
	var mesh:=MeshInstance3D.new()
	mesh.mesh=BoxMesh.new()
	mesh.mesh.size=size
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(tint)
	if lit:
		mat.emission_enabled=true
		mat.emission=Color(tint)
	mesh.material_override=mat
	mesh.position=pos
	parent.add_child(mesh)

static func mount(live,v:Dictionary):
	if v.plan.get('shortcuts',[]).is_empty(): return
	var edge:Array=v.plan.shortcuts[0]
	if edge[2]!=0: return
	var mid:Vector3i=(edge[0]+edge[1])/2
	var step:Vector3i=(edge[1]-edge[0]).sign()
	var d:=Vector3(step)
	var pivot:Vector3=v.base+Vector3(mid)+Vector3.UP-d*.5
	var frame:=Node3D.new()
	v.root.add_child(frame)
	frame.global_transform=Transform3D(Basis(Vector3.UP.cross(d),Vector3.UP,d),pivot)
	var deck:=Node3D.new()
	frame.add_child(deck)
	var down:bool=live.state.get(v.key+'bridge',false)==true
	deck.rotation.x=0 if down else -PI/2
	for i in 8:
		part(deck,Vector3(0,-.08,.125+i*.25),Vector3(1.64,.16,.236),['97562f','784827','ab6f40'][i%3])
	# An inlaid bronze sun is visible from the approach and underfoot.
	for i in 12:
		var ray:=Vector3(sin(i*TAU/12),0,cos(i*TAU/12))
		part(deck,Vector3(0,.011,1)+ray*.32,Vector3(.088,.025,.088),'db9f41')
	part(deck,Vector3(0,.012,1),Vector3(.25,.027,.25),'ffb947',true)
	for side in [-1,1]:
		part(frame,Vector3(side*.86,.08,0),Vector3(.16,.18,.24),'503834')
		part(frame,Vector3(side*.86,.11,0),Vector3(.19,.09,.12),'d19955')
		part(deck,Vector3(.65*side,-.075,1),Vector3(.11,.16,2),'45414a')
		for i in 4:
			part(deck,Vector3(.65*side,.015,.19+i*.54),Vector3(.07,.04,.07),'ce9a49')
		var post:=Vector3(1.19,0,1+side*1.6)
		part(frame,post+Vector3.UP*.39,Vector3(.3,.78,.32),'574136')
		part(frame,post+Vector3.UP*.8,Vector3(.35,.12,.38),'b07c3e')
		part(frame,post+Vector3.UP*.99,Vector3(.08,.32,.08),'372f36')
		part(frame,post+Vector3.UP*1.16,Vector3(.23,.17,.17),'ffad39',true)
		var light:=OmniLight3D.new()
		light.position=post+Vector3(-.4,1.4,0)
		light.light_color=Color('ffb255')
		light.omni_range=4.5
		frame.add_child(light)
	var body:=StaticBody3D.new()
	deck.add_child(body)
	var collider:=CollisionShape3D.new()
	collider.shape=BoxShape3D.new()
	collider.shape.size=Vector3(1.64,.16,2)
	collider.position=Vector3(0,-.08,1)
	# A raised deck is also solid; release it only during its downward swing.
	body.add_child(collider)
	v.bridge={'origin':pivot,'dir':d,'deck':deck,'collider':collider,'frame':frame}

static func hint(live,v:Dictionary,p:Vector3,use:bool)->String:
	if not v.has('bridge') or live.state.get(v.key+'bridge',false)==true: return ''
	var b:Dictionary=v.bridge
	var q:Vector3=b.frame.to_local(p)
	if absf(q.y)>1.2 or (q.z>-.32 and q.z<2.32): return ''
	var post:Vector3=b.frame.to_global(Vector3(1.19,1,-.6 if q.z<0 else 2.6))
	if (p+Vector3.UP).distance_to(post)>2.75 or not live.unobstructed(p+Vector3.UP,post): return ''
	if use:
		live.state[v.key+'bridge']=true
		live.save()
		preload('res://scripts/play_audio.gd').emit(live.field,'village.door',post,.15)
		b.collider.set_deferred('disabled',true)
		var tween:Tween=b.deck.create_tween()
		tween.tween_property(b.deck,'rotation:x',0.,.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(b.collider.set_deferred.bind('disabled',false))
	return OS.get_keycode_string(Bindings.key('interact'))+'   Lower drawbridge'
